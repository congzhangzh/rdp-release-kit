#!/bin/bash
# The other side on Linux (WSL 2 on a Windows runner, a container), as root of a machine that is thrown away: the hub, and
# the app on a screen of its own.
#   linux-side.sh setup <kit release> <app version> <work dir>
#   linux-side.sh run <work dir> <address of the hub> <port>   side.py
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
case $1 in
setup)
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq
    apt-get install -y -qq --no-install-recommends xvfb xclip python3 python3-venv curl ca-certificates xz-utils iptables \
        procps iproute2 libpulse0 > /dev/null
    mkdir -p "$4"
    name=freerdp-host-$2-linux-x86_64.tar.xz
    curl -fsSL --retry 4 -o "$4/$name" "https://github.com/congzhangzh/rdp-release-kit/releases/download/$2/$name"
    tar -xJf "$4/$name" -C "$4" --strip-components=1
    python3 -m venv "$4/venv"
    "$4/venv/bin/pip" install -q "rdp-kit-client==$3"
    "$4/venv/bin/rdp-kit-client" --version
    ;;
run)
    dir=$2
    mkdir -p /tmp/.X11-unix
    Xvfb :77 -screen 0 1280x900x24 > "$dir/x.log" 2>&1 &
    x=$!
    trap 'kill $x 2> /dev/null' EXIT
    export DISPLAY=:77
    for _ in $(seq 50); do [ -S /tmp/.X11-unix/X77 ] && break; sleep 0.1; done
    python3 -B "$HERE/side.py" "$dir" "$3" "$4"
    ;;
esac
