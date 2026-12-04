#!/bin/bash
# The demos' recorder for CI, Linux x86_64 or aarch64:
#
#   build/ci-ffmpeg.sh <dir>      ffmpeg and ffprobe in <dir>/bin, their version on stdout
#
# A static FFmpeg 8.1 build (BtbN/FFmpeg-Builds) from GitHub's own download servers: first a
# dated release pinned here by name and SHA-256 (the rolling "latest" answered 404 while BtbN
# rebuilt it, three kit rounds on 2026-12-03), then, if that one is gone (BtbN prunes old
# autobuilds), "latest" checked against its own checksums.sha256. Not apt: on an AWS
# runner (us-east-2.ec2.archive.ubuntu.com) apt fetched ffmpeg's 70 packages at a trickle until
# the step's 15-minute limit, three attempts running (kit run 45308427234), and the old
# fallback only knew Azure's mirror. It is a GPL build and a CI tool only: it never goes into
# a release asset, which build/check-no-ffmpeg.sh checks before every upload. It fails loudly,
# never leaves a demo without its recorder.
set -euo pipefail
dir=${1:?usage: ci-ffmpeg.sh <dir>}
# the pin: BtbN's autobuild of 2026-12-03 (FFmpeg n8.1.4); bump both lines together
pin=autobuild-2026-12-03-12-48
case "$(uname -s)-$(uname -m)" in
    Linux-x86_64) arch=linux64
        pinned=ffmpeg-n8.1.4-linux64-gpl-8.1.tar.xz
        pinned_sha=e832b4561680cc0980dbeac8f02c6dcdb5a1a5f97ae8f9ea689df280603bc826 ;;
    Linux-aarch64) arch=linuxarm64
        pinned=ffmpeg-n8.1.4-linuxarm64-gpl-8.1.tar.xz
        pinned_sha=cd6d28ecf02a2d031d1f303853a3542c88374ce2d35bd3c00c97929bd23ea5b2 ;;
    *) echo "::error::ci-ffmpeg: no static build for $(uname -sm)" >&2; exit 1 ;;
esac
releases=https://github.com/BtbN/FFmpeg-Builds/releases/download
get() { curl -fsSL --retry 5 --retry-all-errors --connect-timeout 30 --max-time 300 -o "$2" "$1"; }
mkdir -p "$dir/bin"
if [ ! -x "$dir/bin/ffmpeg" ]; then
    tmp=$(mktemp -d)
    if get "$releases/$pin/$pinned" "$tmp/$pinned" &&
        (cd "$tmp" && echo "$pinned_sha  $pinned" | sha256sum -c --quiet -); then
        name=$pinned
    else
        echo "== ci-ffmpeg: the pinned $pin/$pinned failed; BtbN's latest instead" >&2
        name=ffmpeg-n8.1-latest-$arch-gpl-8.1.tar.xz
        get "$releases/latest/$name" "$tmp/$name"
        get "$releases/latest/checksums.sha256" "$tmp/checksums.sha256"
        line=$(grep "  $name\$" "$tmp/checksums.sha256") ||
            { echo "::error::ci-ffmpeg: $name is not in the release's checksums.sha256" >&2; exit 1; }
        (cd "$tmp" && echo "$line" | sha256sum -c --quiet -) ||
            { echo "::error::ci-ffmpeg: $name does not match its checksum" >&2; exit 1; }
    fi
    tar -xJf "$tmp/$name" -C "$tmp" --wildcards '*/bin/ffmpeg' '*/bin/ffprobe'
    mv "$tmp"/ffmpeg-*/bin/ffmpeg "$tmp"/ffmpeg-*/bin/ffprobe "$dir/bin/"
    rm -rf "$tmp"
fi
"$dir/bin/ffmpeg" -hide_banner -version | head -1
