#!/bin/bash
# The server archives a release is about to carry were built from the FreeRDP commit sources.lock pins
# for them: read from each archive's own MANIFEST, so a wrong or old archive never goes out. (Kit
# 20261218.1 went out with servers of the release before; check-release-pins.sh keeps the pins together.)
#
#   build/check-host-manifests.sh <folder with the archives>     LOCK=<file> another sources.lock
#   OUT="windows macos": the systems this release goes without (build/optional-systems.py): then none of
#   their server archives may be there
set -euo pipefail
LOCK=${LOCK:-$(dirname "$0")/../sources.lock}
DIR=${1:?the folder with the archives}
status=0
while read -r pattern row system; do
    if [[ " ${OUT:-} " == *" $system "* ]]; then
        if compgen -G "$DIR/$pattern" > /dev/null; then
            echo "FAIL  $pattern: in a release without $system"
            status=1
        fi
        continue
    fi
    files=("$DIR"/$pattern)
    if [ ${#files[@]} != 1 ] || [ ! -f "${files[0]}" ]; then
        echo "FAIL  $pattern: want one archive in $DIR, found: ${files[*]}"
        status=1
        continue
    fi
    f=${files[0]}
    want=$(awk -v n="$row" '$1 == n { print $4 }' "$LOCK")
    case "$f" in
        *.zip) manifest=$(unzip -p "$f" '*/MANIFEST') || manifest= ;;
        *) manifest=$(tar -xJOf "$f" --wildcards '*/MANIFEST') || manifest= ;;
    esac
    got=$(awk -v n="$row" '$1 == n { print $3 }' <<< "$manifest")
    if [ -n "$want" ] && [ "$got" = "$want" ]; then
        echo "ok    ${f##*/}: $row ${got:0:12}"
    else
        echo "FAIL  ${f##*/}: its MANIFEST says $row ${got:-nothing}, sources.lock pins ${want:-nothing}"
        status=1
    fi
done << 'EOF'
freerdp-host-*-linux-x86_64.tar.xz freerdp_linux_host linux-x86_64
freerdp-host-*-linux-x86_64-gpl.tar.xz freerdp_linux_host linux-x86_64
freerdp-host-*-linux-aarch64.tar.xz freerdp_linux_host linux-arm64
freerdp-host-*-macos-arm64.zip freerdp_mac_host macos
freerdp-host-*-windows-x86_64.zip freerdp_host windows
freerdp-host-*-windows-aarch64.zip freerdp_host windows
EOF
exit $status
