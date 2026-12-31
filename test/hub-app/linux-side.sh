#!/bin/bash
# The other side on Linux (a container, WSL 2 on a Windows runner), as root of a machine that is thrown away:
#   linux-side.sh setup <kit release> <work dir>            the desktop server and the helper as released, and an X server
#   linux-side.sh run <work dir> <address of the hub> <port>   side.py, a desktop with something that moves behind it
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
case $1 in
setup)
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq
    apt-get install -y -qq --no-install-recommends xvfb x11-apps python3 curl ca-certificates xz-utils \
        libpipewire-0.3-0 libxinerama1 libxdamage1 libxfixes3 libxtst6 libxkbcommon0 libwayland-client0 libpam0g > /dev/null
    mkdir -p "$3"
    name=freerdp-host-$2-linux-x86_64.tar.xz
    curl -fsSL --retry 4 -o "$3/$name" "https://github.com/congzhangzh/rdp-release-kit/releases/download/$2/$name"
    tar -xJf "$3/$name" -C "$3" --strip-components=1
    "$3/bin/freerdp-shadow-cli" /version | head -1
    ;;
run)
    dir=$2
    Xvfb :77 -screen 0 1024x768x24 > "$dir/x.log" 2>&1 &
    x=$!
    trap 'kill $x 2> /dev/null' EXIT
    export DISPLAY=:77
    for _ in $(seq 50); do [ -S /tmp/.X11-unix/X77 ] && break; sleep 0.1; done
    xclock -digital -update 1 -geometry 400x100+200+200 > /dev/null 2>&1 &
    # -auth: no login, on 127.0.0.1 of this machine only
    python3 "$HERE/side.py" "$dir/bin/freerdp-session-hub" "$dir" "$3" "$4" 3388 \
        "$dir/bin/freerdp-shadow-cli" /bind-address:127.0.0.1 /port:3388 /sec:tls -auth
    ;;
esac
