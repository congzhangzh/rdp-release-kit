#!/bin/bash
# the checks are strings that check() evaluates
# shellcheck disable=SC2016
# Tests the page's demo groups (build/demo-show.json, build/demo-show.py): the table itself, and a
# demo.json with a video missing, one in no group, and an unknown address in the table.
#
#   test/demo-show.sh [demo.json]       (default: one made from build/site-anchors.json)
set -uo pipefail

KIT=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
pass=0 fail=0
check() {
    if eval "$2"; then
        echo "PASS  $1"; pass=$((pass + 1))
    else
        echo "FAIL  $1"; fail=$((fail + 1)); sed 's/^/      /' "$TMP/out"
    fi
}
show() { "$KIT/build/demo-show.py" "$@" > "$TMP/out" 2>&1; }

check "the table is right: known addresses, both lists, at most six, four languages, every recorded entry" 'show --check'

if [ -n "${1:-}" ]; then
    cp "$1" "$TMP/all.json"
else
    jq '{videos: [.groups[] | (.web, .app)[] | .id // empty | {id: ., title: ., src: "demo/\(.).mp4"}]}' "$KIT/build/demo-show.json" > "$TMP/all.json"
fi
cp "$TMP/all.json" "$TMP/d.json"
check "a full demo.json gets the groups, in the table's order" \
    'show "$TMP/d.json" && [ "$(jq -c "[.groups[].id]" "$TMP/d.json")" = "$(jq -c "[.groups[].id]" "$KIT/build/demo-show.json")" ]'
check "nothing to warn about, and the videos are as they were" \
    '! grep -q ::warning:: "$TMP/out" && [ "$(jq -cS .videos "$TMP/d.json")" = "$(jq -cS .videos "$TMP/all.json")" ]'
jq '.videos |= map(select(.id != "mac-host"))' "$TMP/all.json" > "$TMP/d.json"
check "a clip missing in one round: said, not a stop" \
    'show "$TMP/d.json" && grep -q "::warning::.*no video for mac-host" "$TMP/out" && jq -e .groups "$TMP/d.json" > /dev/null'
jq '.videos += [{id: "brand-new", title: "New", src: "demo/brand-new.mp4"}]' "$TMP/all.json" > "$TMP/d.json"
check "a video in no group: said, not a stop" 'show "$TMP/d.json" && grep -q "::warning::.*brand-new is in no group" "$TMP/out"'

export DEMO_SHOW=$TMP/table.json
bad() { jq "$1" "$KIT/build/demo-show.json" > "$DEMO_SHOW"; ! show --check; }
check "an address the site doesn't know fails" 'bad ".groups[0].web[0].id = \"no-such-demo\"" && grep -q "no-such-demo: not in build/site-anchors.json" "$TMP/out"'
check "a group without its app list fails" 'bad "del(.groups[4].app)" && grep -q "others: no \"app\" list" "$TMP/out"'
check "a video named twice fails" 'bad ".groups[1].web += [.groups[0].web[0]]" && grep -q "windows-host: named twice" "$TMP/out"'
check "a missing language fails" 'bad "del(.groups[2].web[0].i18n.ja)" && grep -q "no title in ja" "$TMP/out"'
check "a recorded entry in no group fails" 'bad "del(.groups[1].web[2])" && grep -q "web-camera: recorded by test/demo-groups, but in no group" "$TMP/out"'
unset DEMO_SHOW

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
