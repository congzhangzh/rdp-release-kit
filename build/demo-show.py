#!/usr/bin/env python3
"""The page's demo groups, from build/demo-show.json (the only place for groups and order):

    build/demo-show.py --check         the table itself, before a round is spent (test/demo-show.sh)
    build/demo-show.py <demo.json>     puts "groups" into the site's demo.json (build/site.sh)

--check fails on an address build/site-anchors.json doesn't know, a video named twice, a missing
list ("web" and "app", both always there, maybe empty), more than six demos in a list, a missing
language, and an entry of test/demo-groups/groups.json that stands in no group.

With a demo.json, a video in no group, or an address without a video, is said loudly
(::warning::) and never stops a release: the first stays reachable by its address only, the
second is grey on the page, "not recorded yet".
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SIDES, LANGS, MOST = ("web", "app"), ("zh", "ja", "fr"), 6


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def problems(groups, anchors, recorded):
    out, seen = [], set()
    for g in groups:
        for x in [g] + [d for s in SIDES for d in g.get(s, [])]:
            out += [f"{x.get('title') or x}: no title in {l}" for l in LANGS if not x.get("i18n", {}).get(l, {}).get("title")]
            if not x.get("title"):
                out.append(f"{x}: no title")
        for s in SIDES:
            if not isinstance(g.get(s), list):
                out.append(f"{g.get('id')}: no \"{s}\" list (an empty one is [])")
                continue
            if len(g[s]) > MOST:
                out.append(f"{g['id']}, {s}: {len(g[s])} demos, at most {MOST}")
            for d in g[s]:
                if "id" not in d:
                    continue
                if d["id"] not in anchors:
                    out.append(f"{d['id']}: not in build/site-anchors.json")
                if d["id"] in seen:
                    out.append(f"{d['id']}: named twice")
                seen.add(d["id"])
    return out + [f"{e}: recorded by test/demo-groups, but in no group" for e in recorded if e not in seen]


def main():
    table = os.environ.get("DEMO_SHOW") or os.path.join(HERE, "demo-show.json")
    groups = load(table)["groups"]
    if sys.argv[1:] == ["--check"]:
        anchors = {k for k in load(os.path.join(HERE, "site-anchors.json")) if not k.startswith("_")}
        bad = problems(groups, anchors, load(os.path.join(HERE, "../test/demo-groups/groups.json"))["entries"])
        for b in bad:
            print(f"demo-show: {b}", file=sys.stderr)
        print(f"demo-show: {len(groups)} groups, {len(bad)} problems")
        return 1 if bad else 0
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    path = sys.argv[1]
    demo = load(path)
    have = {v["id"] for v in demo["videos"]}
    named = {d["id"] for g in groups for s in SIDES for d in g[s] if "id" in d}
    for i in sorted(have - named):
        print(f"::warning::demo-show: the video {i} is in no group: only its address opens it (build/demo-show.json)")
    for i in sorted(named - have):
        print(f"::warning::demo-show: no video for {i} in this release: grey on the page, \"not recorded yet\"")
    demo["groups"] = groups
    with open(path + ".new", "w", encoding="utf-8") as f:
        json.dump(demo, f, indent=2, ensure_ascii=False)
    os.replace(path + ".new", path)
    print(f"demo-show: {len(groups)} groups, {len(have & named)} of {len(have)} videos in them, {len(named - have)} named without a video")
    return 0


sys.exit(main())
