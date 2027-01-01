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
# the pin: BtbN's autobuild of 2026-12-31 (FFmpeg n8.1.4 + 54), the last one of its month: BtbN deletes the
# others after about two weeks (2026-12-03's was gone on 2027-01-01, and "latest" was missing for the hour
# of its rebuild: six demos of round 53143595481). Bump all lines together, to a last one again
pin=autobuild-2026-12-31-12-43
case "$(uname -s)-$(uname -m)" in
    Linux-x86_64) arch=linux64
        pinned=ffmpeg-n8.1.4-54-gc9f829d653-linux64-gpl-8.1.tar.xz
        pinned_sha=6c59f665cfd0ecb0c02bb6946464ce1f8b197899480c6de2a39073e5346a1832 ;;
    Linux-aarch64) arch=linuxarm64
        pinned=ffmpeg-n8.1.4-54-gc9f829d653-linuxarm64-gpl-8.1.tar.xz
        pinned_sha=90625b09cee8947ccaa2c636c58043b66bf3159743c33f56fe140a65ac1665a5 ;;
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
