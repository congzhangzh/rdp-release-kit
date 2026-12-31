#!/bin/bash
# the checks are strings that check() evaluates
# shellcheck disable=SC2016,SC2034
# Tests build/xrdp-same.sh on a throwaway repository: the films take the newest finished xrdp packages only
# when nothing they are built from has changed; anything else, or anything unknown, and they wait.
#
#   test/xrdp-same.sh
set -uo pipefail

KIT=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
pass=0 fail=0
check() {
    if eval "$2"; then
        echo "PASS  $1"; pass=$((pass + 1))
    else
        echo "FAIL  $1"; fail=$((fail + 1))
    fi
}

cd "$TMP" || exit 1
git init -q && git config user.email t@example.com && git config user.name t
lock() { # freerdp version, xrdp version -> sources.lock
    printf '# pins\nfreerdp %s git+https://example.com/FreeRDP.git %040d\nxrdp %s git+https://example.com/xrdp.git %040d\n' \
        "$1" 1 "$2" 2 > sources.lock
}
commit() { git add -A && git commit -q -m "$1" && git rev-parse HEAD; }
same() { "$KIT/build/xrdp-same.sh" "$1" "$2" 2> /dev/null; }

lock 1 1; mkdir -p build test; echo a > build/tools.sh; echo a > test/film.sh; echo a > build-xrdp.sh; base=$(commit base)
tag=xrdp-20261231.2-${base:0:12}
check "the same commit: same" '[ "$(same "$tag" "$base")" = "${base:0:12}" ]'
lock 2 1; echo b > test/film.sh; echo n > README.md; echo n > pins.notes; fr=$(commit "freerdp pin, a test, the words")
check "FreeRDP's pin, tests and words: same" '[ "$(same "$tag" "$fr")" = "${base:0:12}" ]'
lock 2 2; xr=$(commit "xrdp pin")
check "xrdp's pin: its own" '[ -z "$(same "$tag" "$xr")" ]'
check "a new pin nobody knows: its own" \
    'echo "newlib 1 https://example.com/x 3" >> sources.lock; n=$(commit newlib); [ -z "$(same "xrdp-20261231.3-${xr:0:12}" "$n")" ]'
for f in build/tools.sh build-xrdp.sh distros.list; do
    git checkout -q "$fr" && echo c > "$f" && c=$(commit "$f")
    check "$f: its own" '[ -z "$(same "$tag" "$c")" ]'
done
check "a commit this clone does not have: its own" '[ -z "$(same xrdp-20261231.2-0123456789ab "$fr")" ]'
check "no pre-release at all: its own" '[ -z "$(same "" "$fr")" ]'
check "another tag's shape: its own" '[ -z "$(same "web-20261231.2-${base:0:12}" "$fr")" ]'
echo "passed $pass, failed $fail"
[ "$fail" = 0 ]
