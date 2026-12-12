#!/bin/bash
# The "Install xrdp" section of the rolling release's notes, in Markdown:
# one row per release in distros.list, with the sessions its packages have
# (its marks), and a command that downloads and installs them on x86_64
# and ARM64 alike:
#
#   build/xrdp-install-notes.sh [--json] <dir> <download URL>
#
# --json prints the same as data for the site's "Get a server" page (the
# release's install.json): {"server": [{"name", "sessions", "command",
# "more": [{"what", "command"}]}], "start", "av2"}; "av2" ({"what",
# "command"}) only when the packages have AV2. Where <dir> has the kit's Mutter
# for a Fedora release (build/build-mutter.sh), its command is offered too.
#
# <dir> holds the release's assets (the xrdp, xorgxrdp and, for Fedora,
# pipewire-module-xrdp packages, named as uploaded: '~' and '+' are '.'),
# <download URL> is where they are, e.g.
# https://github.com/<owner>/<repo>/releases/download/<tag>. Each image is
# asked for its name (ID-VERSION_ID, or the codename of Debian testing), as
# build-xrdp-pkg.sh names its packages; ENGINE runs it (docker, podman).
#
#   build/xrdp-install-notes.sh [--json] --absent [<previous install.json>]
#
# is a release whose xrdp build failed (xrdp is optional: the shadow server
# and its session manager come first, and a failed xrdp never holds back the
# release or the site): one plain paragraph in place of the section, which
# points at the release whose xrdp packages still work, named in the previous
# release's install.json ("xrdp_release", else its "release"). --json prints
# that file's xrdp part ("server", "start", "av2": its links lead to that
# release's packages, which stay) with "xrdp_release", so the site's
# "Get a server" keeps working; without a previous file, an empty "server".
set -euo pipefail

KIT=$(cd "$(dirname "$0")/.." && pwd)
JSON=
[ "${1:-}" != --json ] || { JSON=1; shift; }
if [ "${1:-}" = --absent ]; then
    PREV=${2:-}
    [ -n "$PREV" ] && [ -s "$PREV" ] && jq -e 'type == "object"' "$PREV" > /dev/null 2>&1 || PREV=
    if [ -n "$JSON" ]; then
        if [ -n "$PREV" ]; then
            jq '{server: (.server // []), start: (.start // "sudo systemctl enable --now xrdp")}
                + (if .av2 then {av2} else {} end)
                + (if (.xrdp_release // .release) then {xrdp_release: (.xrdp_release // .release)} else {} end)' "$PREV"
        else
            jq -n '{server: [], start: "sudo systemctl enable --now xrdp"}'
        fi
        exit 0
    fi
    from=
    [ -z "$PREV" ] || from=$(jq -r '.xrdp_release // .release // empty' "$PREV")
    url=
    [ -z "$from" ] || url=$(jq -r --arg r "$from" 'if .release == $r then (.url // empty) else empty end' "$PREV")
    [ -n "$url" ] || [ -z "$from" ] || url="https://github.com/${GITHUB_REPOSITORY:-congzhangzh/rdp-release-kit}/releases/tag/$from"
    printf '## Install xrdp\n\n'
    if [ -n "$from" ]; then
        printf 'The xrdp packages are not in this release: their build failed. The xrdp packages of release [%s](%s) still work with it: install them from there (its "Install xrdp").\n' "$from" "$url"
    else
        printf "The xrdp packages are not in this release: their build failed. The previous release's xrdp packages still work with it.\n"
    fi
    exit 0
fi
DIR=$1 URL=$2
ENGINE=${ENGINE:-$(command -v docker || command -v podman)}

# one asset, by glob, for the x86_64 build: its name, or nothing
asset() { (cd "$DIR" && find . -maxdepth 1 -name "$1" -printf '%f\n' | head -1); }
# Fedora's xorgxrdp commands, printed after the table
XORG=$(mktemp)
trap 'rm -f "$XORG" "$XORG.rows" "$XORG.mutter"' EXIT
: > "$XORG.mutter"

START='sudo systemctl enable --now xrdp'
# AV2: in the packages when xrdp was configured with --enable-av2, which xrdp
# records in its binary (xrdp --version prints it); asked of one Debian package.
# The packages put "AV2" first in gfx.toml's codec order; the command puts AV1 first again
AV2_OFF='sudo sed -i '"'"'s/^order = \[ "AV2", "AV1"/order = [ "AV1"/'"'"' /etc/xrdp/gfx.toml && sudo systemctl restart xrdp'
AV2=
deb=$(asset "xrdp_[0-9]*_amd64.deb")
if [ -n "$deb" ]; then
    unpacked=$(mktemp -d)
    dpkg-deb -x "$DIR/$deb" "$unpacked"
    grep -a -q -- "--enable-av2" "$unpacked/usr/sbin/xrdp" && AV2=1
    rm -rf "$unpacked"
fi
# one release's row: name, sessions, command, and Fedora's xorgxrdp and
# Mutter commands
row() {
    if [ -n "$JSON" ]; then
        jq -cn --arg n "$1" --arg s "$2" --arg c "$3" --arg x "${4:-}" --arg m "${5:-}" \
            '{name: $n, sessions: $s, command: $c,
              more: ([if $x == "" then empty else {what: "Xorg session (xorgxrdp)", command: $x} end,
                      if $m == "" then empty else {what: "Optional: GNOME'"'"'s Mutter with our fix for windows on the wrong monitor (GNOME/mutter!5438)", command: $m} end])}'
    else
        printf '| %s | %s | `%s` |\n' "$1" "$2" "$3"
    fi
}

[ -n "$JSON" ] || cat << 'EOF'
## Install xrdp

The packages hold our release of xrdp (its development branch with Wayland
sessions, AV1 and pacing) and xorgxrdp's development branch, for Xorg and
Wayland sessions. They replace xrdp 0.10.6.1 and the kit's earlier preview
packages (their version sorts higher). Pick the session on xrdp's login
screen. Fedora is Wayland first: GNOME is the default and the command
installs no xorgxrdp (the Xorg session's driver; see below the table).
Debian and Ubuntu keep Xorg as the default.

| Release | Sessions | Download and install (x86_64 and ARM64) |
|---|---|---|
EOF
grep -v -E '^\s*(#|$)' "$KIT/distros.list" | while read -r image rest; do
    xorg= mutter=
    # shellcheck disable=SC2016 # expanded by the container shell
    distro=$("$ENGINE" run --rm "$image" sh -c '. /etc/os-release; echo "$ID-${VERSION_ID:-$VERSION_CODENAME}"')
    wayland=GNOME
    [[ " $rest " == *" no-kde "* ]] || wayland+=", KDE Plasma"
    # sway writes its name in lowercase
    [[ " $rest " == *" no-sway "* ]] || wayland+=", sway"
    # a line per kind ("<kind>: …", which the site's page shows a line each), the login
    # screen's default named: Xorg on Debian and Ubuntu
    sessions="Wayland: $wayland; Xorg: the default session"
    case $distro in
    fedora-*)
        fc=fc${distro#fedora-}
        name="Fedora ${distro#fedora-}"
        # Wayland first: GNOME is the default; Xorg needs xorgxrdp, its command below the table
        sessions="Wayland: ${wayland/GNOME/GNOME (the default)}; Xorg: with xorgxrdp, below"
        cmd="sudo dnf install"
        for p in xrdp pipewire-module-xrdp xorgxrdp; do
            f=$(asset "$p-[0-9]*.$fc.x86_64.rpm")
            [ -n "$f" ] || { echo "xrdp-install-notes.sh: no $p for $distro in $DIR" >&2; exit 1; }
            f="$URL/${f%.x86_64.rpm}.\$(uname -m).rpm"
            if [ $p = xorgxrdp ]; then
                xorg="sudo dnf install $f"
                # shellcheck disable=SC2016 # Markdown's backquotes
                printf -- '- %s: `sudo dnf install %s`\n' "$name" "$f" >> "$XORG"
            else
                cmd+=" $f"
            fi
        done
        # the kit's Mutter, where it has one for this release
        f=$(asset "mutter-[0-9]*.$fc.x86_64.rpm")
        c=$(asset "mutter-common-[0-9]*.$fc.noarch.rpm")
        if [ -n "$f" ] && [ -n "$c" ]; then
            mutter="sudo dnf install $URL/${f%.x86_64.rpm}.\$(uname -m).rpm $URL/$c"
            # shellcheck disable=SC2016 # Markdown's backquotes
            printf -- '- %s: `%s`\n' "$name" "$mutter" >> "$XORG.mutter"
        fi ;;
    *)
        case $distro in
        debian-[0-9]*) name="Debian ${distro#debian-}" ;;
        debian-*) name="Debian testing (${distro#debian-})" ;;
        ubuntu-*) name="Ubuntu ${distro#ubuntu-}" ;;
        *) name=$distro ;;
        esac
        cmd="cd /tmp"
        for p in xrdp xorgxrdp; do
            f=$(asset "${p}_[0-9]*.${distro}_amd64.deb")
            [ -n "$f" ] || { echo "xrdp-install-notes.sh: no $p for $distro in $DIR" >&2; exit 1; }
            cmd+=" && curl -fLO $URL/${f%_amd64.deb}_\$(dpkg --print-architecture).deb"
        done
        # Debian and Ubuntu package PipeWire's xrdp module themselves
        cmd+=" && sudo apt install ./xrdp_*.deb ./xorgxrdp_*.deb pipewire-module-xrdp" ;;
    esac
    row "$name" "$sessions" "$cmd" "$xorg" "$mutter"
done > "$XORG.rows"
if [ -n "$JSON" ]; then
    jq -s --arg start "$START" --arg av2 "${AV2:+$AV2_OFF}" \
        '{server: ., start: $start} + (if $av2 == "" then {} else
          {av2: {what: "AV2 is on: xrdp sends it to the clients that offer it (the kit'"'"'s FreeRDP clients and FreeRDP Web), AV1 to the others. To put AV1 first again", command: $av2}} end)' \
        "$XORG.rows"
    exit 0
fi
cat "$XORG.rows"
cat << 'EOF'

On Fedora, the Xorg session needs this release's xorgxrdp as well (not
Fedora's own, which is built for xrdp 0.10):

EOF
cat "$XORG"
if [ -s "$XORG.mutter" ]; then
    cat << 'EOF'

Optional, on Fedora 45: GNOME's Mutter with our fix for a window that lands on
the wrong monitor when the client's screens are set (GNOME/mutter!5438, not
merged yet). It is Fedora's own package with the fix; Fedora's next mutter
update replaces it, and the fix with it.

EOF
    cat "$XORG.mutter"
fi
cat << 'EOF'

Then start it: `sudo systemctl enable --now xrdp`. Whether a package has the
Wayland sessions: `rpm -ql xrdp | grep libwlup` (Fedora) or
`dpkg -L xrdp | grep libwlup` (Debian, Ubuntu) names `libwlup.so`; the login
screen lists them as `[GNOME]`, `[KDE]` and `[Wayland]` (sway) in
`/etc/xrdp/xrdp.ini`. KDE needs KWin's rendering: from KWin 6.8 in software
with `/dev/udmabuf` (the user in its group, often `kvm`), before that a DRM
render node (a GPU, or the `vgem` module).
EOF
if [ -n "$AV2" ]; then
    printf '\n### AV2\n\n%s\n\n`%s`\n\n%s\n' \
        "These packages have AV2 (libavm) next to AV1, and AV2 is first in xrdp's codec order: xrdp sends AV2 to the clients that offer it, the kit's FreeRDP clients and FreeRDP Web among them, and AV1 or H.264 to the others. To put AV1 first again:" \
        "$AV2_OFF" \
        "AV2 makes smaller frames for the same picture, for more processor time on both sides: the server encodes with libavm, and FreeRDP Web decodes in the page, in software (no browser decodes AV2 yet)."
fi
