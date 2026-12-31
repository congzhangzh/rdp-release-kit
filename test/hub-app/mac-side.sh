#!/bin/bash
# The other side on a GitHub macOS runner. Step 1 promises the hub and the computer on Linux only; here the program just
# built plays them, so that the app's side has something to talk to, and the desktop is this Mac's own, by the released server.
#   mac-side.sh setup <kit release with a Mac server> <work dir>
#   mac-side.sh run <work dir> <the helper> <address of the hub> <port>
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
case $1 in
setup)
    mkdir -p "$3"
    name=freerdp-host-$2-macos-arm64.zip
    curl -fsSL --retry 4 -o "$3/$name" "https://github.com/congzhangzh/rdp-release-kit/releases/download/$2/$name"
    ditto -x -k "$3/$name" "$3"
    ls -d "$3"/freerdp-host-*/FreeRDP-Shadow.app
    ;;
run)
    dir=$2
    server=$(ls "$dir"/freerdp-host-*/FreeRDP-Shadow.app/Contents/MacOS/freerdp-shadow-cli)
    # a picture is sent only when something moves on the screen
    (while sleep 3; do open -a Calculator; sleep 3; osascript -e 'quit app "Calculator"'; done) > /dev/null 2>&1 &
    move=$!
    trap 'kill $move 2> /dev/null' EXIT
    # -auth: no login, on 127.0.0.1 of a runner that is thrown away (test/mac-host.sh says why)
    # a copy of its own: app.py tells the app's helper from the hub and the computer by the program's path
    cp "$3" "$dir/freerdp-session-hub"
    python3 "$HERE/side.py" "$dir/freerdp-session-hub" "$dir" "$4" "$5" 3388 "$server" /bind-address:127.0.0.1 /port:3388 /sec:tls -auth
    ;;
esac
