#!/bin/bash
# The HEVC pictures kit-hevc-decode.exe decodes, made on a Linux runner:
#
#   test/windows-hevc/make-streams.sh <ffmpeg> <out dir>
#
# writes <out dir>/quadrants-420.hevc and quadrants-444.hevc: one 256x256 key frame each, four
# flat quadrants (red, green, blue, yellow, as TestFreeRDPCodecHEVC.c), Annex B. The YUV planes are
# computed here with FreeRDP's own RGB to YUV (libfreerdp/primitives/prim_internal.h, RGB2Y/U/V),
# so FreeRDP's YUV to RGB gives the colours back; the encoder only compresses them (rawvideo in,
# no colour conversion). And the same pictures in 10 bits, quadrants-420-10.hevc (Main 10) and
# quadrants-444-10.hevc (Main 4:4:4 10): their planes are BT.709 full range per H.273 for 10 bits,
# what FreeRDP's 10-bit YUV to RGB (prim_YUV.c, yuv16_coeffs_init) inverts, and their VUI says so.
# <ffmpeg> is the CI's GPL FFmpeg (build/ci-ffmpeg.sh) for its libx265 (8 and 10 bits):
# a CI tool, its output is test data in its own artifact, never in a zip that ships.
set -euo pipefail
ffmpeg=${1:?usage: make-streams.sh <ffmpeg> <out dir>}
out=${2:?usage: make-streams.sh <ffmpeg> <out dir>}
mkdir -p "$out"
python3 -I - "$out" << 'EOF'
import sys
W = H = 256
colours = [(230, 30, 30), (30, 200, 30), (30, 30, 230), (230, 220, 30)]
def yuv(r, g, b):
    # Python's >> floors like C's on these values (no negative sums reach it unshifted)
    return ((54 * r + 183 * g + 18 * b) >> 8,
            ((-29 * r - 99 * g + 128 * b) >> 8) + 128,
            ((128 * r - 116 * g - 12 * b) >> 8) + 128)
def quadrant(x, y, w, h):
    return (2 if y >= h // 2 else 0) + (1 if x >= w // 2 else 0)
def plane(k, w, h):
    return bytes(yuv(*colours[quadrant(x, y, w, h)])[k] for y in range(h) for x in range(w))
def yuv10(r, g, b):
    # H.273 full range, 10 bits: Y = 1023 * E'y, C = 1023 * E'c + 512, BT.709 (all positive here)
    kr, kb = 0.2126, 0.0722
    ey = (kr * r + (1 - kr - kb) * g + kb * b) / 255
    return (int(1023 * ey + 0.5),
            int(1023 * (b / 255 - ey) / (2 * (1 - kb)) + 512.5),
            int(1023 * (r / 255 - ey) / (2 * (1 - kr)) + 512.5))
def plane10(k, w, h):
    # yuv4xxp10le: 16-bit little-endian words, the value in the low 10 bits
    return b"".join(yuv10(*colours[quadrant(x, y, w, h)])[k].to_bytes(2, "little")
                    for y in range(h) for x in range(w))
out = sys.argv[1]
with open(f"{out}/quadrants-420.yuv", "wb") as f:
    f.write(plane(0, W, H) + plane(1, W // 2, H // 2) + plane(2, W // 2, H // 2))
with open(f"{out}/quadrants-444.yuv", "wb") as f:
    f.write(plane(0, W, H) + plane(1, W, H) + plane(2, W, H))
with open(f"{out}/quadrants-420-10.yuv", "wb") as f:
    f.write(plane10(0, W, H) + plane10(1, W // 2, H // 2) + plane10(2, W // 2, H // 2))
with open(f"{out}/quadrants-444-10.yuv", "wb") as f:
    f.write(plane10(0, W, H) + plane10(1, W, H) + plane10(2, W, H))
EOF
# Main and Main 4:4:4 (keyint=1 would make it an intra-only RExt profile, which a Media Foundation
# decoder may refuse: one key frame is enough); Main 10 and Main 4:4:4 10 with a VUI that says
# BT.709 full range
for p in 420 444 420-10 444-10; do
    vui=
    case $p in
        420) profile=main pix_fmt=yuv420p ;;
        444) profile=main444-8 pix_fmt=yuv444p ;;
        420-10) profile=main10 pix_fmt=yuv420p10le ;;
        444-10) profile=main444-10 pix_fmt=yuv444p10le ;;
    esac
    [ "${p#*-}" != 10 ] || vui=":range=full:colormatrix=bt709:colorprim=bt709:transfer=bt709"
    "$ffmpeg" -hide_banner -loglevel error -y -f rawvideo -pix_fmt "$pix_fmt" -s 256x256 \
        -i "$out/quadrants-$p.yuv" -frames:v 1 -c:v libx265 -preset ultrafast -tune zerolatency \
        -profile:v "$profile" -x265-params "qp=4:log-level=error$vui" -f hevc "$out/quadrants-$p.hevc"
    rm "$out/quadrants-$p.yuv"
    echo "quadrants-$p.hevc: $(stat -c %s "$out/quadrants-$p.hevc") bytes"
done
