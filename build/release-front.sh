#!/bin/bash
# The text of a release page around its news, in Markdown: what this is, the files, how to install
# the server (the owner, 2026-12-26: our own server, session manager and web page first, xrdp last).
#
#   release-front.sh <tag> <install.md>   install.md: build/xrdp-install-notes.sh's "Install xrdp"
#
# From the environment, a cell of the table each: a file's name in backquotes, or the sentence that
# names the newest release with it: HOST_LINUX HOST_LINUX_ARM HOST_WINDOWS HOST_WINDOWS_ARM HOST_MAC
# WEB APP_LINUX APP_LINUX_ARM APP_WINDOWS APP_WINDOWS_ARM APP_MAC XRDP; and MAC_NOTE (signed or not),
# NOTE (systems left out), FREERDP, FREERDP_COMMIT, XRDP_NOTE, DEMO_NOTE, GITHUB_SHA, GITHUB_REPOSITORY.
# "<!-- news -->" stays in the page: the version's own notes go there, under "What's new in <tag>".
set -euo pipefail

TAG=${1:?tag}
INSTALL=${2:?install.md}

cat << 'EOF'
**Your own computers, within reach: one FreeRDP solution, from the server to the browser.** Free, open source, and made to work together:

- **The shadow server** runs on the computer you want to reach: Linux, Windows or Mac. It shows that computer's own desktop, with sound.
- **The session manager (sesman)** makes a Linux computer ready for everybody who uses it: one port, and each person lands in their own desktop. If you like, it starts one when nobody is logged in: GNOME, KDE Plasma, sway or [Soul](https://congzhangzh.github.io/freerdp-web/soul.html), our own.
- **The web page, [FreeRDP Web](https://congzhangzh.github.io/freerdp-web/),** is FreeRDP itself, running in your browser. Nothing to install where you sit. It can talk straight to our Linux server; for Windows and Mac it needs a small gateway.
- **The app, RDP Kit Client,** for Linux, Windows and Mac: your saved connections in one window.

All four are built from the same FreeRDP source. Start with two commands: `uvx rdp-kit-server@latest install` on the computer you want to reach, `uvx rdp-kit-client@latest` where you sit. **xrdp** is here too, as another way on Linux, with its own login screen.

<!-- news -->
EOF

[ -z "${NOTE:-}" ] || printf '\n**%s**\n' "$NOTE"   # systems left out of this release
# <what> <for> <file cell> <start, for a file that is there>
row() {
    case "$3" in
    '`'*) printf '| %s | %s | %s | %s |\n' "$1" "$2" "$3" "$4" ;;
    *) printf '| %s | %s | %s | |\n' "$1" "$2" "${3:?no file and no word where it is: $1 $2}" ;;
    esac
}
# the clips stand in this commit's docs/media
cat << EOF

## See it work

<table>
<tr>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#web-soul"><img src="https://raw.githubusercontent.com/$GITHUB_REPOSITORY/$GITHUB_SHA/docs/media/web-soul.webp" alt="Soul, our own Linux desktop, in a browser"></a><br><b>Soul, our own Linux desktop, in a browser</b></td>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#web-sesman-soul"><img src="https://raw.githubusercontent.com/$GITHUB_REPOSITORY/$GITHUB_SHA/docs/media/web-sesman-soul.webp" alt="The session manager: your desktop waits for you"></a><br><b>The session manager: your desktop waits for you</b></td>
</tr>
<tr>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#windows-host"><img src="https://raw.githubusercontent.com/$GITHUB_REPOSITORY/$GITHUB_SHA/docs/media/windows-host.webp" alt="Windows, shared by the shadow server"></a><br><b>Windows, shared by the shadow server</b></td>
<td width="50%"><img src="https://raw.githubusercontent.com/$GITHUB_REPOSITORY/$GITHUB_SHA/docs/media/mac-host.webp" alt="A Mac's own screen"><br><b>A Mac's own screen</b></td>
</tr>
</table>

Click a clip for the whole film; [all films](https://congzhangzh.github.io/freerdp-web/#intro). A script records them, from the real programs. Big Buck Bunny © Blender Foundation, CC BY 3.0; WebGL Aquarium © Google, BSD.
EOF
printf '\n## Downloads\n\n| What | For | File | Start |\n|---|---|---|---|\n'
server='`uvx rdp-kit-server@latest install`'
app='`uvx rdp-kit-client@latest`'
row '**Shadow server with session manager**' 'Linux x86_64' "$HOST_LINUX" "$server"
row '' 'Linux ARM64' "$HOST_LINUX_ARM" "$server"
row '**Shadow server**' 'Windows x86_64' "$HOST_WINDOWS" "$server; it runs as a Windows service, the logon and lock screens included"
row '' 'Windows 11 on ARM64' "$HOST_WINDOWS_ARM" "$server"
row '' 'Mac, Apple Silicon' "$HOST_MAC" "$server; then allow two permissions in System Settings: Screen & System Audio Recording, and Accessibility"
printf '| %s | %s | %s | %s |\n' '**Web page**' 'your browser. We test whole sessions in Chrome; the page itself is also checked in Firefox and Safari' \
    "nothing to install; for a copy of your own: $WEB" 'open [FreeRDP Web](https://congzhangzh.github.io/freerdp-web/)'
row '**App**' 'Linux x86_64' "$APP_LINUX" "$app; or unpack the file and start \`rdp-kit-client\`"
row '' 'Linux ARM64' "$APP_LINUX_ARM" "$app"
row '' 'Windows x86_64' "$APP_WINDOWS" "$app; or unzip and double-click \`rdp-kit-client.cmd\`"
row '' 'Windows ARM64' "$APP_WINDOWS_ARM" "$app"
row '' 'Mac, Apple Silicon' "$APP_MAC" "$app; or unpack and double-click \`RDP Kit Client.app\` (keep it in its folder)"
printf '| %s | %s | %s | |\n\n' '**xrdp**, another way on Linux' 'Debian, Ubuntu, Fedora' "$XRDP"

cat << 'EOF'
## Install the server

On the computer you want to reach, Linux, Windows or Mac:

1. Install [uv](https://docs.astral.sh/uv/getting-started/installation/), once.
2. `uvx rdp-kit-server@latest install`. It picks the right way for this computer, asks for administrator rights once, and says what it adds. On Linux with GNOME, KDE Plasma or sway that is the session manager. On a Mac, allow the two permissions it names.
3. `uvx rdp-kit-server doctor` checks it. A problem comes with its fix.

**Then connect, from the app.** Run `uvx rdp-kit-client@latest` where you sit. The server listens only on its own computer, on port 3388, so you come in through SSH; the app can open that tunnel for you.

**Or straight from the browser, to a Linux computer.** Give the server the computer's address in your private network, a VPN or a mesh, never a public one: `uvx rdp-kit-server@latest install --bind <that address> --enable-quic`. Log in to your desktop there, then `uvx rdp-kit-server link` prints a link. Open it in Chrome. Edge should work the same way, but we haven't tried it.

**A Linux computer where nobody is logged in:** `uvx rdp-kit-server@latest install --mode headless`. The session manager then starts a desktop for you when you connect.

By hand, from the files above: [the README's chapter "Shadow server"](https://github.com/congzhangzh/rdp-release-kit#shadow-server-share-this-computers-own-screen).

EOF
cat "$INSTALL"
cat << EOF

## About this version

Version $TAG, built and tested in public from commit [${GITHUB_SHA:0:12}](https://github.com/$GITHUB_REPOSITORY/commit/$GITHUB_SHA) of this project, with FreeRDP from our release $FREERDP (commit [${FREERDP_COMMIT:0:12}](https://github.com/congzhangzh/FreeRDP/commit/$FREERDP_COMMIT)). Published once, never replaced.$XRDP_NOTE

The Linux client runs on glibc 2.34 and newer (RHEL 9, Debian 12, Ubuntu 22.04, Fedora 35 and newer) with PulseAudio's or PipeWire's libpulse; nothing else to install. The macOS client runs on macOS 12 and newer. $MAC_NOTE Check a download: \`sha256sum -c --ignore-missing SHA256SUMS\`; its origin: \`gh attestation verify <file> -R $GITHUB_REPOSITORY\`. Each archive's MANIFEST lists what it was built from.

$DEMO_NOTE
EOF
