#!/bin/bash
# Prints the kit commit (12 digits) of the newest xrdp-* pre-release when this commit would build the very
# same xrdp packages, else nothing:
#
#   xrdp-same.sh <tag> [<commit>]     tag: xrdp-<YYYYMMDD>.<N>-<kit commit>, empty: nothing is printed
#
# The films with an xrdp server then record with those packages at once. They waited for this round's own
# until 20261231.2: 7 minutes, for packages whose sources had not changed for weeks.
#
# Same means: nothing changed since that commit but files on the list below, and in sources.lock but the
# pins no xrdp package is built from. A file nobody thought of is not on the list: the films wait, as before.
set -euo pipefail
tag=${1:-} after=${2:-HEAD}

[[ $tag =~ ^xrdp-[0-9]{8}\.[0-9]+-([0-9a-f]{12})$ ]] || exit 0
before=${BASH_REMATCH[1]}
git cat-file -e "$before^{commit}" 2> /dev/null || exit 0

while IFS= read -r path; do
    case $path in
    sources.lock) ;;
    *.md | docs/* | pins.notes | .github/* | test/* | build/demo-* | build/site* | build/xrdp-same.sh | \
        build/changes.sh | build/optional-systems.py | build/pins-table.sh | build/release-*.sh | \
        build/build-sdl3-client.sh | build/build-macos-client.sh | build/build-wasm-client.sh) ;;
    *) echo "xrdp-same.sh: $path changed since $tag" >&2; exit 0 ;;
    esac
done < <(git diff --name-only "$before" "$after")

pins() { git show "$1:sources.lock" | grep -v -E '^\s*(#|$)' | sort; }
other=$({ diff <(pins "$before") <(pins "$after") || true; } | sed -n 's/^[<>] //p' | awk '{print $1}' | sort -u |
    grep -v -x -E 'freerdp|freerdp_host|freerdp_mac_host|freerdp_linux_host|freerdp_web|rdp_kit_client|sdl3|sdl3_wasm' |
    paste -sd' ' -) || true
[ -z "$other" ] || { echo "xrdp-same.sh: pins changed since $tag: $other" >&2; exit 0; }
echo "$before"
