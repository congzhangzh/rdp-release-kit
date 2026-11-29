#!/bin/bash
# xrdp follows the client's own GFX codec order (xrdp fork feature-gfx-client-order) and the
# packages put AV1 first in gfx.toml (AV1, AV2, H.264, RFX). Installs the built packages in a fresh
# container of <image>, starts xrdp, and connects four clients one after the other to an Xorg
# session, each checked in xrdp's log ("Codec order for this client is ...", "Matched ... mode"):
#   1. the kit's current client (FreeRDP 20261128.7 and newer: asks for H.265, then AV1, then AV2):
#      its own order, AV1 (xrdp has no H.265)
#   2. the same client with /gfx:AV2 (AV2 alone, as RDP Kit Client's AV2 choices): AV2
#   3. a kit client from before the default order (FreeRDP 20261128.4): no order of its own,
#      gfx.toml's, AV1
#   4. the release's own FreeRDP 3 (xfreerdp3, the distribution's package): no order of its own,
#      gfx.toml's order; RECORDED which codec it gets (it offers no AV2)
# What each client advertised (xrdp's "version ... flags" lines) and its log go to the out dir.
#
#   test/xrdp-codec-order.sh <image> <current client archive> <old client archive>
#
# Packages from dist/xrdp/<release>/ (./build-xrdp.sh <image>); logs to dist/test/codec-order/.
set -uo pipefail

KIT=$(cd "$(dirname "$0")/.." && pwd)
IMAGE=$1
NEW=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
OLD=$(cd "$(dirname "$3")" && pwd)/$(basename "$3")
ENGINE=${ENGINE:-$(command -v docker || command -v podman)}
# shellcheck disable=SC2016 # expanded by the container shell
DISTRO=$("$ENGINE" run --rm "$IMAGE" sh -c '. /etc/os-release; echo "$ID-${VERSION_ID:-$VERSION_CODENAME}"')
PKGS=$KIT/dist/xrdp/$DISTRO
OUT=$KIT/dist/test/codec-order
rm -rf "$OUT"
mkdir -p "$OUT"

INSIDE=$(mktemp)
cat > "$INSIDE" << 'EOF'
set -u
pass=0
fail=0
check() {
    if eval "$2"; then
        echo "PASS  $1"; pass=$((pass + 1))
    else
        echo "FAIL  $1"; fail=$((fail + 1))
    fi
}

echo "== install"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq > /dev/null
apt-get install -y -qq /pkgs/*.deb xterm xvfb xz-utils procps freerdp3-x11 > /out/install.log 2>&1
check "the packages install" '[ -x /usr/sbin/xrdp ] && command -v xfreerdp3 > /dev/null'
check "gfx.toml puts AV1 first" 'grep -q "^order = \[ \"AV1\", \"AV2\", \"H\.264\", \"RFX\" \]$" /etc/xrdp/gfx.toml'
grep '^order' /etc/xrdp/gfx.toml | sed 's/^/RECORD  gfx.toml: /'
xrdp --version 2>&1 | grep -i -E "av1|av2|x264" | sed 's/^/RECORD  xrdp --version: /'

useradd -m tester
echo 'tester:kit-test-pw' | chpasswd
printf '#!/bin/sh\nexec xterm -geometry 100x30+50+50\n' > /home/tester/.xsession
chmod +x /home/tester/.xsession
sed -i '/^\[Globals\]/,/^\[/ s|^port=.*|port=tcp://.:3389|' /etc/xrdp/xrdp.ini
sed -i '/^\[Globals\]/,/^\[/ s|^#\?autorun=.*|autorun=Xorg|' /etc/xrdp/xrdp.ini
xrdp-sesman --nodaemon > /out/sesman.out 2>&1 &
xrdp --nodaemon > /out/xrdp.out 2>&1 &
sleep 3
Xvfb :9 -screen 0 1280x800x24 > /dev/null 2>&1 &
sleep 2
mkdir -p /tmp/new /tmp/old
tar -xJf /new -C /tmp/new
tar -xJf /old -C /tmp/old
NEWC=$(ls /tmp/new/*/bin/sdl-freerdp)
OLDC=$(ls /tmp/old/*/bin/sdl-freerdp)
"$NEWC" /version 2>&1 | head -1 | sed 's/^/RECORD  current client: /'
"$OLDC" /version 2>&1 | head -1 | sed 's/^/RECORD  old client: /'
xfreerdp3 /version 2>&1 | head -1 | sed 's/^/RECORD  xfreerdp3: /'

# connect <name> <client> [args...]: 20 s connected, then the part of xrdp's log it made
connect() {
    local name=$1 client=$2 from
    shift 2
    from=$(($(wc -l < /var/log/xrdp.log) + 1))
    DISPLAY=:9 "$client" /v:127.0.0.1 /u:tester /p:kit-test-pw /cert:ignore /size:1024x768 "$@" \
        > "/out/client-$name.log" 2>&1 &
    local pid=$!
    sleep 20
    kill $pid 2> /dev/null
    for _ in $(seq 1 20); do kill -0 $pid 2> /dev/null || break; sleep 0.5; done
    kill -9 $pid 2> /dev/null
    sleep 2
    tail -n +"$from" /var/log/xrdp.log > "/out/xrdp-$name.log"
    grep -E "^.*  version 0x|Codec order for this client|Matched .* mode|no good gfx" "/out/xrdp-$name.log" |
        sed -E 's/^\[[^]]*\] \[[A-Z ]*\] /RECORD    /'
}
order() { grep -q "Codec order for this client is $2" "/out/xrdp-$1.log"; }
matched() { grep -q "Matched $2 mode" "/out/xrdp-$1.log"; }

echo "== 1. the current client (asks for H.265, AV1, AV2)"
connect current "$NEWC"
# its own order among gfx.toml's codecs; H.264 only when its sets have AVC on (the kit's Linux
# client sends AVC disabled, so it gets AV1, AV2, RFX: run 46209405862)
check "the current client: its own order, AV1 first" 'order current "AV1, AV2, .*(the client.s own)"'
check "the current client gets AV1" 'matched current AV1'

echo "== 2. the current client with /gfx:AV2"
connect av2 "$NEWC" /gfx:AV2
check "/gfx:AV2: the natural order, gfx.toml's" 'order av2 ".*(the client has none, gfx.toml.s)"'
check "/gfx:AV2 gets AV2" 'matched av2 AV2'

echo "== 3. a kit client from before the default order (FreeRDP 20261128.4)"
connect old "$OLDC"
check "the old client has no order of its own: gfx.toml's" 'order old "AV1, AV2, H264, RFX (the client has none, gfx.toml.s)"'
check "the old client gets AV1" 'matched old AV1'
grep -q "version 0x00020000" /out/xrdp-old.log && echo "RECORD  the old client offered AV2 too (FRDP_2): before this change it got AV2" ||
    echo "RECORD  the old client did not offer AV2"

echo "== 4. the distribution's FreeRDP 3 (xfreerdp3)"
connect xfreerdp3 xfreerdp3
check "xfreerdp3 has no order of its own: gfx.toml's" 'order xfreerdp3 ".*(the client has none, gfx.toml.s)"'
check "xfreerdp3 gets a GFX codec" 'grep -q -E "Matched (AV1|H264|RFX) mode" /out/xrdp-xfreerdp3.log'
echo "RECORD  xfreerdp3: $(grep -o -E "Matched [A-Z0-9]+ mode" /out/xrdp-xfreerdp3.log | head -1)"

cp /var/log/xrdp*.log /out/ 2> /dev/null
chmod -R a+rX /out
echo "passed $pass, failed $fail"
[ $fail = 0 ]
EOF

"$ENGINE" run --rm -v "$PKGS":/pkgs:ro -v "$NEW":/new:ro -v "$OLD":/old:ro -v "$OUT":/out \
    -v "$INSIDE":/test.sh:ro "$IMAGE" bash /test.sh
status=$?
rm -f "$INSIDE"
echo "($DISTRO: logs in $OUT)"
exit $status
