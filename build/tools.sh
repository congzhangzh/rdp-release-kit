#!/bin/bash
# Installs what one kind of build needs into its container:
#
#   tools.sh <kit dir> windows | wasm | xrdp
#
# It runs once, when the builder image is made (build/builder.sh), and the
# builds then start from that image. In a stock image (BUILDER=off) each
# build runs it itself. xrdp reads NO_AV1, as build/build-xrdp-pkg.sh does.
set -euo pipefail

KIT=$1
KIND=$2
# shellcheck source=/dev/null
. /etc/os-release
case " $ID ${ID_LIKE:-} " in
    *" debian "* | *" ubuntu "*) FAMILY=deb ;;
    *" fedora "*) FAMILY=rpm ;;
    *) echo "unsupported distribution: $PRETTY_NAME" >&2; exit 1 ;;
esac

case $KIND in
    windows)
        # make, and a native C compiler (gcc, libc6-dev): FFmpeg's own build (the client's LGPL
        # decoders, build-windows-client.sh) compiles helper programs for the build machine;
        # without one its configure stops: "Host compiler lacks C11 support" (run 46025115343).
        # bzip2: libusb's release is a .tar.bz2 only, and tar runs bzip2 to unpack it (without it
        # both Windows builds stopped at unpack libusb, round 46318171306).
        # perl: OpenSSL's Configure and build (the Windows TLS), named, not left to git's depends
        PACKAGES=(cmake ninja-build meson nasm pkg-config python3 zip file curl git gnupg
                  xz-utils bzip2 ca-certificates ccache rsync make gcc libc6-dev perl) ;;
    wasm)
        # gnupg: libusb's signed source (the JSPI client's USB) is checked with gpg --verify
        # (lib.sh), which the emsdk image lacks (it has gpgv only)
        PACKAGES=(ninja-build meson pkg-config zip ccache rsync gnupg) ;;
    xrdp)
        # the first word of each line in deps/<family>.txt
        mapfile -t PACKAGES < <(grep -h -v -E '^\s*(#|$)' "$KIT/deps/$FAMILY.txt" | awk '{print $1}' |
            if [ -n "${NO_AV1:-}" ]; then grep -v '^libaom-'; else cat; fi)
        PACKAGES+=(ccache rsync) ;;
    *)
        echo "tools.sh: unknown build $KIND" >&2
        exit 1 ;;
esac

echo "== build tools for $KIND ($PRETTY_NAME)"
if [ $FAMILY = deb ]; then
    export DEBIAN_FRONTEND=noninteractive
    # a mirror that is slow or half-synced fails a round otherwise (rounds 46240810508 and
    # 46242184783: exit 100 twice on the Ubuntu builders, with no message in the log): retry
    # each download, and on a failure show apt's own last lines
    APT_RETRY=(-o Acquire::Retries=5 -o Acquire::http::Timeout=60)
    # a mirror that trickles trips no timeout (round 52884670609: 12.5 min for one image, 1 otherwise): the
    # first two tries end after 4 minutes, and the next one keeps the packages that are there already
    for try in 1 2 3; do
        limit=(timeout 240)
        [ "$try" = 3 ] && limit=()
        if "${limit[@]}" apt-get "${APT_RETRY[@]}" update -qq > /tmp/apt.log 2>&1 &&
            "${limit[@]}" apt-get "${APT_RETRY[@]}" install -y -qq --no-install-recommends "${PACKAGES[@]}" >> /tmp/apt.log 2>&1; then
            break
        fi
        echo "tools.sh: apt failed (try $try of 3):" >&2
        tail -25 /tmp/apt.log >&2
        [ "$try" = 3 ] && exit 100
        sleep 30
    done
    rm -f /tmp/apt.log
    rm -rf /var/lib/apt/lists/*
else
    dnf -y -q install "${PACKAGES[@]}" > /dev/null
    dnf clean all > /dev/null
fi
