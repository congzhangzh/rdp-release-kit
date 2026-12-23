#!/bin/bash
# The other machine of test/two-machines.ps1, inside WSL2 (Ubuntu, root): a browser that opens a ready link.
#
#   two-machines-browser.sh prepare                 Chrome from Google, Node from nodejs.org, a user for them
#   two-machines-browser.sh reach <address> <port>  exit 0: a TCP connection opens within 5 s
#   two-machines-browser.sh visit <folder>          opens the link in <folder>/link.txt as the user in user.txt with
#                                                   the password in pass.txt: test/webtransport-session.mjs, exit = its FAIL lines
#   two-machines-browser.sh client <client.tar.xz>  the kit's own Linux client, started once, and what its copies need
#   two-machines-browser.sh line                    a network of its own for that client, 20 ms there and back
#   two-machines-browser.sh copy <folder> <address> <name> [<Mbit/s>]
#                                                   that client over QUIC on that network, its line as fast as named (or
#                                                   without a limit): pastes the text the server's clipboard holds, says
#                                                   how long it took; exit 3: the client didn't run, 4: no text came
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
    apt-get install -y -q xvfb xclip iproute2 iptables kmod xz-utils libpulse0 > /dev/null
    mkdir -p /opt/client && tar -xJf "$2" -C /opt/client --strip-components 1
    missing=$(find /opt/client -type f -name 'sdl-freerdp*' -exec ldd {} + 2> /dev/null | grep 'not found' | sort -u || true)
    [ -z "$missing" ] || { echo "the client lacks: $missing"; exit 1; }
    said=$(/opt/client/bin/sdl-freerdp /version 2>&1 | head -3 | tr '\n' ' ') || true
    grep -q "FreeRDP version" <<< "$said" || { echo "the client doesn't start: $said"; exit 1; }
    modprobe -a sch_netem veth 2> /dev/null || true
    bash "$0" line
    echo "$said"
    ;;
line)
    # the client's network behind this machine's own, translated on the way out: what goes to the server waits 20 ms in
    # it, what comes from the server passes a line of the speed "copy" sets
    ip netns add line
    in="nsenter --net=/run/netns/line"  # "ip netns exec" and "ip -n" mount /sys anew, which a container may not
    ip link add to-line type veth peer name eth0 netns line
    ip address add 198.51.100.1/30 dev to-line; ip link set to-line up
    $in ip address add 198.51.100.2/30 dev eth0; $in ip link set eth0 up; $in ip link set lo up
    $in ip route add default via 198.51.100.1
    [ "$(cat /proc/sys/net/ipv4/ip_forward)" = 1 ] || echo 1 > /proc/sys/net/ipv4/ip_forward
    iptables -t nat -A POSTROUTING -s 198.51.100.0/30 -j MASQUERADE
    iptables -I FORWARD -i to-line -j ACCEPT; iptables -I FORWARD -o to-line -j ACCEPT
    $in tc qdisc add dev eth0 root netem delay 20ms limit 20000
    ;;
copy)
    dir=$2 mbit=${5:-0} log=$2/copy-$4.log
    tc qdisc del dev to-line root 2> /dev/null || true
    # a queue of 100 ms before the line
    [ "$mbit" = 0 ] || tc qdisc add dev to-line root netem rate "${mbit}mbit" limit $((mbit * 9))
    export DISPLAY=:77 HOME=/root WLOG_LEVEL=DEBUG
    [ -S /tmp/.X11-unix/X77 ] || { Xvfb :77 -ac -screen 0 1280x800x24 > /dev/null 2>&1 & sleep 2; }
    : > "$log"
    nsenter --net=/run/netns/line /opt/client/bin/sdl-freerdp "/v:$3:3388" "/u:$(cat "$dir/user.txt")" "/p:$(cat "$dir/pass.txt")" /cert:ignore \
        /transport:quic -compression +clipboard /size:1024x768 > "$log" 2>&1 &
    client=$!
    # wait until it is gone: the next copy's client would find this one's text on the screen's clipboard and offer it to
    # the server as its own, and the server's text would be gone
    trap 'kill $client 2> /dev/null || true; wait $client 2> /dev/null || true' EXIT
    for _ in $(seq 60); do grep -aq "Got GFX" "$log" && break; kill -0 $client 2> /dev/null || break; sleep 0.5; done
    grep -aq "Got GFX" "$log" || { why=$(grep -aE '\[ERROR\]' "$log" | tail -1); echo "the client didn't run, no result: $(sed 's/^.*\]: //' <<< "${why:-$(tail -1 "$log")}" | cut -c1-200)"; exit 3; }
    echo "transport: $(grep -a -m1 -oE 'QUIC connection to .*' "$log" || echo 'not QUIC')"
    # the server's text is offered a moment after the picture
    text=no
    for _ in $(seq 40); do timeout 3 xclip -selection clipboard -o -t TARGETS 2> /dev/null | grep -q UTF8_STRING && { text=yes; break; }; sleep 0.5; done
    [ $text = yes ] || { echo "no result: the server offered no text in 20 s"; exit 4; }
    t=$(date +%s%N)
    n=$(timeout 60 xclip -selection clipboard -o -t UTF8_STRING 2> /dev/null | wc -c) || true
    ms=$((($(date +%s%N) - t) / 1000000))
    # UTF-16 on the way, two bytes for each of these characters
    echo "copied $n characters in $ms ms: $((n * 16 / (ms > 0 ? ms : 1) / 1000)) Mbit/s"
    ;;
*) sed -n '2,17p' "$0"; exit 64 ;;
esac
