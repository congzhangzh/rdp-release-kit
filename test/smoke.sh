#!/bin/bash
# Runs a client archive in clean containers of the distributions it claims
# to support: it must start, report its version and build options, and
# find every library it needs; its connection window's Python and Tk must
# load.
#
#   test/smoke.sh <sdl3-freerdp-*.tar.xz> [image ...]
set -uo pipefail

ARCHIVE=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
shift
IMAGES=("$@")
if [ ${#IMAGES[@]} = 0 ]; then
    IMAGES=(almalinux:9 rockylinux/rockylinux:10 debian:12 debian:13 ubuntu:22.04
            ubuntu:24.04 fedora:43 opensuse/tumbleweed)
    # Arch Linux publishes x86_64 images only
    if [ "$(uname -m)" = x86_64 ]; then
        IMAGES+=(archlinux:latest)
    fi
fi
# docker first: the builds are tested with it (podman: see README)
ENGINE=${ENGINE:-$(command -v docker || command -v podman)}
NAME=$(basename "$ARCHIVE" .tar.xz)

# The one host library the client needs, as each family names it
INSIDE=$(mktemp)
cat > "$INSIDE" << 'EOF'
set -e
# The distribution's own package mirror failing (not our archive) is exit 77: a KNOWN line,
# not a FAIL (2026-12-02: openSUSE Tumbleweed's mirror listed an appdata file it did not
# have, twice, rounds 46947368727 and its rerun)
mirror() { echo "the distribution's package mirror failed: $*"; exit 77; }
if command -v apt-get > /dev/null; then
    # Ubuntu from GitHub's own mirror (Azure): archive.ubuntu.com ran at ~180 KB/s and
    # security.ubuntu.com at ~54 KB/s on 2026-11-23 and hung this test to its 15-minute limit; time out and retry, not hang
    sed -i -e 's|http://archive.ubuntu.com/|http://azure.archive.ubuntu.com/|' \
        -e 's|http://security.ubuntu.com/|http://azure.archive.ubuntu.com/|' \
        /etc/apt/sources.list.d/ubuntu.sources /etc/apt/sources.list 2> /dev/null || true
    printf 'Acquire::Retries "3";\nAcquire::http::Timeout "30";\n' > /etc/apt/apt.conf.d/80-ci
    { apt-get update -qq && apt-get install -y -qq libpulse0 xz-utils > /dev/null; } || mirror apt-get
elif command -v dnf > /dev/null; then
    dnf -y -q install pulseaudio-libs xz > /dev/null || mirror dnf
elif command -v zypper > /dev/null; then
    zypper -q -n install libpulse0 xz > /dev/null || mirror zypper
elif command -v pacman > /dev/null; then
    pacman -Sy --noconfirm --needed libpulse xz > /dev/null || mirror pacman
fi
tar -xJf /archive -C /tmp
bin=$(ls /tmp/*/bin/sdl-freerdp)
if ldd "$bin" | grep -q "not found"; then
    ldd "$bin" | grep "not found"
    exit 1
fi
"$bin" /version | head -1
"$bin" /buildconfig | tr ' ' '\n' | grep -c '^WITH_' | sed 's/$/ build options/'
# UDP built in, TCP unless asked for (/multitransport:udp): what RDP Kit Client reads to offer its box
"$bin" /buildconfig | tr ' ' '\n' | grep -q -x WITH_RDPEUDP=ON ||
    { echo "/buildconfig: no WITH_RDPEUDP=ON"; exit 1; }
"$bin" /buildconfig | tr ' ' '\n' | grep -q -x WITH_RDPEUDP_DEFAULT=OFF ||
    { echo "/buildconfig: no WITH_RDPEUDP_DEFAULT=OFF (UDP would be the default)"; exit 1; }
# the connection window's Python, with Tk, and rdp-kit-client (build/launcher.sh)
pkg=$(dirname "$(dirname "$bin")")
PYTHONPATH=$pkg/lib/rdp-kit-client "$pkg/python/bin/python3" -s -c \
    'import _tkinter, tkinter, rdp_kit_client.app; print("launcher: Tk", _tkinter.TK_VERSION)'
# the old name: the thin freerdp-tk prints the rename line, then starts the
# rdp-kit-client beside it with RDP_KIT_CLIENT_STARTED_AS=freerdp-tk and the
# same arguments (here beside a stand-in: the window itself needs a display)
[ -x "$pkg/rdp-kit-client" ] || { echo "no rdp-kit-client launcher in $pkg"; exit 1; }
thin=$(mktemp -d)
cp "$pkg/freerdp-tk" "$thin/"
printf '#!/bin/sh\necho "started as $RDP_KIT_CLIENT_STARTED_AS: $*"\n' > "$thin/rdp-kit-client"
chmod +x "$thin/rdp-kit-client"
said=$("$thin/freerdp-tk" /v:a "b c" 2>&1) || { echo "the thin freerdp-tk failed: $said"; exit 1; }
want="freerdp-tk is now rdp-kit-client. This command still works; next time, run rdp-kit-client.
started as freerdp-tk: /v:a b c"
[ "$said" = "$want" ] || { echo "the thin freerdp-tk said: $said"; exit 1; }
echo "launcher: freerdp-tk (the old name) starts rdp-kit-client"
EOF

fail=0
for image in "${IMAGES[@]}"; do
    "$ENGINE" pull -q "$image" > /dev/null 2>&1 || true
    if out=$("$ENGINE" run --rm -v "$ARCHIVE":/archive:ro -v "$INSIDE":/smoke.sh:ro \
             "$image" bash /smoke.sh 2>&1); then
        printf 'ok    %-26s %s\n' "$image" "$(tail -3 <<< "$out" | tr '\n' ' ')"
    elif [ $? = 77 ]; then
        printf 'KNOWN %-26s %s\n' "$image" "$(tail -3 <<< "$out" | tr '\n' ' ')"
    else
        printf 'FAIL  %-26s %s\n' "$image" "$(tail -3 <<< "$out" | tr '\n' ' ')"
        fail=1
    fi
done
rm -f "$INSIDE"
echo "$NAME: $([ $fail = 0 ] && echo all passed || echo failures)"
exit $fail
