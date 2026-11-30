#!/usr/bin/env python3
"""Synthetic screen content for the HEVC encoder probe (Python 3 standard library only).

Draws ONE desktop-like RGB frame (16 bits per component inside, so the gradient band has more
than 8 bits of precision), converts it once to Y'CbCr (BT.709, FULL range, H.273 formula for n
bits), and writes N raw frames per format. Motion is cheap: two regions of the planes are shifted
per frame (a terminal that scrolls up by 2 rows, a line panel that pans left by 4 columns); the
red-on-blue probe panel never moves, so frame 0 of every encode can be checked against
pattern.json.

  python3 pattern.py --out DIR --res 1920x1080 --frames 60 \
      --formats yuv420p,yuv420p10le,yuv444p,yuv444p10le

Writes DIR/<W>x<H>_<fmt>.yuv, DIR/<W>x<H>_rgb0.ppm (8-bit RGB of frame 0) and
DIR/<W>x<H>_pattern.json (probe geometry and the exact Y'CbCr of the probe colours).
"""
import argparse
import json
import os
import random
import sys
import time
from array import array

# fmt: (bits, chroma subsampling factor in x and y)
FORMATS = {
    "yuv420p": (8, 2),
    "yuv420p10le": (10, 2),
    "yuv444p": (8, 1),
    "yuv444p10le": (10, 1),
}

KR, KB = 0.2126, 0.0722  # BT.709
KG = 1.0 - KR - KB


def ycbcr(r16, g16, b16, n):
    """H.273 full range: Y = round((2^n-1) E'Y), C = round((2^n-1) E'P + 2^(n-1))."""
    r, g, b = r16 / 65535.0, g16 / 65535.0, b16 / 65535.0
    ey = KR * r + KG * g + KB * b
    epb = (b - ey) / (2.0 * (1.0 - KB))
    epr = (r - ey) / (2.0 * (1.0 - KR))
    m = (1 << n) - 1
    h = 1 << (n - 1)

    def clip(v):
        return 0 if v < 0 else (m if v > m else v)

    return clip(round(m * ey)), clip(round(m * epb + h)), clip(round(m * epr + h))


def c8(r, g, b):
    return (r * 257, g * 257, b * 257)


class Canvas:
    """Three 16-bit planes R, G, B; drawing is slice assignment, row by row."""

    def __init__(self, w, h, rgb):
        self.w, self.h = w, h
        self.p = [array("H", [c]) * (w * h) for c in rgb]

    def rect(self, x, y, w, h, rgb):
        x0, y0 = max(0, x), max(0, y)
        x1, y1 = min(self.w, x + w), min(self.h, y + h)
        if x1 <= x0 or y1 <= y0:
            return
        n = x1 - x0
        for c, plane in zip(rgb, self.p):
            row = array("H", [c]) * n
            for yy in range(y0, y1):
                o = yy * self.w + x0
                plane[o:o + n] = row

    def hgrad(self, x, y, w, h, c0, c1):
        """Horizontal gradient from c0 to c1 (16-bit RGB), full 16-bit precision."""
        for i, plane in enumerate(self.p):
            a, b = c0[i], c1[i]
            row = array("H", (round(a + (b - a) * k / max(1, w - 1)) for k in range(w)))
            for yy in range(y, y + h):
                o = yy * self.w + x
                plane[o:o + w] = row

    def glyph(self, x, y, cw, ch, rgb, rnd):
        """A text-like glyph of 1-px strokes inside a cw x ch cell."""
        top, bot = y + 2, y + ch - 3
        mid = (top + bot) // 2
        left, right = x + 1, x + cw - 2
        kind = rnd.randrange(8)
        stems = []
        if kind in (0, 1, 2, 5):
            stems.append(left)
        if kind in (1, 3, 5, 6):
            stems.append(right)
        if kind in (4, 7):
            stems.append((left + right) // 2)
        for sx in stems:
            self.rect(sx, top if kind != 6 else mid, 1, (bot - top + 1) if kind != 6 else (bot - mid + 1), rgb)
        for by in (top, mid, bot):
            if rnd.random() < 0.45:
                self.rect(left, by, right - left + 1, 1, rgb)
        if kind == 7:  # a dot, like i or j
            self.rect((left + right) // 2, top - 1, 1, 1, rgb)

    def text(self, x, y, w, h, cw, lh, rgb, rnd, density=0.8):
        """Lines of glyphs with word gaps inside the box (x, y, w, h)."""
        ch = lh - 4
        for ly in range(y, y + h - lh + 1, lh):
            col = x
            line_end = x + w - cw - rnd.randrange(0, max(1, w // 3))
            while col + cw <= line_end:
                word = rnd.randrange(2, 10)
                for _ in range(word):
                    if col + cw > line_end:
                        break
                    if rnd.random() < density:
                        self.glyph(col, ly, cw, ch, rgb, rnd)
                    col += cw
                col += cw  # a space


def even(v):
    return int(v) & ~1


def draw(w, h):
    """Returns (canvas, geometry dict). All region edges are even, so 4:2:0 shifts stay aligned."""
    s = h / 1080.0
    rnd = random.Random(20261130)
    cv = Canvas(w, h, c8(0x1E, 0x5A, 0x8C))  # desktop background
    geo = {"motion": []}

    # taskbar with icons
    tb_h = even(40 * s)
    cv.rect(0, h - tb_h, w, tb_h, c8(32, 32, 36))
    icons = [c8(230, 80, 40), c8(40, 160, 230), c8(250, 200, 30), c8(60, 190, 90), c8(200, 60, 200), c8(240, 240, 240)]
    for i, col in enumerate(icons * 2):
        cv.rect(even(10 * s) + i * even(40 * s), h - tb_h + even(6 * s), even(28 * s), even(28 * s), col)

    # smooth gradient band (needs more than 8 bits: a 10-bit encode should show less banding)
    gb_h = even(60 * s)
    gb_y = h - tb_h - gb_h - even(10 * s)
    cv.hgrad(0, gb_y, w, gb_h, (6554, 11796, 19661), (19661, 26214, 36045))
    geo["gradient"] = {"x": 0, "y": gb_y, "w": w, "h": gb_h}

    m = even(48 * s)
    title_h = even(30 * s)
    cw, lh = max(6, even(9 * s)), max(12, even(18 * s))

    # window A: an editor, black text on white
    aw, ah = even(w * 0.55), even(h * 0.42)
    cv.rect(m, m, aw, title_h, c8(45, 62, 90))
    cv.text(m + even(10 * s), m + 2, even(aw * 0.4), lh, cw, lh, c8(235, 235, 235), rnd)
    for i, col in enumerate((c8(230, 70, 60), c8(240, 190, 40), c8(70, 190, 80))):
        cv.rect(m + aw - (i + 1) * even(26 * s), m + even(8 * s), even(14 * s), even(14 * s), col)
    cv.rect(m, m + title_h, aw, ah - title_h, c8(255, 255, 255))
    cv.text(m + even(8 * s), m + title_h + even(6 * s), aw - even(16 * s), ah - title_h - even(12 * s), cw, lh, c8(0, 0, 0), rnd)

    # window E: a terminal under A, grey/green text on black; its client area scrolls up 2 rows/frame
    ey = m + ah + even(24 * s)
    eh = even(gb_y - even(24 * s) - ey)
    cv.rect(m, ey, aw, title_h, c8(60, 60, 64))
    cv.text(m + even(10 * s), ey + 2, even(aw * 0.3), lh, cw, lh, c8(220, 220, 220), rnd)
    cv.rect(m, ey + title_h, aw, eh - title_h, c8(0, 0, 0))
    cv.text(m + even(6 * s), ey + title_h + even(4 * s), aw - even(12 * s), eh - title_h - even(8 * s), cw, lh, c8(170, 170, 170), rnd, 0.6)
    cv.text(m + even(6 * s), ey + title_h + even(4 * s) + lh // 2, even(aw * 0.5), eh - title_h - even(8 * s) - lh, cw, lh * 3, c8(60, 220, 60), rnd, 0.9)
    geo["motion"].append({"name": "terminal-scroll", "x": m, "y": ey + title_h, "w": aw, "h": even(eh - title_h), "dx": 0, "dy": 2})

    # panel B: red 1-px glyph strokes on pure blue + the two probe lines (static)
    bx, by = even(w * 0.6), m
    bw, bh = even(w * 0.36), even(h * 0.3)
    red, blue = c8(255, 0, 0), c8(0, 0, 255)
    cv.rect(bx, by, bw, bh, blue)
    hy = even(by + bh - 40 * s)          # horizontal probe line row (even)
    vx = even(bx + bw - 40 * s)          # vertical probe line column (even)
    cv.text(bx + 16, by + 16, even(vx - 24 * s - bx - 16), even(hy - 24 * s - by - 16), cw, lh, red, rnd)
    hx0, hx1 = bx + 16, even(bx + bw // 2)
    vy0, vy1 = by + 16, even(hy - 20 * s)
    cv.rect(hx0, hy, hx1 - hx0, 1, red)
    cv.rect(vx, vy0, 1, vy1 - vy0, red)
    geo["probe"] = {
        "hline": {"y": hy, "neighbour_y": hy + 1, "x0": hx0, "x1": hx1},
        "vline": {"x": vx, "neighbour_x": vx + 1, "y0": vy0, "y1": vy1},
        "line_rgb8": [255, 0, 0], "background_rgb8": [0, 0, 255],
    }

    # panel C: 1-px coloured lines on dark grey; pans left 4 columns/frame
    cx, cy = bx, by + bh + even(24 * s)
    cwid, chgt = bw, even(h * 0.2)
    cv.rect(cx, cy, cwid, chgt, c8(40, 40, 40))
    cols = [c8(0, 255, 0), c8(255, 0, 255), c8(255, 255, 0), c8(0, 255, 255), c8(255, 128, 0), c8(255, 255, 255)]
    for i, yy in enumerate(range(cy + 4, cy + chgt // 2, 4)):
        cv.rect(cx + 4, yy, cwid // 2 - 8, 1, cols[i % len(cols)])
    for i, xx in enumerate(range(cx + cwid // 2 + 4, cx + cwid - 4, 6)):
        cv.rect(xx, cy + 4, 1, chgt - 8, cols[i % len(cols)])
    for i in range(0, min(cwid, chgt) // 2 - 4):  # a 1-px diagonal
        cv.rect(cx + 4 + i, cy + chgt // 2 + 2 + i, 1, 1, c8(255, 255, 255))
    geo["motion"].append({"name": "lines-pan", "x": cx, "y": cy, "w": cwid, "h": chgt, "dx": 4, "dy": 0})

    # panel D: chroma checkerboards (1-px cells left, 2-px right), magenta-ish against green-ish
    dx_, dy_ = bx, cy + chgt + even(24 * s)
    dw, dh = bw, even(max(16, gb_y - even(16 * s) - dy_))
    ca, cb = c8(200, 40, 200), c8(40, 200, 40)
    for yy in range(dy_, dy_ + dh):
        for i, plane in enumerate(cv.p):
            row = array("H", ((ca[i] if ((xx + yy) & 1) else cb[i]) for xx in range(dw // 2)))
            row2 = array("H", ((ca[i] if (((xx >> 1) + (yy >> 1)) & 1) else cb[i]) for xx in range(dw - dw // 2)))
            o = yy * w + dx_
            plane[o:o + dw // 2] = row
            plane[o + dw // 2:o + dw] = row2
    geo["checker"] = {"x": dx_, "y": dy_, "w": dw, "h": dh}
    return cv, geo


class AutoCache(dict):
    def __init__(self, depths):
        super().__init__()
        self.depths = depths

    def __missing__(self, key):
        v = tuple(c for n in self.depths for c in ycbcr(key[0], key[1], key[2], n))
        self[key] = v
        return v


def convert(cv, depths):
    """Full-resolution Y, Cb, Cr per bit depth: {n: (Y, Cb, Cr)} as arrays ('B' or 'H')."""
    w, h = cv.w, cv.h
    cache = AutoCache(depths)
    out = {n: tuple(array("B" if n == 8 else "H") for _ in range(3)) for n in depths}
    R, G, B = cv.p
    rows = {}
    for y in range(h):
        o = y * w
        key = (R[o:o + w].tobytes(), G[o:o + w].tobytes(), B[o:o + w].tobytes())
        conv = rows.get(key)
        if conv is None:
            vals = [cache[k] for k in zip(R[o:o + w], G[o:o + w], B[o:o + w])]
            conv = []
            for j, n in enumerate(depths):
                for c in range(3):
                    conv.append(array("B" if n == 8 else "H", (v[3 * j + c] for v in vals)))
            if len(rows) < 4096:
                rows[key] = conv
        for j, n in enumerate(depths):
            for c in range(3):
                out[n][c].extend(conv[3 * j + c])
    return out


def sub420(plane, w, h):
    """2x2 box average with rounding (centre siting), same sample type."""
    out = array(plane.typecode)
    for y in range(0, h, 2):
        a = plane[y * w:(y + 1) * w]
        b = plane[(y + 1) * w:(y + 2) * w]
        out.extend((p + q + r + t + 2) >> 2 for p, q, r, t in zip(a[0::2], a[1::2], b[0::2], b[1::2]))
    return out


def shifted(base, pw, regions, f, k):
    """Frame f of one plane: base with every motion region shifted (k = subsampling factor)."""
    if f == 0 or not regions:
        return base
    fr = base[:]
    for r in regions:
        x, y, w, h = r["x"] // k, r["y"] // k, r["w"] // k, r["h"] // k
        if w <= 0 or h <= 0:
            continue
        sy = (f * r["dy"] // k) % h
        sx = (f * r["dx"] // k) % w
        for row in range(h):
            dst = (y + row) * pw + x
            src = (y + (row + sy) % h) * pw + x
            seg = base[src:src + w]
            if sx:
                seg = seg[sx:] + seg[:sx]
            fr[dst:dst + w] = seg
    return fr


def to_le_bytes(a):
    if a.typecode == "H" and sys.byteorder != "little":
        a = array("H", a)
        a.byteswap()
    return a.tobytes()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", required=True)
    ap.add_argument("--res", default="1920x1080")
    ap.add_argument("--frames", type=int, default=60)
    ap.add_argument("--formats", default=",".join(FORMATS))
    a = ap.parse_args()
    w, h = (int(v) for v in a.res.lower().split("x"))
    if w % 2 or h % 2:
        sys.exit("width and height must be even")
    fmts = [f for f in a.formats.split(",") if f]
    for f in fmts:
        if f not in FORMATS:
            sys.exit("unknown format %s (known: %s)" % (f, ", ".join(FORMATS)))
    os.makedirs(a.out, exist_ok=True)
    t0 = time.monotonic()
    cv, geo = draw(w, h)
    t1 = time.monotonic()
    depths = sorted({FORMATS[f][0] for f in fmts})
    full = convert(cv, depths)
    t2 = time.monotonic()
    print("pattern %dx%d: draw %.1fs, convert %.1fs (depths %s)" % (w, h, t1 - t0, t2 - t1, depths), flush=True)

    # 8-bit PPM of the RGB source, frame 0
    ppm = bytearray(3 * w * h)
    for i, plane in enumerate(cv.p):
        ppm[i::3] = bytes((v * 255 + 32767) // 65535 for v in plane)
    with open(os.path.join(a.out, "%dx%d_rgb0.ppm" % (w, h)), "wb") as fh:
        fh.write(b"P6\n%d %d\n255\n" % (w, h))
        fh.write(ppm)
    del ppm

    geo.update({"width": w, "height": h, "frames": a.frames, "matrix": "BT.709", "range": "full",
                "formula": "H.273 full range: Y=round((2^n-1)E'Y), C=round((2^n-1)E'P+2^(n-1)); 4:2:0 = 2x2 rounded average"})
    geo["truth"] = {}
    for n in (8, 10):
        geo["truth"][str(n)] = {
            "line": ycbcr(*c8(*geo["probe"]["line_rgb8"]), n),
            "background": ycbcr(*c8(*geo["probe"]["background_rgb8"]), n),
        }
    with open(os.path.join(a.out, "%dx%d_pattern.json" % (w, h)), "w", encoding="utf-8") as fh:
        json.dump(geo, fh, indent=1)

    for f in fmts:
        n, k = FORMATS[f]
        Y, Cb, Cr = full[n]
        if k == 2:
            Cb, Cr = sub420(Cb, w, h), sub420(Cr, w, h)
        planes = [(Y, w, 1), (Cb, w // k, k), (Cr, w // k, k)]
        path = os.path.join(a.out, "%dx%d_%s.yuv" % (w, h, f))
        t3 = time.monotonic()
        with open(path, "wb") as fh:
            for fr in range(a.frames):
                for p, pw, kk in planes:
                    fh.write(to_le_bytes(shifted(p, pw, geo["motion"], fr, kk)))
        print("  %s: %d frames, %d bytes, %.1fs" % (path, a.frames, os.path.getsize(path), time.monotonic() - t3), flush=True)


if __name__ == "__main__":
    main()
