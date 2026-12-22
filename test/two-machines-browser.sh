#!/bin/bash
# The other machine of test/two-machines.ps1, inside WSL2 (Ubuntu, root): a browser that opens a ready link.
#
#   two-machines-browser.sh prepare                 Chrome from Google, Node from nodejs.org, a user for them
#   two-machines-browser.sh reach <address> <port>  exit 0: a TCP connection opens within 5 s
#   two-machines-browser.sh visit <folder>          opens the link in <folder>/link.txt as the user in user.txt with
#                                                   the password in pass.txt: test/webtransport-session.mjs, exit = its FAIL lines
#   two-machines-browser.sh client <client.tar.xz>  the kit's own Linux client, and what its copies need
#   two-machines-browser.sh copy <folder> <address> <name>
#                                                   that client over QUIC, with 20 ms added on the way to the server: pastes
#                                                   the text the server's clipboard holds, says how long it took
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
case ${1:-} in
prepare)
    export DEBIAN_FRONTEND=noninteractive
    cd /root
    base=https://nodejs.org/dist/latest-v22.x
    curl -fsSL "$base/SHASUMS256.txt" | grep ' node-v22[0-9.]*-linux-x64.tar.xz$' > node.sum
    curl -fsSLO "$base/$(awk '{print $2}' node.sum)"
    sha256sum -c node.sum
    tar -xJf node-v22*.tar.xz -C /usr/local --strip-components 1
    curl -fsSLo chrome.deb https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
    apt-get update -q > /dev/null
    apt-get install -y -q ./chrome.deb > /dev/null
    id visitor > /dev/null 2>&1 || useradd -m visitor
    echo "kernel $(uname -r); addresses $(hostname -I); $(google-chrome --version); node $(node --version)"
    ;;
reach)
    timeout 5 bash -c "exec 3<> /dev/tcp/$2/$3" 2> /dev/null
    ;;
visit)
    dir=$2; link=$(cat "$dir/link.txt")
    address=$(sed -E 's/.*#wt=([^&]*).*/\1/' <<< "$link")
    work=$(mktemp -d); chmod 777 "$work"
    rc=0
    runuser -u visitor -- env HOME=/home/visitor CHROME=google-chrome node "$here/webtransport-session.mjs" \
        "$link" "$address" - "$(cat "$dir/user.txt")" "$(cat "$dir/pass.txt")" "$work" || rc=$?
    rm -rf "$work/demo-frames"
    cp -r "$work"/. "$dir/"
    exit $rc
    ;;
client)
    export DEBIAN_FRONTEND=noninteractive
    apt-get install -y -q xvfb xclip iproute2 kmod xz-utils > /dev/null
    mkdir -p /opt/client && tar -xJf "$2" -C /opt/client --strip-components 1
    modprobe sch_netem
    dev=$(ip -o route get 192.0.2.1 | sed -E 's/.* dev ([^ ]+).*/\1/')
    tc qdisc replace dev "$dev" root netem delay 20ms limit 20000
    echo "delay on $dev: $(tc qdisc show dev "$dev" | head -1)"
    ;;
copy)
    dir=$2 name=$4
    export DISPLAY=:77 HOME=/root WLOG_LEVEL=DEBUG
    [ -S /tmp/.X11-unix/X77 ] || { Xvfb :77 -ac -screen 0 1280x800x24 > /dev/null 2>&1 & sleep 2; }
    /opt/client/bin/sdl-freerdp "/v:$3:3388" "/u:$(cat "$dir/user.txt")" "/p:$(cat "$dir/pass.txt")" /cert:ignore /transport:quic \
        -compression +clipboard /size:1024x768 > "$dir/copy-$name.log" 2>&1 &
    client=$!
    trap 'kill $client 2> /dev/null || true' EXIT
    for _ in $(seq 60); do grep -q "Got GFX" "$dir/copy-$name.log" && break; sleep 0.5; done
    # the server's text is offered a moment after the picture
    for _ in $(seq 40); do timeout 3 xclip -selection clipboard -o -t TARGETS 2> /dev/null | grep -q UTF8_STRING && break; sleep 0.5; done
    t=$(date +%s%N)
    n=$(timeout 20 xclip -selection clipboard -o -t UTF8_STRING 2> /dev/null | wc -c) || true
    ms=$((($(date +%s%N) - t) / 1000000))
    # UTF-16 on the way, two bytes for each of these characters
    echo "copied $n characters in $ms ms: $((n * 16 / (ms > 0 ? ms : 1) / 1000)) Mbit/s"
    ;;
*) sed -n '2,13p' "$0"; exit 64 ;;
esac
