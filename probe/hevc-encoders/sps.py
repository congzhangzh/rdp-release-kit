#!/usr/bin/env python3
"""Reads the first HEVC SPS (NAL type 33) of an Annex B stream and prints what it declares.

  python3 sps.py out.h265          -> key=value lines
  python3 sps.py --tsv out.h265    -> profile_idc<TAB>chroma_format_idc<TAB>bit_depth  (luma/chroma when they differ)

H.265 7.3.2.2.1 seq_parameter_set_rbsp() up to bit_depth_chroma_minus8, with 7.3.3
profile_tier_level(1, sps_max_sub_layers_minus1). Standard library only.
"""
import sys

PROFILES = {1: "Main", 2: "Main10", 3: "MainStillPicture", 4: "RExt", 5: "HighThroughput",
            6: "MultiviewMain", 7: "ScalableMain", 8: "3D-Main", 9: "SCC", 10: "ScalableRExt",
            11: "HighThroughputSCC"}


class Bits:
    def __init__(self, data):
        self.d, self.pos = data, 0

    def u(self, n):
        v = 0
        for _ in range(n):
            byte = self.d[self.pos >> 3]
            v = (v << 1) | ((byte >> (7 - (self.pos & 7))) & 1)
            self.pos += 1
        return v

    def ue(self):
        zeros = 0
        while self.u(1) == 0:
            zeros += 1
            if zeros > 31:
                raise ValueError("bad Exp-Golomb code")
        return (1 << zeros) - 1 + self.u(zeros)


def nal_units(data):
    """Yields NAL unit payloads (header included) of an Annex B byte stream."""
    i, n = 0, len(data)
    starts = []
    while True:
        j = data.find(b"\x00\x00\x01", i)
        if j < 0:
            break
        starts.append(j + 3)
        i = j + 3
    for k, s in enumerate(starts):
        e = starts[k + 1] - 3 if k + 1 < len(starts) else n
        while e > s and data[e - 1] == 0:  # trailing zero of a 4-byte start code
            e -= 1
        yield data[s:e]


def rbsp(nal):
    """Drops emulation prevention bytes (00 00 03 -> 00 00)."""
    out, zeros = bytearray(), 0
    for b in nal:
        if zeros >= 2 and b == 3:
            zeros = 0
            continue
        out.append(b)
        zeros = zeros + 1 if b == 0 else 0
    return bytes(out)


def parse_sps(nal):
    b = Bits(rbsp(nal[2:]))  # skip the 2-byte NAL header
    r = {}
    r["sps_video_parameter_set_id"] = b.u(4)
    msl = r["sps_max_sub_layers_minus1"] = b.u(3)
    b.u(1)  # sps_temporal_id_nesting_flag
    # profile_tier_level(1, msl)
    r["general_profile_space"] = b.u(2)
    r["general_tier_flag"] = b.u(1)
    pidc = r["general_profile_idc"] = b.u(5)
    compat = b.u(32)
    r["general_profile_compatibility"] = [j for j in range(32) if compat & (1 << (31 - j))]
    b.u(4)  # progressive, interlaced, non_packed, frame_only
    flags = b.u(43)  # 43 bits: for RExt the first 9 are the max_* / intra / one_picture / lower_bit_rate flags
    b.u(1)  # general_inbld_flag or reserved
    if pidc in (4, 5, 6, 7, 8, 9, 10, 11) or any(c in r["general_profile_compatibility"] for c in range(4, 12)):
        names = ["max_12bit", "max_10bit", "max_8bit", "max_422chroma", "max_420chroma",
                 "max_monochrome", "intra", "one_picture_only", "lower_bit_rate"]
        r["rext_constraints"] = {nm: (flags >> (42 - i)) & 1 for i, nm in enumerate(names)}
    r["general_level_idc"] = b.u(8)
    sub_profile, sub_level = [], []
    for _ in range(msl):
        sub_profile.append(b.u(1))
        sub_level.append(b.u(1))
    if msl > 0:
        for _ in range(msl, 8):
            b.u(2)
    for i in range(msl):
        if sub_profile[i]:
            b.u(32)
            b.u(32)
            b.u(24)  # 88 bits of sub_layer profile
        if sub_level[i]:
            b.u(8)
    r["sps_seq_parameter_set_id"] = b.ue()
    cf = r["chroma_format_idc"] = b.ue()
    if cf == 3:
        r["separate_colour_plane_flag"] = b.u(1)
    r["pic_width_in_luma_samples"] = b.ue()
    r["pic_height_in_luma_samples"] = b.ue()
    if b.u(1):  # conformance_window_flag
        r["conf_win"] = [b.ue() for _ in range(4)]
    r["bit_depth_luma"] = b.ue() + 8
    r["bit_depth_chroma"] = b.ue() + 8
    r["profile_name"] = PROFILES.get(pidc, "?")
    return r


def first_sps(path, limit=4 << 20):
    with open(path, "rb") as fh:
        data = fh.read(limit)
    for nal in nal_units(data):
        if len(nal) >= 3 and ((nal[0] >> 1) & 0x3F) == 33:
            return parse_sps(nal)
    return None


def main():
    args = sys.argv[1:]
    tsv = "--tsv" in args
    args = [a for a in args if a != "--tsv"]
    if len(args) != 1:
        sys.exit(__doc__)
    try:
        r = first_sps(args[0])
    except (OSError, ValueError, IndexError) as e:
        r = None
        err = "%s: %s" % (type(e).__name__, e)
    else:
        err = "no SPS"
    if tsv:
        if not r:
            print("-\t-\t-")
            print("sps.py: %s" % err, file=sys.stderr)
            return
        bd = str(r["bit_depth_luma"]) if r["bit_depth_luma"] == r["bit_depth_chroma"] else "%d/%d" % (r["bit_depth_luma"], r["bit_depth_chroma"])
        print("%d\t%d\t%s" % (r["general_profile_idc"], r["chroma_format_idc"], bd))
        return
    if not r:
        print("error=%s" % err)
        sys.exit(1)
    for k, v in r.items():
        print("%s=%s" % (k, v))


if __name__ == "__main__":
    main()
