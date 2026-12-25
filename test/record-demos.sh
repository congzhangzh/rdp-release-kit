#!/bin/bash
# Records the demo videos of a kit commit with what it published: its web
# client (web-* pre-release), its xrdp packages (xrdp-*) and the newest
# pipewire-module-xrdp-*, each checked against its SHA256SUMS; then encodes
# each video at 720p with a poster, and writes demo.json (titles, captions
# naming those pre-releases) and SHA256SUMS:
#
#   test/record-demos.sh [server ...]   default: xrdp gnome xrdp-gnome xrdp-kde xrdp-gnome-screens
#                                       client-release client-uvx
#
# xrdp-gnome-screens is xrdp-gnome on two screens (test/wasm-demo-screens.mjs:
# All screens, Separate screens). Each video is named for the server it
# shows, the xrdp ones by which xrdp: xrdp-original-* (xrdp's upstream
# release, Debian 13's own packages), xrdp-gnome*, xrdp-kde (the kit's
# xrdp; xrdp-preview-* until 2026-10-27, which freerdp-web's media.json
# still knows); grd-gnome is gnome-remote-desktop. client-release and
# client-uvx record the native connection window, RDP Kit Client (rdp-kit-client;
# freerdp-tk until 2026-11-28, still the name of their ids), against
# xrdp-gnome (wasm-session.sh's CLIENT_DEMO): from the kit's Linux client
# archive (CLIENT_ARCHIVE=<sdl3-freerdp-*-linux-x86_64.tar.xz>, else the
# one of the kit's newest release), and from PyPI with uvx; demo.json lists
# them under "clients", apart from the splash's "videos".
#
# Out: dist/demo/ (OUT=<dir> for another). KIT_COMMIT=<sha> records another
# commit than HEAD; KIT_COMMIT=newest takes the newest pre-release of each
# kind (to work on the recordings from a commit that published none);
# XRDP_COMMIT=newest only for the xrdp packages (the kit's run, when its xrdp
# build failed: xrdp is optional, and the demos record with the newest). The servers are wasm-session.sh's (SERVER=); xrdp-kde
# needs /dev/udmabuf (see there), PODMAN=<command> another podman. freerdp-web
# shows the videos in its splash: the demo workflow publishes them as a
# demo-* pre-release (docs/RELEASE.md).
set -euo pipefail
KIT=$(cd "$(dirname "$0")/.." && pwd)
OUT=${OUT:-$KIT/dist/demo}
REPO=congzhangzh/rdp-release-kit
COMMIT=${KIT_COMMIT:-$(git -C "$KIT" rev-parse HEAD)}
SERVERS=("$@")
[ ${#SERVERS[@]} -gt 0 ] || SERVERS=(xrdp gnome xrdp-gnome xrdp-kde xrdp-gnome-screens client-release client-uvx)
IN=$OUT/in
rm -rf "$OUT"
mkdir -p "$IN"

# the pre-release of a family this commit published: its tag ends with
# "-<commit, 12>" (<kind>-<YYYYMMDD>.<N>-<commit>), or before those names its
# title with "(kit <commit, 12>)"; the newest of a family when the title names
# no commit (of_commit <kind> [<commit>]: another commit than COMMIT, or newest)
releases=$(gh api --paginate "repos/$REPO/releases?per_page=100" \
    -q '.[] | select(.draft | not) | [.published_at, .tag_name, .name] | @tsv' | sort -r)
of_commit() {
    local commit=${2:-$COMMIT}
    [ "$commit" != newest ] || { newest "$1"; return; }
    awk -F'\t' -v k="$1-" -v t="-${commit:0:12}" -v c="(kit ${commit:0:12})" \
        'index($2, k) == 1 && (substr($2, length($2) - length(t) + 1) == t ||
            substr($3, length($3) - length(c) + 1) == c) { print $2; exit }' <<< "$releases"
}
newest() { awk -F'\t' -v k="$1-" 'index($2, k) == 1 { print $2; exit }' <<< "$releases"; }
# download <tag> <dir> <pattern>...: the files and SHA256SUMS, checked
download() {
    local tag=$1 dir=$2 args=()
    shift 2
    for p in "$@"; do args+=(-p "$p"); done
    mkdir -p "$dir"
    gh release download "$tag" -R "$REPO" -D "$dir" -p SHA256SUMS "${args[@]}"
    (cd "$dir" && sha256sum -c --ignore-missing --quiet SHA256SUMS) ||
        { echo "record-demos.sh: $tag: a file does not match its SHA256SUMS" >&2; exit 1; }
}

# (the kit's xrdp-* pre-releases; before them xrdp-preview-*, which "xrdp-"
# also finds for KIT_COMMIT=newest)
WEB=$(of_commit web) XRDP=$(of_commit xrdp "${XRDP_COMMIT:-}") PIPEWIRE=$(newest pipewire-module-xrdp)
[ -n "$WEB" ] && [ -n "$XRDP" ] ||
    { echo "record-demos.sh: kit ${COMMIT:0:12} published no web-* or xrdp-* pre-release" >&2; exit 1; }
echo "== inputs: $WEB, $XRDP, ${PIPEWIRE:-no pipewire-module-xrdp}"
"$KIT/build/cpu-line.sh"   # which AV2 kernels xrdp's libavm runs here (xrdp-gnome encodes AV2)
download "$WEB" "$IN/web" freerdp-web-page.zip
mkdir -p "$IN/client"
(cd "$IN/client" && python3 -m zipfile -e "$IN/web/freerdp-web-page.zip" .)
download "$XRDP" "$IN/xrdp" '*fc45*'
[ -z "$PIPEWIRE" ] || { download "$PIPEWIRE" "$IN/pw" '*fc45*'; cp "$IN"/pw/*.rpm "$IN/xrdp/"; }
# the gateway script of the page this client was built with
page=$(sed -n 's/^page: freerdp-web //p' "$IN/client/MANIFEST")
curl -fsSL --retry 5 --retry-delay 5 -o "$IN/rdp-gateway.sh" "https://raw.githubusercontent.com/congzhangzh/freerdp-web/$page/rdp-gateway.sh"
chmod +x "$IN/rdp-gateway.sh"
# the Linux client archive the client's release video unpacks: the kit run's
# own (CLIENT_ARCHIVE), else the newest release's, checked
CLIENT=${CLIENT_ARCHIVE:-}
if [ -z "$CLIENT" ] && [[ " ${SERVERS[*]} " == *" client-release "* ]]; then
    latest=$(gh release view -R "$REPO" --json tagName -q .tagName)
    download "$latest" "$IN/native" "sdl3-freerdp-*-linux-x86_64.tar.xz"
    CLIENT=$(find "$IN/native" -name 'sdl3-freerdp-*-linux-x86_64.tar.xz' | head -1)
fi

# the video's name: <name>.mp4, <name>.jpg (freerdp-web's media.json gives
# each its lasting address)
name() {
    case $1 in
        xrdp) echo xrdp-original-xfce ;;
        gnome) echo grd-gnome ;;
        xrdp-gnome) echo xrdp-gnome ;;
        xrdp-kde) echo xrdp-kde ;;
        xrdp-gnome-screens) echo xrdp-gnome-screens ;;
        client-release) echo freerdp-tk-release ;;
        client-uvx) echo freerdp-tk-uvx ;;
    esac
}
# one pattern: <server> + <desktop> <Wayland|Xorg>[, <tag>]...: the tags, comma-separated,
# the codec first, where the server's log names it (xrdp's AV1 encoder), then Two monitors;
# new ones go at the end
title() {
    case $1 in
        xrdp) echo "upstream xrdp + Xfce Xorg" ;;
        gnome) echo "gnome-remote-desktop + GNOME Wayland" ;;
        xrdp-gnome) echo "xrdp + GNOME Wayland, AV1" ;;
        xrdp-kde) echo "xrdp + KDE Plasma Wayland, AV1" ;;
        xrdp-gnome-screens) echo "xrdp + GNOME Wayland, AV1, Two monitors" ;;
        client-release) echo "xrdp + GNOME Wayland, AV1, RDP Kit Client release" ;;
        client-uvx) echo "xrdp + GNOME Wayland, AV1, RDP Kit Client uvx" ;;
    esac
}
caption() {
    local credits="Big Buck Bunny © Blender Foundation, CC BY 3.0; WebGL Aquarium © Google, BSD."
    case $1 in
        xrdp) echo "Debian 13's own xrdp (xrdp's upstream release) with Xfce, reached over SSH and websockify: the page, a session, typing, then Firefox on the server with web video and WebGL, with sound. $credits" ;;
        gnome) echo "gnome-remote-desktop with GNOME Shell on Wayland, headless, on Debian 13: the same visit, with GNOME Console started from the search. $credits" ;;
        xrdp-gnome) echo "rdp-release-kit's xrdp with GNOME on Wayland, Fedora 45: sesman starts a GNOME session and xrdp sends it in AV1, decoded by the browser. The same visit, the terminal started from the search, then Firefox on the server with web video and WebGL, with sound. $credits" ;;
        xrdp-kde) echo "rdp-release-kit's xrdp with KDE Plasma on Wayland (KWin 6.8, Arch): sesman starts Plasma, KWin renders in software (no GPU) and xrdp sends it in AV1, decoded by the browser. The same visit, Konsole started from the launcher, then Firefox on the server with web video and WebGL, with sound. $credits" ;;
        client-release) echo "RDP Kit Client, the connection window that comes with the kit's native clients, on a Linux desktop (Debian 13): the Linux client unpacked from the kit's release, RDP Kit Client started from it (it takes the release's own FreeRDP, though Debian's is installed too), a connection filled in and saved, the password kept in the system keyring. The kit's FreeRDP connects in AV1 to rdp-release-kit's xrdp with GNOME on Wayland (Fedora 45): a terminal, then Firefox there with web video and WebGL, with sound; then RDP Kit Client is started again and a double-click on the saved connection logs in, the password from the keyring. $credits" ;;
        client-uvx) echo "RDP Kit Client from PyPI with plain uvx on a Linux desktop (Debian 13) whose Python has no Tk: RDP Kit Client starts again with uv's own Python, which has it. With the FreeRDP client in its package, the kit's own, taken before Debian's: the same connection, saved with its password in the system keyring, to rdp-release-kit's xrdp with GNOME on Wayland (Fedora 45): a terminal, then Firefox there with web video and WebGL, with sound, in AV1. $credits" ;;
        xrdp-gnome-screens) echo "The page's All screens on a computer with two screens, side by side: rdp-release-kit's xrdp with GNOME on Wayland, Fedora 45. Separate screens gives GNOME a monitor for each screen, the page's screen the primary, where the terminal stays; Super+Shift+Right moves it to the other screen, and closing the second screen's window brings one screen back." ;;
    esac
}

# the test's logs (the server's, the gateway's, the page's), with the demo
keep_logs() {
    local f
    for f in server gateway page client client/driver; do
        [ ! -f "$KIT/dist/test/wasm/$f.log" ] || cp "$KIT/dist/test/wasm/$f.log" "$OUT/$1-${f//\//-}.log"
    done
}

# record <server> <video> <packages>: the session, then its sound. The last
# 30 s show the web video, so they must be heard: a peak above -50 dB (a
# healthy recording peaks near -11 dB, silence is -91). The two screens'
# demo has no sound
record() {
    local peak
    # rdp-kit-client: its sound (the client container's PulseAudio, recorded with the
    # display) is reported, not yet required
    if [[ $1 == client-* ]]; then
        SERVER=xrdp-gnome CLIENT_DEMO=${1#client-} CLIENT_ARCHIVE=$CLIENT DEMO_VIDEO=$2 \
            "$KIT/test/wasm-session.sh" "$IN/client" "$IN/rdp-gateway.sh" "$3" > "$OUT/$1.log" 2>&1 || return 1
        peak=$(ffmpeg -hide_banner -i "$2" -map 0:a -af volumedetect -f null - 2>&1 |
            sed -n 's/.*max_volume: \(-*[0-9.]*\) dB/\1/p')
        echo "NOTE  rdp-kit-client's sound: peak ${peak:-none} dB" >> "$OUT/$1.log"
        return
    fi
    if [ "$1" = xrdp-gnome-screens ]; then
        SERVER=xrdp-gnome DEMO_SCREENS=1 DEMO_VIDEO=$2 "$KIT/test/wasm-session.sh" "$IN/client" "$IN/rdp-gateway.sh" \
            "$3" > "$OUT/$1.log" 2>&1
        return
    fi
    SERVER=$1 DEMO_VIDEO=$2 "$KIT/test/wasm-session.sh" "$IN/client" "$IN/rdp-gateway.sh" "$3" \
        > "$OUT/$1.log" 2>&1 || return 1
    peak=$(ffmpeg -hide_banner -sseof -30 -i "$2" -map 0:a -af volumedetect -f null - 2>&1 |
        sed -n 's/.*max_volume: \(-*[0-9.]*\) dB/\1/p')
    if ! awk -v p="${peak:--91}" 'BEGIN { exit !(p > -50) }'; then
        echo "FAIL  the web video is heard (its last 30 s peak at ${peak:-no sound} dB)" >> "$OUT/$1.log"
        return 1
    fi
    echo "PASS  the web video is heard (peak $peak dB)" >> "$OUT/$1.log"
}

status=0
for server in "${SERVERS[@]}"; do
    echo "== demo: $server"
    raw=$OUT/raw-$server.mp4
    # xrdp-original-xfce: Debian 13's own xrdp (wasm-session.sh's "debian")
    pkgs=$IN/xrdp
    [ "$server" = xrdp ] && pkgs=debian
    # a demo is a recording, not a test of xrdp: one more try when the
    # machine's timing gets in the way (a CI runner now and then)
    if ! record "$server" "$raw" "$pkgs" && ! { mv "$OUT/$server.log" "$OUT/$server-try1.log"
            echo "== $server: a second try"; record "$server" "$raw" "$pkgs"; }; then
        grep -v -E '^\[|systemd|^ *$' "$OUT/$server.log" | tail -30
        keep_logs "$server"
        echo "FAIL  the $server demo"
        status=1
        continue
    fi
    grep -E '^(PASS|demo:)' "$OUT/$server.log"
    keep_logs "$server"
    # as the site's videos: 720p, H.264 CRF 28, AAC 96 kbit/s, a poster from 70 %
    file=$OUT/$(name "$server")
    ffmpeg -v error -y -i "$raw" -vf "scale=1280:720:flags=lanczos,format=yuv420p" -c:v libx264 -crf 28 \
        -preset slow -profile:v high -c:a aac -b:a 96k -movflags +faststart "$file.mp4"
    len=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$raw")
    ffmpeg -v error -y -ss "$(awk -v d="$len" 'BEGIN { printf "%.1f", d * 0.7 }')" -i "$raw" -frames:v 1 \
        -vf scale=1280:720:flags=lanczos -q:v 4 "$file.jpg"
    rm -f "$raw"
done

# demo.json, as freerdp-web's splash reads it: the recorded servers, in the
# splash's order, with what they were recorded with
for server in xrdp-gnome xrdp-gnome-screens xrdp-kde xrdp gnome; do
    if [ -f "$OUT/$(name "$server").mp4" ]; then
        printf '%s\t%s\t%s\n' "$(name "$server")" "$(title "$server")" "$(caption "$server")"
    fi
done > "$OUT/videos.tsv"
for server in client-release client-uvx; do
    if [ -f "$OUT/$(name "$server").mp4" ]; then
        printf '%s\t%s\t%s\n' "$(name "$server")" "$(title "$server")" "$(caption "$server")"
    fi
done > "$OUT/clients.tsv"
python3 - "$OUT" "$COMMIT" "$WEB" "$XRDP" "${PIPEWIRE:-}" << 'EOF'
import datetime, json, re, sys
out, commit, web, xrdp, pw = sys.argv[1:6]
# what the page shows under each video: the day, and the FreeRDP release of the web client (web-<release>-<kit>)
version = re.match(r"web-(\d{8}\.\d+)", web)
when = {"date": f"{datetime.datetime.now(datetime.timezone.utc):%Y-%m-%d}", **({"version": version[1]} if version else {})}
def read(tsv):
    videos = []
    for line in open(f"{out}/{tsv}", encoding="utf-8"):
        name, title, caption = line.rstrip("\n").split("\t")
        videos.append({"title": title, "src": f"demo/{name}.mp4",
                       "poster": f"demo/{name}.jpg", "caption": caption, "recorded": when})
    return videos
videos, clients = read("videos.tsv"), read("clients.tsv")
recorded = {"kit": commit, "web": web, "xrdp": xrdp}
if pw:
    recorded["pipewire-module-xrdp"] = pw
with open(f"{out}/demo.json", "w", encoding="utf-8") as f:
    # "clients": RDP Kit Client's videos, for the page's Get a client, never the splash
    json.dump({"recorded": recorded, "videos": videos, **({"clients": clients} if clients else {})},
              f, indent=2, ensure_ascii=False)
EOF
rm -f "$OUT/videos.tsv" "$OUT/clients.tsv"
rm -rf "$IN"
(cd "$OUT" && sha256sum -- demo.json ./*.mp4 ./*.jpg | sed 's| \./| |' > SHA256SUMS && cat SHA256SUMS)
exit $status
