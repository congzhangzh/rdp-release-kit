#!/bin/bash
# Tests build/mac-files.sh against a fake gh: the release goes on without the macOS files only when GitHub
# gave a macOS job no machine.
#
#   test/mac-files.sh
set -uo pipefail
KIT=$(cd "$(dirname "$0")/.." && pwd); TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT; pass=0 fail=0
mkdir "$TMP/bin"; printf '#!/bin/bash\n[ ! -f "$STATE/offline" ] || exit 1\nwhile [ $# -gt 0 ]; do [ "$1" = -q ] && q=$2; shift; done\njq -c "$q" "$STATE/jobs.json"\n' > "$TMP/bin/gh"; chmod +x "$TMP/bin/gh"
export STATE=$TMP PATH=$TMP/bin:$PATH GITHUB_REPOSITORY=o/r GITHUB_RUN_ID=1
# <name> <expected: yes|no|stop> <macos> <mac-host> <mac-host-test> <mac-sign>, each result[:steps]
t() {
    local n=$1 e=$2 got i=0 names=("macos (arm64, macos-15)" "mac-host (arm64, macos-15)" mac-host-test mac-sign) keys=(macos mac-host mac-host-test mac-sign) r='{}' j='{"jobs":[{"name":"mac-other","conclusion":"failure","steps":[1]}]}' c s; shift 2
    for x in "$@"; do c=${x%%:*} s=${x##*:}; [ "$s" != "$x" ] || s=0
        r=$(jq -c --arg k "${keys[i]}" --arg c "$c" '.[$k] = $c' <<< "$r"); [ "$c" != abandoned ] || c=cancelled  # the job list's word for it
        j=$(jq -c --arg n "${names[i]}" --arg c "$c" --argjson s "$s" '.jobs += [{name: $n, conclusion: $c, steps: [range($s)], runner_name: (if $s > 0 then "m" else "" end)}]' <<< "$j"); i=$((i + 1)); done
    echo "$j" > "$TMP/jobs.json"; : > "$TMP/out"
    if GITHUB_OUTPUT=$TMP/out "$KIT/build/mac-files.sh" "$r" > "$TMP/log" 2>&1; then got=$(sed -n 's/^files=//p' "$TMP/out"); else got=stop; [ ! -s "$TMP/out" ] || got="stop with an output"; fi
    if [ "$got" = "$e" ]; then echo "PASS  $n"; pass=$((pass + 1)); else echo "FAIL  $n: $got, not $e: $(cat "$TMP/log")"; fail=$((fail + 1)); fi
}
t "every macOS job passed" yes success:9 success:9 success:9 success:9
t "no machine for either build (kit run 51332440655)" no cancelled cancelled skipped skipped
t "no machine for the client's build only" no cancelled success:9 skipped skipped
t "both built, no machine for the signing" no success:9 success:9 success:9 cancelled
t "built and signed, no machine for the host's test" yes success:9 success:9 cancelled success:9
t "no machine for either build, GitHub's own words (kit run 51390203067)" no abandoned abandoned skipped skipped
t "both built, the signing abandoned without a machine" no success:9 success:9 success:9 abandoned
t "a build abandoned at work (its machine was lost)" stop abandoned:4 success:9 skipped skipped
t "a build failed" stop failure:9 success:9 skipped skipped
t "a build failed while the other had no machine" stop cancelled failure:9 skipped skipped
t "the signing failed" stop success:9 success:9 success:9 failure:9
t "the signing was stopped at work (a time limit)" stop success:9 success:9 success:9 cancelled:5
t "one without a machine, one stopped at work" stop cancelled cancelled:5 skipped skipped
t "all skipped, no job without a machine" stop skipped skipped skipped skipped
touch "$TMP/offline"; t "GitHub's answer is missing" stop cancelled cancelled skipped skipped; rm "$TMP/offline"
if "$KIT/build/mac-files.sh" '{"macos":"success"}' > /dev/null 2>&1; then echo "FAIL  a result is missing"; fail=$((fail + 1)); else echo "PASS  a result is missing"; pass=$((pass + 1)); fi
echo "$pass passed, $fail failed"; [ $fail = 0 ]
