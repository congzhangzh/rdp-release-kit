# rdp-release-kit

**English** · [日本語](README.ja.md) · [Français](README.fr.md) · [中文](README.zh.md)

**Your own computers, within reach: one FreeRDP solution, from the server to the browser.** Free, open source, and made to work together:

- **The shadow server** runs on the computer you want to reach: Linux, Windows or Mac. It shows that computer's own desktop, with sound.
- **The session manager (sesman)** makes a Linux computer ready for everybody who uses it: one port, and each person lands in their own desktop. If you like, it starts one when nobody is logged in: GNOME, KDE Plasma, sway or [Soul](https://congzhangzh.github.io/freerdp-web/soul.html), our own.
- **The web page, [FreeRDP Web](https://congzhangzh.github.io/freerdp-web/),** is FreeRDP itself, running in your browser. Nothing to install where you sit. It can talk straight to our Linux server; for Windows and Mac it needs a small gateway.
- **The app, RDP Kit Client,** for Linux, Windows and Mac: your saved connections in one window.

All four are built from the same FreeRDP source. Start with two commands: `uvx rdp-kit-server@latest install` on the computer you want to reach, `uvx rdp-kit-client@latest` where you sit. On a Mac, a release can come without Mac files for a while, and `@latest` then finds nothing; `uv tool install --upgrade rdp-kit-server` and `uv tool install --upgrade rdp-kit-client` take the newest one that has them. **xrdp** is here too, as another way on Linux, with its own login screen.

This is an independent community project. It is built on [FreeRDP](https://github.com/FreeRDP/FreeRDP), but it is not an official FreeRDP or xrdp project. Our FreeRDP comes from [our branch](https://github.com/congzhangzh/FreeRDP), whose changes are on their way upstream. Every version is built in public, and each file's origin can be checked.

## See it work

<table>
<tr>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#web-soul"><img src="docs/media/web-soul.webp" alt="Soul, our own Linux desktop, in a browser"></a><br><b>Soul, our own Linux desktop, in a browser</b></td>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#web-sesman-soul"><img src="docs/media/web-sesman-soul.webp" alt="The session manager: your desktop waits for you"></a><br><b>The session manager: your desktop waits for you</b></td>
</tr>
<tr>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#windows-host"><img src="docs/media/windows-host.webp" alt="Windows, shared by the shadow server"></a><br><b>Windows, shared by the shadow server</b></td>
<td width="50%"><img src="docs/media/mac-host.webp" alt="A Mac's own screen"><br><b>A Mac's own screen</b></td>
</tr>
</table>

Click a clip for the whole film; [all films](https://congzhangzh.github.io/freerdp-web/#intro). A script records them, from the real programs. Big Buck Bunny © Blender Foundation, CC BY 3.0; WebGL Aquarium © Google, BSD.

## Download

You don't have to download anything by hand: the two commands above bring the right files.

- **The server:** `uvx rdp-kit-server@latest install`. More in [Shadow server](#shadow-server-share-this-computers-own-screen) and [The session manager](#the-session-manager-runs-as-root).
- **The web page:** [open it](https://congzhangzh.github.io/freerdp-web/). How to connect: [freerdp-web](https://github.com/congzhangzh/freerdp-web#connect).
- **The app:** `uvx rdp-kit-client@latest`.
- **The files themselves:** [the latest release](https://github.com/congzhangzh/rdp-release-kit/releases/latest), with a table per system, the checksums, and how to check a file's origin.
- **xrdp**, another way on Linux: [xrdp packages](#xrdp-packages).

**To use the downloaded files directly:** unpack the client for your platform and start `rdp-kit-client` (Windows:
double-click `rdp-kit-client.cmd`; macOS: double-click `RDP Kit Client.app` in the unpacked
folder, and keep it there; macOS asks once whether to open an app downloaded from the internet): RDP Kit Client, a window to save and open
connections; it brings its own Python and Tk, nothing to install. Its old name,
`freerdp-tk` (`freerdp-tk.cmd`, `freerdp-tk.command`), still works: it says so and
starts `rdp-kit-client`. On macOS, open the `.command` files from Terminal: a double-click on them is refused. Or run the client
directly: `bin/sdl-freerdp /v:server /u:user` (Windows: `sdl-freerdp.exe`).
The release notes have a table per platform, the checksums and how to
verify a file's origin.

<!-- camera-client -->
Camera (clients): to share this computer's camera, tick Camera in RDP Kit Client, or add /dvc:rdpecam to the command line. It needs a client from release 20261128.2 or newer: an older client refuses to connect when given it.
<!-- /camera-client -->

**USB devices (preview, not yet tried on real devices):** the Linux, macOS and Windows clients can lend a USB device to the remote computer while you're connected: tick it in RDP Kit Client's "USB devices (preview)" list, or add `/usb:id:<vid>:<pid>` to the command line (`lsusb` shows the two numbers). Nothing is shared unless you choose it. On Linux the client needs write access to that device; give it once, as root, with a rule for that device only, then plug the device in again: `echo 'SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="<vid>", ATTR{idProduct}=="<pid>", TAG+="uaccess"' | sudo tee /etc/udev/rules.d/70-freerdp-usb-<vid>-<pid>.rules && sudo udevadm control --reload`. On a Mac, a device that macOS uses itself (a USB stick, for example) needs the connection to run as administrator. RDP Kit Client asks first, then macOS asks for your password; for that connection the whole client runs as administrator (root). From Terminal, in the unpacked folder: `sudo bin/sdl-freerdp /v:<server> /u:<user> /usb:id:<vid>:<pid>` (only the connection runs as root, not the RDP Kit Client window). **On Windows**, the client can use a device only after you give that device the WinUSB driver, once, with the free tool Zadig (https://zadig.akeo.ie): plug the device in, run Zadig (it asks for administrator rights), choose Options → List All Devices, pick your device (check that "USB ID" shows its `<vid> <pid>`), choose WinUSB as the driver, then click Replace Driver. ⚠️ **The device then leaves its normal Windows driver:** on this computer a USB stick no longer shows up as a drive, and a printer or phone no longer works with its own apps, until you put the driver back. Zadig lists every device, so never pick your keyboard, mouse, a hub, or the disk Windows runs from. To put the driver back: open Device Manager, right-click the device (under "Universal Serial Bus devices"), choose Uninstall device, tick "Attempt to remove the driver for this device", then unplug the device and plug it in again; Windows installs its own driver. Plug the device in before you connect: the Windows client doesn't see a device plugged in during the session. Windows' own Remote Desktop receives USB; our Linux server does too, when its administrator turns it on (see "USB on the Linux server"). **In the browser:** in Chrome or Edge, the web page can share a USB device too: click "Share a USB device (preview)" before you connect, then pick it in the browser's list. A web page can't share USB sticks, keyboards, mice, security keys, webcams or sound devices; serial adapters, development boards and printers work. On Windows the device needs WinUSB (Zadig, above); on Linux, the same rule as for the client.

**Windows without Zadig: usbipd-win.** If you install the free program usbipd-win (from its own authors, not part of the kit), the device keeps its normal Windows driver and doesn't need Zadig. Once, as administrator (in PowerShell or Terminal): install it with `winget install usbipd`, then share the device with `usbipd bind --busid <busid>` (`usbipd list` shows the busid). The device keeps working on this computer as usual; it is taken away only while you lend it in a session, and comes back when you disconnect. RDP Kit Client uses usbipd-win by itself when it's installed. ⚠️ **usbipd-win lets other computers on your local network take a shared device**, so turn its firewall rule off; RDP Kit Client doesn't need it: `Disable-NetFirewallRule -DisplayName usbipd`. If you also use usbipd-win with WSL, keep the rule and share only the devices you mean to. When you tick a device, RDP Kit Client does the steps itself and asks before each one: install usbipd-win, limit it to this computer, share the device. Windows asks for administrator rights. A device stays shared until `usbipd unbind --busid <busid>`.

**Copying files, Windows app:** it copies text and pictures between your computer and the session, but no files yet. The Linux app copies files.

**UDP (optional):** tick "Use UDP when the server offers it" in RDP Kit Client, or add `/multitransport:udp`, to use RDP's UDP transport with a server that offers it on a direct connection (Windows' own Remote Desktop, or our server installed with `--enable-udp`). By default the clients use TCP only.

To share a computer's own screen (Windows, Linux or a Mac), take its
`freerdp-host-*` archive: see [Shadow server](#shadow-server-share-this-computers-own-screen).

## Shadow server: share this computer's own screen

The kit's first product, and its most tested one. FreeRDP's shadow server shares the
screen a computer already shows, the desktop of whoever is at it, with any RDP client:
the kit's FreeRDP clients and RDP Kit Client, FreeRDP Web in a browser, or Windows' own Remote
Desktop Connection. It works like VNC or Remote Assistance, but over RDP, with the picture
in AV1 4:2:0, encoded on the graphics card where it has an AV1 encoder. On Linux, the
session manager can also start a desktop for each user; see
[The session manager](#the-session-manager-runs-as-root).

| | Windows (first) | Linux | macOS (Apple Silicon) |
|---|---|---|---|
| File | `freerdp-host-<version>-windows-x86_64.zip`, `-windows-aarch64.zip` | `freerdp-host-<version>-linux-x86_64.tar.xz`, `-linux-aarch64.tar.xz` | `freerdp-host-<version>-macos-arm64.zip` |
| Runs as | a Windows service, `freerdp-shadow-service`, which runs the server as SYSTEM on the console session: the logon and lock screens, UAC prompts and Ctrl+Alt+Del too | the [session manager](#the-session-manager-runs-as-root), `freerdp-shadow-sesman`: a root system service that hands each user to a shadow server in their own GNOME session (Mutter, Wayland or X11), and starts a headless GNOME for a user who has none; or, without root, a systemd [user unit](#the-user-unit-your-own-desktop-no-root), `freerdp-shadow.service`, in the desktop session you're in: GNOME, or any other X11 desktop | a root LaunchDaemon, `io.github.congzhangzh.freerdp-shadow.daemon`, with an agent (`freerdp-shadow-agent`) in the session on the console: the login window, then your desktop, on one connection; or, without root, a LaunchAgent in your login session (`FreeRDP-Shadow.app`) |
| AV1 4:2:0 | on the graphics card through Media Foundation when it has an AV1 encoder (tested: an NVIDIA laptop GPU), else libaom | on the graphics card through VA-API (not yet proven on a real GPU), else libaom | libaom (no Apple chip encodes AV1) |
| Also | AV2 (libavm), H.264 AVC420 from Media Foundation for clients without AV1, the PC's sound | AV2, the session's sound (PipeWire), keys through libei | AV2, H.264 and HEVC from VideoToolbox (HEVC: server `/gfx-hevc:i420`; client FreeRDP Web, Extra options `/gfx:HEVC:i420,AVC420`), the Mac's sound |
| Login | a Windows account (Network Level Authentication) | your own account (PAM, over TLS): the session manager hands you to your own GNOME; the user unit lets in the desktop's owner only | a local macOS account (PAM, over TLS): through the daemon, any local user but root at the login window (then you log in on the login window, as at the Mac), or the user on the console; the LaunchAgent lets in its own user only |
| Camera | Camera (Windows): a connected client's camera appears to Windows apps as "FreeRDP Camera". It needs Windows 11 or Windows Server 2025 (build 22000 or later); Windows Server 2022 has no virtual cameras. One client's camera at a time, the first that shares one; view-only clients can't share. The client's camera runs only while an app reads the virtual camera. If an app on the server sees no camera, allow it in Settings > Privacy & security > Camera: turn on Camera access and Let desktop apps access your camera. | Camera (Linux server): a connected client's camera appears to apps on this computer as "FreeRDP Camera". It needs the v4l2loopback module from your distribution, loaded with that name; the archive's README.txt has the commands. The client's camera runs only while an app reads it (v4l2loopback 0.13 or later; with Ubuntu 24.04's 0.12.7 it runs while the client is connected). One client's camera at a time; view-only clients can't share. | Camera (macOS server): needs the signed build, which is not released yet; this build has no server camera. The macOS client's camera works. |
| Drives | not yet | a client's shared folders appear in `~/RemoteDrives/<name>` while it's connected (preview; needs `fuse3`) | not yet |
| Tested in CI, every release | Windows Server 2025 (x86_64) and Windows 11 on ARM: AV1, Windows logins, Ctrl+Alt+Del, the lock screen, two monitors (x86_64), FreeRDP Web | GNOME headless and Xfce, on x86_64 and ARM64: the session manager (a logged-in and a headless GNOME), the user unit, AV1, AV2, keys, sound, another account refused | a GitHub macOS runner: an AV1 and an AV2 session against the LaunchAgent, and the daemon mode installed as below (the runner can't show its login window) |

`<version>` is the release's own number (for example 20261128.3): every download in a release carries it, and FreeRDP's own version is inside, in MANIFEST.

### Install

**Windows**, in an administrator's PowerShell, in the unzipped folder:

```powershell
.\freerdp-shadow-service.exe install --allow-sas -- /bind-address:127.0.0.1 /port:3388 /gfx-av1 /gfx-av2 -gfx-avc444
```

It starts at once and with Windows, on port 3388: the shadow server listens on 3388 on every
OS, so 3389 stays free for Windows' own Remote Desktop. AV1 only: `/gfx-av2:off` instead of `/gfx-av2`.
`--allow-sas` lets the service send Ctrl+Alt+Del (the policy SoftwareSASGeneration); leave
it out if you don't want that. Remove it with `.\freerdp-shadow-service.exe uninstall`,
which also puts that policy back as install found it. Without a service, for the logged-on
user's desktop only: `.\freerdp-shadow-cli.exe /bind-address:127.0.0.1 /port:3388 /gfx-av1 /gfx-av2`.

**Linux** with GNOME, as root: the session manager. One service for every user of the
computer, there before anyone logs in; a user with no GNOME session can get a headless one
(details in [The session manager](#the-session-manager-runs-as-root)):

```sh
sudo tar -xJf freerdp-host-*-linux-$(uname -m).tar.xz -C /opt
sudo mv /opt/freerdp-host-*-linux-$(uname -m) /opt/freerdp-host
sudo chown -R root:root /opt/freerdp-host
sudo cp /opt/freerdp-host/freerdp-shadow-sesman.service /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now freerdp-shadow-sesman.service
```

Without root, or on another X11 desktop: the user unit, as yourself, in the desktop session
you want to share (details in [The user unit](#the-user-unit-your-own-desktop-no-root)):

```sh
tar -xJf freerdp-host-*-linux-$(uname -m).tar.xz
mkdir -p ~/.local/opt ~/.config/systemd/user
mv freerdp-host-*-linux-$(uname -m) ~/.local/opt/freerdp-host
cp ~/.local/opt/freerdp-host/freerdp-shadow.service ~/.config/systemd/user/
systemctl --user daemon-reload && systemctl --user enable --now freerdp-shadow.service
```

Both listen on 3388: install one or the other.

**A locked desktop:** if your GNOME or KDE Plasma desktop is locked, logging in over RDP with your account's password unlocks it, so you type your password only once. The computer's own screen then shows the unlocked desktop too: anyone sitting at it can see and use it. It locks again when you disconnect.

**GNOME 51: typing does nothing after you log in to a locked desktop.** Click into the window once before you type; if the overview opens, click again. This is a known fault in GNOME 51.

**Screens on the server:** with virtual screens on GNOME, each connection chooses what happens to the session's screens: Auto, Make new screens, or Keep the server's (`/screens-on-server:auto|make|keep`; in RDP Kit Client: Screens on the server). Make new screens removes the extra ones; their windows move to the screens that stay. The screens belong to the device that made them: a second device doesn't change them while the first is connected.

**Choose your desktop:** a session the session manager starts for you is GNOME unless you choose another: write `plasma`, `sway`, `soul` (or `gnome`) in the file `~/.config/freerdp/sesman/desktop` (`mkdir -p ~/.config/freerdp/sesman && echo plasma > ~/.config/freerdp/sesman/desktop`), and your next new session uses it. **[Soul](https://github.com/congzhangzh/soul-desktop)**, a small desktop written in Python, is installed for your own account (`~/.local/bin/soul`) and starts beside a desktop you already have. **KDE Plasma** (KWin 6.8 or newer) has the picture, keys and pointer, resizing and several monitors, the clipboard (text both ways; with our Linux app also files both ways, and pictures you copy in the session), sound, your shared drives, and reconnecting to the same session. With KDE, the main monitor's desktop can come out a little smaller than your window: up to 7 pixels narrower and 1 pixel shorter, and that thin edge stays black. Without a GPU, KWin draws in software through `/dev/udmabuf`, and your account must be able to open it: `ls -l /dev/udmabuf` shows its group (often `kvm`); add yourself with `sudo usermod -aG kvm $USER` (that group's name), then sign out and in again.

**sway** (1.12 or newer): write `sway` in the same file. It has the picture, keys and pointer, resizing and several monitors, the clipboard (text both ways; with our Linux app also files both ways, and pictures you copy in the session), sound, your shared drives, and reconnecting to the same session. Your own computer draws the mouse pointer, as on GNOME and KDE, so it stays sharp and follows your hand; with an older sway it can be part of the picture. Other compositors built on wlroots may work too, with one monitor, but only sway is tested. Not yet: unlocking a locked desktop with your RDP login.

**Your own Plasma or sway:** if you're already logged in to KDE Plasma or sway on this computer, the session manager shares that desktop as it is: its own monitors, which your client scales. The computer's own screen shows everything you do, so anyone sitting at it can see and use it. If that desktop is locked, the RDP login unlocks Plasma; on sway you see its lock screen and type your password there. When you disconnect, a KDE desktop that was locked when you connected is locked again. A sway desktop isn't locked for you, so lock it yourself before you disconnect if someone could be at the computer.

**macOS**, after unzipping, as an administrator: the daemon. One server for the Mac, there before
anyone logs in: it shows the login window and follows you into your desktop on the same connection:

```sh
sudo bash ./install-daemon.sh
```

It installs the app in /Applications, the server as a root LaunchDaemon on 127.0.0.1:3388, and its
agent as a LaunchAgent at the login window and in each session. Then allow `freerdp-shadow-agent`
(in /Applications/FreeRDP-Shadow.app/Contents/MacOS) in System Settings > Privacy & Security, under
both Screen & System Audio Recording and Accessibility, then restart the agent, as yourself (not sudo):
`launchctl kickstart -k gui/$(id -u)/io.github.congzhangzh.freerdp-shadow.agent`. The grant holds at the login window too.
Logs: /var/log/freerdp-shadow/. Remove it with
`sudo bash /Applications/FreeRDP-Shadow.app/Contents/Resources/uninstall-daemon.sh`
(`--app` removes the
app too, `--logs` its logs).

Without root, for your own session only: the LaunchAgent app.

```sh
cp -R FreeRDP-Shadow.app /Applications/
cp io.github.congzhangzh.freerdp-shadow.plist ~/Library/LaunchAgents/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/io.github.congzhangzh.freerdp-shadow.plist
```

Then allow FreeRDP Shadow in System Settings > Privacy & Security, under both Screen & System
Audio Recording and Accessibility, and restart it:
`launchctl kickstart -k gui/$(id -u)/io.github.congzhangzh.freerdp-shadow`.

Both listen on 3388: install one or the other (`install-daemon.sh` refuses while the app listens;
`launchctl bootout gui/$(id -u)/io.github.congzhangzh.freerdp-shadow` stops it). Both are signed with our Developer ID and notarized by Apple. Updating from an older, unsigned release asks for the two permissions once more, because the server's name changed with the signature: remove the old FreeRDP Shadow entry (the minus button), then allow the new one. Later updates, signed the same way, should keep them.

Already running the LaunchAgent from an older release? It keeps working under its old name. To move it to the new one, stop and remove the old one, then run the `cp` and `bootstrap` lines above: `launchctl bootout gui/$(id -u)/org.freerdp.shadow` and `rm ~/Library/LaunchAgents/org.freerdp.shadow.plist`.

Each archive's `README.txt` has the whole story for its platform: logs, options, removal.

### Connect

All three listen on 127.0.0.1:3388 only. Keep it that way, and reach the server over SSH (see
[Deploying a server](#deploying-a-server-keep-rdp-off-the-internet)):

```sh
ssh -N -L 13388:127.0.0.1:3388 user@host &
sdl-freerdp /v:127.0.0.1:13388 /u:user
```

Or use RDP Kit Client with 127.0.0.1:13388. For FreeRDP Web, a Linux host installed
with `uvx rdp-kit-server install` brings its own web gateway: forward 3390 instead
(`ssh -N -L 13390:127.0.0.1:3390 user@host`, then the gateway 127.0.0.1:13390 in the page). On Windows and macOS start
one on the host (`websockify 127.0.0.1:3390 127.0.0.1:3388`).

**UDP on your own network (Linux host, off by default):** `uvx rdp-kit-server install --bind <address> --enable-udp`
offers it, through the session manager for every user or through your own desktop's server; the rdp-kit-server
README says how. UDP can't cross an SSH tunnel, so it needs a direct path: the same network, or your own mesh.
FreeRDP marks its UDP server experimental (`WITH_RDPEUDP_SERVER`).

`freerdp-shadow-cli /codec-list` shows the encoders the computer has, and
`/codec-first:software` or `/codec-first:hardware:<id>` picks one. The log names the encoder
in use, e.g. `AV1 encoder: Media Foundation 0 NVIDIA AV1 Encoder MFT (hardware, …), libaom as fallback`.

**AV2's picture:** a client gets AV2 only when it asks for AV2 first. The server then encodes it in Q mode at qp 120 (since this release; before: CQ at qp 100, which looked blurry). Each kind of frame gets its own quality: the picture stays sharp at a moderate bit rate, but an area that just changed can look soft for a few seconds, until the next sharper frame. To give every frame the same quality instead (no late sharpening; a cut looks a little softer), put `FREERDP_SHADOW_CODEC=av2:fixed-qp:on` in the server's `~/.config/freerdp/shadow/shadow.conf`, or start it with `/codec:av2:fixed-qp:on`.

**HEVC from the server:** start the server with `/gfx-hevc:i444` (or `i420`). A client that asks for HEVC first then gets it: in RDP Kit Client, set "Graphics codec" to HEVC:i444,AV1 (or HEVC:i420,AV1); in the SDL client, `/gfx:HEVC:i444`. It's 10-bit for clients that can decode it (ours, from this release on) and 8-bit for the others, encoded in software (Kvazaar); on a Mac, 4:2:0 8-bit uses the Mac's own hardware. `FREERDP_SHADOW_CODEC=hevc:bit-depth:8` in the server's `~/.config/freerdp/shadow/shadow.conf` sends 8-bit to everyone.

### What it doesn't do

- **It keeps the screen's own size.** The monitors, their resolution and their scale stay as
  the computer has them, and the client's window shows that screen, scaled if it's smaller.
  A client's `/dynamic-resolution`, `/multimon` layout and HiDPI scale change nothing here.
  This is about someone's own desktop; a headless session from the session manager follows the client (below).
- **One window per monitor only in the SDL client.** Windows shares all its monitors by default (`/monitors:<N>` shares just one; 0 is the primary). A Mac shares one monitor. Linux shares one by default: on X11, `/monitors:all` shares them all, and a GNOME (Mutter) desktop shares one, and a headless GNOME session has one for each client monitor. When the server shares several, the SDL client with `/multimon` shows each in its own window on a client screen (letterboxed if the sizes differ); without `/multimon`, and in FreeRDP Web and RDP Kit Client, they sit side by side in one window.
- **A Mac restarted with FileVault on** shows the disk-unlock screen before macOS starts: no RDP
  server can show it (`sudo fdesetup authrestart` for planned restarts). The LaunchAgent app starts
  only once you've logged in; the daemon shows the login window.

**A session that follows the client:** on Linux with GNOME, the session manager's headless session does. It gets one monitor for each monitor the client sends (up to 16), at the size of the client's window, and follows when you resize it. On GNOME 50 and newer it also takes the client's scale (1.0 on older ones). Unplug or add a monitor while connected and the session follows; windows on a monitor that went away move to the others. The session manager can start KDE Plasma and sway too (see "Choose your desktop"). On Windows, sessions of their own are Windows' own Remote Desktop, on a Pro edition.

**USB on the Linux server (preview, not yet tried on real devices; off by default):** a connected user can lend a USB device to this computer; it then appears here like a plugged-in device. To allow it, run this once as root: it lets the server use the kernel's virtual USB host (vhci-hcd).

```sh
sudo groupadd freerdp-usb
sudo usermod -aG freerdp-usb <the user the server runs as>     # then that user signs in again
echo vhci-hcd | sudo tee /etc/modules-load.d/vhci-hcd.conf     # Ubuntu: sudo apt install linux-modules-extra-$(uname -r)
echo 'ACTION=="add", SUBSYSTEM=="platform", KERNEL=="vhci_hcd.0", RUN+="/bin/sh -c '"'"'chgrp freerdp-usb /sys%p/attach /sys%p/detach && chmod g+w /sys%p/attach /sys%p/detach'"'"'"' | sudo tee /etc/udev/rules.d/70-freerdp-usb-host.rules
sudo udevadm control --reload
sudo modprobe vhci-hcd
sudo udevadm trigger --subsystem-match=platform --sysname-match=vhci_hcd.0 --action=add
```

```
# as the server's user, in ~/.config/freerdp/shadow/shadow.conf
FREERDP_SHADOW_USB=on
FREERDP_SHADOW_USB_ALLOW=0781:5581, 046d:c52b
```

Only the devices listed in `FREERDP_SHADOW_USB_ALLOW` are taken (each `vid:pid`, four hex digits each, separated by commas); there's no "all". A view-only connection gets no USB. Webcams and sound devices don't work this way yet. A variable of the same name in the server's environment wins over the file.

## What it builds

| Artifact | Channel | Runs on |
|---|---|---|
| `sdl-freerdp` (FreeRDP's SDL3 client), with AV1 (dav1d) and Opus, plus [RDP Kit Client](https://github.com/congzhangzh/rdp-kit-client) (`rdp-kit-client`, formerly freerdp-tk) and its Python | preview: our FreeRDP preview, the same as the web client's (see the pins below) | Linux x86_64 / aarch64 with glibc ≥ 2.34 and PulseAudio's `libpulse.so.0`: RHEL/Rocky/Alma 9, Debian 12, Ubuntu 22.04, Fedora 35 and newer |
| `sdl-freerdp.exe`, the same client for Windows, with RDP Kit Client and its Python | preview, the same | Windows 10 and 11, x86_64 and ARM64 |
| `sdl-freerdp`, the same client for macOS, with RDP Kit Client and its Python | preview, the same | macOS 12 and newer, Apple Silicon (arm64); Intel Macs no longer (the last: release 20261122.6) |
| FreeRDP web client (WebAssembly) with the [freerdp-web](https://github.com/congzhangzh/freerdp-web) page | preview: FreeRDP master + open pull requests (see the pins below) | a current browser (tested: Chrome); served from GitHub Pages |
| FreeRDP's shadow server (`freerdp-shadow-cli`), with `freerdp-shadow-service` on Windows, the session manager or a systemd user unit on Linux, a LaunchDaemon with its agent, or a LaunchAgent app, on macOS: AV1 (GPU or libaom), AV2, H.264 on Windows and macOS, and on Linux from a graphics card with VA-API, sound | preview, the same FreeRDP | Windows 10 and 11 x86_64 and ARM64; Linux x86_64 / aarch64 with glibc ≥ 2.34 (GNOME, or any X11 desktop); macOS on Apple Silicon |
| xrdp + xorgxrdp native packages (.deb / .rpm) | stable | x86_64 and ARM64: Debian testing, 13, 12; Ubuntu 26.10, 26.04, 24.04; Fedora 45, 44, 43 |

### What does not run, and why

Each limit below is a library or a feature that a platform lacks, not a
choice; "tested" means CI runs it there, anything else is what the builds
are made for.

| Where | Not supported | Why |
|---|---|---|
| Linux, older releases | RHEL/CentOS 8, Debian 11, Ubuntu 20.04 and older | Their glibc is older than 2.34. The client is built on AlmaLinux 9 against glibc 2.34's symbols (so it runs on everything newer), and an older loader refuses it: `version GLIBC_2.34 not found`. |
| Linux, musl | Alpine and other musl-based distributions | No glibc at all; the client is a glibc program. |
| Linux, minimal systems | a server or container image without sound libraries | The client links PulseAudio's `libpulse.so.0` (PipeWire provides it too): install `libpulse0` / `pulseaudio-libs`. Every desktop has it. |
| Linux, no display | RDP Kit Client's window | Tk draws through X11 (on a Wayland desktop through XWayland), so it needs a desktop session. The client itself still runs from a terminal with `/v:`. |
| Linux on Arch, ARM64 | not tested | Arch publishes x86_64 images only, so the smoke test runs Arch on x86_64 alone. |
| Windows 7, 8, 8.1; 32-bit x86 | not supported; not built | The client uses the Universal C Runtime that is part of Windows 10 and later (llvm-mingw's UCRT target), and the bundled CPython 3.13 is built for Windows 10 and later. 32-bit Windows is not built. |
| macOS, double-clicking `rdp-kit-client.command` (or `freerdp-tk.command`) from a browser download | refused: "no usable signature" | A script can't carry a signature inside a .tar.xz, so Gatekeeper won't open it by a double-click. Double-click `RDP Kit Client.app` instead, or run the script from Terminal. Everything else in the macOS archives is signed with our Developer ID and notarized by Apple. |
| macOS 11 and older | not supported | The client is built for macOS 12 (`MACOSX_DEPLOYMENT_TARGET`), the oldest release with security updates until 2024 that every Apple Silicon Mac and Intel Macs from 2015 run. |
| xrdp packages | RHEL/Alma/Rocky, openSUSE; releases older than those listed | Not built (the kit's lists, `distros.list` and `deps/`, cover Debian, Ubuntu and Fedora); EPEL has an xrdp for RHEL's family. xorgxrdp is an Xorg driver that must match its Xorg server exactly, so each release gets its own build. |
| xrdp packages | Debian 12 | Not built since the kit builds one xrdp, ours: its GNOME backend uses Mutter's remote desktop API of GNOME 46 and newer, and Debian 12 has GNOME 43. |
| xrdp: KDE | Debian 13, Ubuntu 26.04 and 24.04 (no KDE session) | The KWin backend needs KWin's output device registry (plasma-wayland-protocols 1.21 and newer); Debian 13 has 1.17, Ubuntu 26.04 1.20, Ubuntu 24.04 1.10. They are marked `no-kde`. |
| xrdp: sway | Debian 13, Ubuntu 24.04 (no sway session) | Sway sessions need sway 1.11 (wlroots 0.19) for the `ext-image-copy-capture` protocols; Debian 13 has sway 1.10, Ubuntu 24.04 sway 1.9. They are marked `no-sway`. |
| xrdp: AV1 | a release without libaom 3.0 | It is built without AV1 (`no-av1`); clients get H.264. |
| Web client | browsers other than Chrome: partly | What each browser lacks and what that turns off (video codecs, the passkey vault, the clipboard): [freerdp-web's docs/browsers.md](https://github.com/congzhangzh/freerdp-web/blob/main/docs/browsers.md). |

Every source is pinned in [`sources.lock`](sources.lock) with its SHA-256
and is built from source. FreeRDP's hash is the one upstream publishes with
its release.
`./check-upstream.sh` lists the sources upstream has released newer
versions of (a daily job opens an issue for each). How a change becomes a
release, and what each release guarantees: [`docs/RELEASE.md`](docs/RELEASE.md).
What changed in the kit, and why: [`CHANGELOG.md`](CHANGELOG.md).

### The pins at a glance

What each product is built from and how it is tested, and, for every pin
that is not a plain upstream release, what our change fixes, how that was
tested, and the pull requests and issues that carry it upstream (their
state: `./check-upstream.sh`). Generated from [`sources.lock`](sources.lock) and
[`pins.notes`](pins.notes) by `build/pins-table.sh --readme README.md`; the
same tables are in the notes of every release.

<!-- pins: generated by build/pins-table.sh from sources.lock and pins.notes -->
| Product | Built from (`sources.lock`) | Tested by |
|---|---|---|
| Linux client `sdl-freerdp` + `rdp-kit-client` | freerdp 20270101.4, sdl3 3.4.22, sdl3_ttf 3.2.2, freetype 2.15.0, openssl 3.5.10, ngtcp2 1.26.0, opus 1.6.1, dav1d 1.6.0, avm 20261217.1, zlib 1.4, jansson 2.15.1, libusb 1.0.30, libfuse 3.18.3, ffmpeg 8.1.3, nv-codec-headers 12.1.14.1, rdp_kit_client 20270101.3, python_linux_x86_64 3.13.17+20261021, python_linux_aarch64 3.13.17+20261021 | `build/check-portable.sh` (only glibc ≥ 2.34, libgcc_s and libpulse from the host), `test/smoke.sh` (starts and finds its libraries on Alma 9, Rocky 10, Debian 12/13, Ubuntu 22.04/24.04, Fedora 43, Tumbleweed, Arch; there the bundled Python loads Tk and rdp-kit-client), `test/hevc-session.sh` (HEVC 4:2:0 from a CI-only sender with a GPL FFmpeg that never ships, decoded by the static LGPL libavcodec in software; a client given no codec negotiates as before, H.264 only when asked for); `test/linux-camera/` (kit.yml's linux-camera): Linux client: camera tested on CI against FreeRDP's own camera receiver; with Windows' Remote Desktop not yet tried; USB devices (preview, not yet tried on real devices): RDP Kit Client's list or `/usb:id`, README |
| Windows client `sdl-freerdp.exe` + `rdp-kit-client` | freerdp 20270101.4, sdl3 3.4.22, sdl3_ttf 3.2.2, freetype 2.15.0, openssl 3.5.10, ngtcp2 1.26.0, opus 1.6.1, dav1d 1.6.0, avm 20261217.1, zlib 1.4, jansson 2.15.1, ffmpeg 8.1.3, libusb 1.0.30, llvm_mingw 20261020, rdp_kit_client 20270101.3, python_windows_x86_64 3.13.17+20261021, python_windows_aarch64 3.13.17+20261021 | `build/check-windows.sh` (needs only Windows' own DLLs), `test/windows-hevc/windows-hevc.ps1` (HEVC 4:2:0 and 4:4:4 decoded on Windows Server 2025 and Windows 11 on ARM by a separate test exe built in the shipped client's own build tree, with the same static libraries and toolchain flags (the zip has no DLLs): Windows: H.265 tested on CI through Media Foundation on Windows 11 on ARM (its image has Microsoft's HEVC decoder; Windows doesn't report whether it ran in hardware) and through FFmpeg on Windows Server 2025, which has no HEVC decoder. Where Media Foundation can't decode a stream (no decoder, or 4:4:4), FFmpeg takes over; a planted mfplat.dll beside the test exe is ignored); Camera, Windows client: tested on CI against Windows 11's own Remote Desktop (an app in the session read the redirected camera); Windows Server's Remote Desktop did not redirect the camera on our CI machines; USB devices (preview, not yet tried on real devices): urbdrc with a static libusb, a device bound to WinUSB (Zadig, README); TLS: OpenSSL, static, in the Windows client and host since 2026-12-01 (LibreSSL before), for RDP's UDP, which FreeRDP builds with OpenSSL only (client: /multitransport:udp when asked; host: offered only with /multitransport), the zips grew by 0.4-0.9 MB (client) and 2.2-3.1 MB (host, Kvazaar included) against kit 20261201.2 (try round 46598699379); TLS 1.3 to Windows' own Remote Desktop checked |
| macOS client `sdl-freerdp` + `rdp-kit-client` | freerdp 20270101.4, sdl3 3.4.22, sdl3_ttf 3.2.2, freetype 2.15.0, openssl 3.5.10, ngtcp2 1.26.0, opus 1.6.1, dav1d 1.6.0, avm 20261217.1, zlib 1.4, jansson 2.15.1, ffmpeg 8.1.3, libusb 1.0.30, rdp_kit_client 20270101.3, python_macos_arm64 3.13.17+20261021 | `build/check-macos.sh` (only macOS's own libraries and frameworks, minimum macOS 12.0, an ad-hoc signature before mac-sign signs it with our Developer ID and Apple notarizes it); the bundled Python loads Tk and rdp-kit-client; arm64 on macos-15 (Intel Macs no longer, since 2026-11-23); macOS client: camera built and checked on CI (app bundle, permission text), not yet tried with a real camera; USB devices (preview, not yet tried; a USB stick needs `sudo`) |
| Windows host `freerdp-shadow-service` + `freerdp-shadow-cli` | freerdp_host 20270101.4, openssl 3.5.10, ngtcp2 1.26.0, opus 1.6.1, dav1d 1.6.0, aom 3.15.3, avm 20261217.1, kvazaar master-9657b0ba4, zlib 1.4, jansson 2.15.1, llvm_mingw 20261020 | `build/check-windows.sh`, then `test/windows-host.ps1` for x86_64 and ARM64, each natively on its own runner (Windows Server 2025, Windows 11 on ARM): the service runs the server as SYSTEM on the console session, Windows-account logins, AV1, Ctrl+Alt+Del and the lock screen followed, a Unix socket; and the web client logs in through websockify; `test/windows-host-camera/windows-host-camera.ps1` (windows-host.yml's camera job) on Windows Server 2025, Windows 11 on ARM and Windows Server 2022: the virtual camera "FreeRDP Camera" registered by the SYSTEM service, read by an app through Frame Server, on demand with the kit's Windows client as its camera; on Server 2022 (build 20348) the server's exact line and no camera |
| Web client + freerdp-web page | freerdp 20270101.4, sdl3_wasm 3.4.22+timer, sdl3_ttf 3.2.2, freetype 2.15.0, openssl 3.5.10, opus 1.6.1, dav1d 1.6.0, avm 20261217.1, zlib 1.4, jansson 2.15.1, freerdp_web 20270101.4 | `test/wasm-session.sh`: a browser logs in to xrdp through SSH + websockify, the page served without COOP/COEP headers (as GitHub Pages) |
| xrdp packages (.deb, .rpm) | xrdp 20261110.1, librfxcodec 0badc06, libpainter 379b8fb, xorgxrdp 20261018.1, x264 b35605a, opus 1.6.1, pipewire_xrdp 0.2, mutter 51.0-1.fc45 | `check-deps.sh`, then `test/xrdp-session.sh`: install in a fresh container of each release, log in over RDP: an Xorg session (xorgxrdp) with an xterm, then a Wayland one (sway, unless the release is marked no-sway) captured at the client's size; the login screen lists GNOME, and KDE unless no-kde; the default is GNOME on Fedora (Wayland first), Xorg elsewhere |
| macOS host `FreeRDP-Shadow.app` | freerdp_mac_host 20270101.4, openssl 3.5.10, ngtcp2 1.26.0, opus 1.6.1, dav1d 1.6.0, aom 3.15.3, avm 20261217.1, kvazaar master-9657b0ba4, zlib 1.4, jansson 2.15.1 | `.github/workflows/kit.yml` builds and packages it on Apple Silicon (arm64; Intel no longer, since 2026-11-23); the capture is tested by hand on a Mac (CI cannot grant Screen Recording); the camera extension built and unit-tested (ctest), not shipped yet |
| Linux host `freerdp-shadow-cli` (GNOME, KDE Plasma, sway and X11) | freerdp_linux_host 20270101.4, openssl 3.5.10, ngtcp2 1.26.0, opus 1.6.1, dav1d 1.6.0, aom 3.15.3, avm 20261217.1, kvazaar master-9657b0ba4, libei 1.6.0, libpng 1.6.59, zlib 1.4, jansson 2.15.1, libfuse 3.18.3, plasma-wayland-protocols 1.23.0, wayland-protocols 1.45 | `build/check-portable.sh` (glibc ≥ 2.34, and from the host only PAM, libsystemd, PipeWire, libwayland-client, libxkbcommon and the X11 libraries), then `test/linux-host.sh` on x86_64 and aarch64, each natively on its own runner (the release waits for it): GNOME Shell 50 headless with the server as the package's systemd user unit (Mutter by default, `/subsystem` lists it first, AV1 and AV2 frames, idle CPU with a client under 20 %, keys through libei, the session's sound in Opus, also when it plays before the first client, the clipboard channel open, the owner's login only, the sharing stopped in GNOME ends it with 0, its lines in the unit's journal through WinPR's journald appender; the session manager as a root system unit on 127.0.0.1:3388: the owner handed to their GNOME's shadow server, logged in, AV1 frames, the clipboard channel open, a wrong password ending the client, an update reaching the next connection, a user with no GNOME session refused, then given a headless GNOME once in the group freerdp-headless, with its sound, its settings daemons, GNOME Software out of its autostart and gnome-software.service masked, following the client's window size), and Xfce on Xvfb with `/subsystem:x11` (AV1 frames, the owner's login only); `test/kwin-host.sh` on demand (kwin-host.yml; KDE Plasma on Arch with KWin 6.8, the server built in its image from the FreeRDP commit: KWin's output at the client's size, input through fake_input, AV1 frames, an output per monitor, the clipboard both ways with files from the client and Klipper's history, the sound, the shared drives; the session manager starting a headless Plasma for a user whose ~/.config/freerdp/sesman/desktop says plasma); `test/sway-host.sh` on demand (sway-host.yml; sway 1.12 on Arch, headless: the wlroots subsystem's picture, keys, the probe past KWin, the client's size, two screens, the client's keymap, the clipboard both ways with files, sound through FreeRDP speaker, drives; the session manager starting a headless sway for a user whose file says sway); `test/linux-camera/` (kit.yml's linux-camera, linux-camera-dkms; x86_64): the virtual camera on the runner's v4l2loopback 0.15 (no module: its exact line; the README's modprobe line; on demand; MJPG; H.264 from a CI-only client; a client camera named "FreeRDP Camera" refused) and on Ubuntu 24.04's own v4l2loopback-dkms 0.12.7 (the fallback: on while connected); USB from the client (preview, off by default: README) |
| Linux host, "-gpl" build (`freerdp-host-<version>-linux-<arch>-gpl.tar.xz`, x86_64): the Linux host with x265 (GPL-2.0-or-later) as its HEVC encoder, distributed under the GPL with its source (`gpl-source-*` assets, `docs/GPL-SOURCES.md`) | freerdp_linux_host 20270101.4, openssl 3.5.10, ngtcp2 1.26.0, opus 1.6.1, dav1d 1.6.0, aom 3.15.3, avm 20261217.1, kvazaar master-9657b0ba4, x265 4.2, libei 1.6.0, libpng 1.6.59, zlib 1.4, jansson 2.15.1, libfuse 3.18.3, plasma-wayland-protocols 1.23.0, wayland-protocols 1.45 | the Linux host's build checks, then `build/check-no-ffmpeg.sh`: its x265 allowed only with LICENSE.x265 and the four source assets, and the same archive under the default name failing (the check sees x265); x265's encoding of the four HEVC modes in `hevc-h2a-tests` (its x265 entry) |

Pins that are not a plain upstream release:

| Source | Pin | Base | What it changes or fixes | How the change is tested | Upstream |
|---|---|---|---|---|---|
| `freerdp` | 20270101.4 [`06c296f4d`](https://github.com/congzhangzh/FreeRDP/commit/06c296f4d677cf4d47a0a1d5047e45c2d0491332) | FreeRDP 3.34.0 @ f79a19def003495423a7b2e6a59a2252b2e37795 (2026-11-30) +992 | our release-20270101.4 (release-20270101.3 + 7: a web gateway for a browser behind SSH, and the session hub itself on Windows and the Mac; 20270101.3 = release-20270101.2 + 11: Windows and Mac computers behind the session hub, openSUSE, and small repairs; 20270101.2 = release-20270101.1 + 0: the same FreeRDP; the app package, a manual, the systems table, all unit tests at GitHub; 20270101.1 = release-20261231.4 + 7: the session hub from a Mac and Windows, and with several users QUIC from the first connection after a logout; 20261231.4 = release-20261231.3 + 11: your computers in the browser through your own hub, and HEVC stays sharp on a fast line; 20261231.3 = release-20261231.2 + 0: the same FreeRDP; the downloaded app can keep a codec chosen in a session; 20261231.2 = release-20261231.1 + 8: the codec, colour and depth can be changed in a running session; 20261231.1 = release-20261230.3 + 0: the same FreeRDP; the web page has a new look; 20261230.3 = release-20261230.2 + 2: a logout of Soul ends the session; the app's one big screen stays one; 20261230.2 = release-20261230.1 + 0: the same FreeRDP; app and server package: an update's signature is checked on the computer itself; 20261230.1 = release-20261229.4 + 5: Linux app: the list of USB devices no longer opens them; Windows: a network adapter in use is never offered and a disk is written out first, the USB switch itself stays off there; 20261229.4 = release-20261229.3 + 16: web page and Windows app: sound, microphone and cameras are switched during a session; Linux app: USB devices too; a server never shares another desktop's screen; 20261229.3 = release-20261229.2 + 1: hub: two computers talk straight to each other; Linux app: sound, microphone and cameras are switched during a session; Windows and Mac servers: QUIC, browsers connect directly; a camera named by the user that is not there is said again; 20261229.2 = release-20261229.1 + 16: hub: two computers talk straight to each other; Linux app: sound, microphone and cameras are switched during a session; Windows and Mac servers: QUIC, browsers connect directly; 20261229.1 = release-20261228.2 + 4: Linux server: a desktop nobody uses gives its picture's memory back, off by default; iPhone: the desktop floats over the other app and its sound goes on; 20261228.2 = release-20261228.1 + 2: Linux server: Soul and sway start beside the desktop you already have; each desktop has a shadow server of its own, named after it; 20261228.1 = release-20261227.2 + 1: Linux server: the session manager can start Soul, a small desktop, for a user who chooses it; 20261227.2 = release-20261227.1 + 15: Linux server with QUIC: a QUIC connection starts the desktop after a restart or a logout, after a good login only; the app says what to do when a new computer does not answer over QUIC only; 20261227.1 = release-20261226.5 + 15: a session hub of your own, a preview for Linux: reach a computer by an ID or a name; Linux server without QUIC and UDP: the desktop comes about 3 seconds sooner; the app's certificate question names the server; 20261226.5 = release-20261226.4 + 2: Linux server: GNOME that the session manager starts without a graphics card draws in one thread, against one cause of a crash; a key no longer types on and on while the line hangs, over TCP too; 20261226.4 = release-20261226.3 + 2: Linux server: a key no longer types on by itself while the line hangs, over QUIC; 20261226.3 = release-20261226.2 + 7: GNOME: no crash when the desktop hangs up while a key goes up, and the clients hear how the session ended; Linux app: back about a second after a change of the network; 20261226.2 = release-20261226.1 + 7: a login right after a logout waits for the old desktop's end; the pointer beside the black bars stays at the picture's edge; 20261226.1 = release-20261225.8 + 6: a client counts the logins a server closes right after they succeed, and stops after 1 at a first connection, 3 for a lost session; 20261225.8 = release-20261225.7 + 2: over QUIC the server waits until the client has read why the session ended; a client reads a reason that has already arrived before it takes the line for lost; 20261225.7 = release-20261225.6 + 26: the Linux app says when the connection is lost and comes back by itself; it asks about a certificate in a window of its own; 20261225.6 = release-20261225.5 + 4: after a logout from GNOME or KDE Plasma the server tells the app so, and the Linux app stays closed; 20261225.5 = release-20261225.4 + 3: GNOME keeps the mouse pointer after a reconnect, the Linux app says when it could not show its certificate question, a browser tab keeps its title while the screen is measured; 20261225.4 = release-20261225.3 + 5: the app keeps the window that says why a connection ended, a stop ends the wait for a silent QUIC server at once, a declined certificate is not asked about again; 20261225.3 = release-20261225.2 + 5: the session manager says within seconds that a server failed to start, the certificate and its key are made and used only as a pair, a covered window on X11 is drawn again; 20261225.2 = release-20261225.1 + 1: the round button builds for Windows too: two names that Windows reserves; 20261225.1 = release-20261224.5 + 16: Linux app: a round button with a panel in place of the bar at the top, the whole picture after leaving full screen, sound in time after a pause; KDE Plasma: input through libei, the screens wake at a login, clicks right after a scale change; 20261224.5 = release-20261224.3 + 12: KDE Plasma unlocks with the RDP login; a locked desktop stays locked when the app reconnects by itself; GNOME comes back at once after a lock; seven safety repairs from the FreeRDP project for the app; 20261224.3 = release-20261224.2 + 3: a repair for QUIC on the Linux server; on GNOME no more magenta block, and the mouse pointer stays where it is when somebody connects; 20261224.2 = release-20261224.1 + 6: a key or mouse button no longer stays pressed on GNOME, and repairs for shared folders; 20261224.1 = release-20261223.2 + 43: repairs for the apps and the three servers, named in the notes once it is out; 20261223.2 = integration-all-next162 = release-20261223.1 + 6: the KWin server sends the first picture of a desktop on which nothing moves, the app's window keeps the size the user gives it, and the Linux app's sound on PulseAudio's interface catches up after the network stood still; 20261223.1 = integration-all-next161 = release-20261222.1 + 25: in the Linux app typing no longer waits for a large picture and a picture crosses the link once, a shared USB device belongs to one session at a time, QUIC goes on when a router gives it another port and comes back at once after a sleep and sooner after a server that ended, and the app ends when a USB device leaves while it closes; 20261222.1 = integration-all-next157 = release-20261218.4 + 3: QUIC comes back after the session manager restarts, web clients hear of it only while it is served; 20261218.4 = integration-all-next156 = release-20261218.1 + 9: a large clipboard picture no longer crawls beside moving pictures, a newer copy ends a large clipboard answer on its way, the Windows client drops sound that piles up after a stall, the iPhone client's copied text; 20261218.1 = integration-all-next154 = release-20261217.1 + 12: a clipboard picture no longer stops a session (large channel writes in pieces), the client never ends over the clipboard, the Windows client fetches a picture at the paste; 20261217.1 = integration-all-next153: Screens on the server (/screens-on-server), screens belong to the device that made them, no idle H.264 decoders, no wait for the decoder check, macOS file copies in pieces, the iPhone client's sources; 20261216.1 = release-20261213.3 + 46: the Screens menu, HEVC encoder ends with its session, clean server stop, reconnect after 1 s, a silent QUIC host waited for once, Mutter input comes back; 20261213.3 = no-Azure build, LAN floor, key on refresh, QUIC close on session end; .2 = quality follows a slow link, X11 horizontal wheel, a pin beats the store) |  | — |
| `freerdp_host` | 20270101.4 [`06c296f4d`](https://github.com/congzhangzh/FreeRDP/commit/06c296f4d677cf4d47a0a1d5047e45c2d0491332) | FreeRDP 3.34.0 @ f79a19def003495423a7b2e6a59a2252b2e37795 (2026-11-30) +992 | our release-20270101.4 (release-20270101.3 + 7: a web gateway for a browser behind SSH, and the session hub itself on Windows and the Mac; 20270101.3 = release-20270101.2 + 11: Windows and Mac computers behind the session hub, openSUSE, and small repairs; 20270101.2 = release-20270101.1 + 0: the same FreeRDP; the app package, a manual, the systems table, all unit tests at GitHub; 20270101.1 = release-20261231.4 + 7: the session hub from a Mac and Windows, and with several users QUIC from the first connection after a logout; 20261231.4 = release-20261231.3 + 11: your computers in the browser through your own hub, and HEVC stays sharp on a fast line; 20261231.3 = release-20261231.2 + 0: the same FreeRDP; the downloaded app can keep a codec chosen in a session; 20261231.2 = release-20261231.1 + 8: the codec, colour and depth can be changed in a running session; 20261231.1 = release-20261230.3 + 0: the same FreeRDP; the web page has a new look; 20261230.3 = release-20261230.2 + 2: a logout of Soul ends the session; the app's one big screen stays one; 20261230.2 = release-20261230.1 + 0: the same FreeRDP; app and server package: an update's signature is checked on the computer itself; 20261230.1 = release-20261229.4 + 5: Linux app: the list of USB devices no longer opens them; Windows: a network adapter in use is never offered and a disk is written out first, the USB switch itself stays off there; 20261229.4 = release-20261229.3 + 16: web page and Windows app: sound, microphone and cameras are switched during a session; Linux app: USB devices too; a server never shares another desktop's screen; 20261229.3 = release-20261229.2 + 1: hub: two computers talk straight to each other; Linux app: sound, microphone and cameras are switched during a session; Windows and Mac servers: QUIC, browsers connect directly; a camera named by the user that is not there is said again; 20261229.2 = release-20261229.1 + 16: hub: two computers talk straight to each other; Linux app: sound, microphone and cameras are switched during a session; Windows and Mac servers: QUIC, browsers connect directly; 20261229.1 = release-20261228.2 + 4: Linux server: a desktop nobody uses gives its picture's memory back, off by default; iPhone: the desktop floats over the other app and its sound goes on; 20261228.2 = release-20261228.1 + 2: Linux server: Soul and sway start beside the desktop you already have; each desktop has a shadow server of its own, named after it; 20261228.1 = release-20261227.2 + 1: Linux server: the session manager can start Soul, a small desktop, for a user who chooses it; 20261227.2 = release-20261227.1 + 15: Linux server with QUIC: a QUIC connection starts the desktop after a restart or a logout, after a good login only; the app says what to do when a new computer does not answer over QUIC only; 20261227.1 = release-20261226.5 + 15: a session hub of your own, a preview for Linux: reach a computer by an ID or a name; Linux server without QUIC and UDP: the desktop comes about 3 seconds sooner; the app's certificate question names the server; 20261226.5 = release-20261226.4 + 2: Linux server: GNOME that the session manager starts without a graphics card draws in one thread, against one cause of a crash; a key no longer types on and on while the line hangs, over TCP too; 20261226.4 = release-20261226.3 + 2: Linux server: a key no longer types on by itself while the line hangs, over QUIC; 20261226.3 = release-20261226.2 + 7: GNOME: no crash when the desktop hangs up while a key goes up, and the clients hear how the session ended; Linux app: back about a second after a change of the network; 20261226.2 = release-20261226.1 + 7: a login right after a logout waits for the old desktop's end; the pointer beside the black bars stays at the picture's edge; 20261226.1 = release-20261225.8 + 6: a client counts the logins a server closes right after they succeed, and stops after 1 at a first connection, 3 for a lost session; 20261225.8 = release-20261225.7 + 2: over QUIC the server waits until the client has read why the session ended; a client reads a reason that has already arrived before it takes the line for lost; 20261225.7 = release-20261225.6 + 26: the Linux app says when the connection is lost and comes back by itself; it asks about a certificate in a window of its own; 20261225.6 = release-20261225.5 + 4: after a logout from GNOME or KDE Plasma the server tells the app so, and the Linux app stays closed; 20261225.5 = release-20261225.4 + 3: GNOME keeps the mouse pointer after a reconnect, the Linux app says when it could not show its certificate question, a browser tab keeps its title while the screen is measured; 20261225.4 = release-20261225.3 + 5: the app keeps the window that says why a connection ended, a stop ends the wait for a silent QUIC server at once, a declined certificate is not asked about again; 20261225.3 = release-20261225.2 + 5: the session manager says within seconds that a server failed to start, the certificate and its key are made and used only as a pair, a covered window on X11 is drawn again; 20261225.2 = release-20261225.1 + 1: the round button builds for Windows too: two names that Windows reserves; 20261225.1 = release-20261224.5 + 16: Linux app: a round button with a panel in place of the bar at the top, the whole picture after leaving full screen, sound in time after a pause; KDE Plasma: input through libei, the screens wake at a login, clicks right after a scale change; 20261224.5 = release-20261224.3 + 12: KDE Plasma unlocks with the RDP login; a locked desktop stays locked when the app reconnects by itself; GNOME comes back at once after a lock; seven safety repairs from the FreeRDP project for the app; 20261224.3 = release-20261224.2 + 3: a repair for QUIC on the Linux server; on GNOME no more magenta block, and the mouse pointer stays where it is when somebody connects; 20261224.2 = release-20261224.1 + 6: a key or mouse button no longer stays pressed on GNOME, and repairs for shared folders; 20261224.1 = release-20261223.2 + 43: repairs for the apps and the three servers, named in the notes once it is out; 20261223.2 = integration-all-next162 = release-20261223.1 + 6: the KWin server sends the first picture of a desktop on which nothing moves, the app's window keeps the size the user gives it, and the Linux app's sound on PulseAudio's interface catches up after the network stood still; 20261223.1 = integration-all-next161 = release-20261222.1 + 25: in the Linux app typing no longer waits for a large picture and a picture crosses the link once, a shared USB device belongs to one session at a time, QUIC goes on when a router gives it another port and comes back at once after a sleep and sooner after a server that ended, and the app ends when a USB device leaves while it closes; 20261222.1 = integration-all-next157 = release-20261218.4 + 3: QUIC comes back after the session manager restarts, web clients hear of it only while it is served; 20261218.4 = integration-all-next156 = release-20261218.1 + 9: a large clipboard picture no longer crawls beside moving pictures, a newer copy ends a large clipboard answer on its way, the Windows client drops sound that piles up after a stall, the iPhone client's copied text; 20261218.1 = integration-all-next154 = release-20261217.1 + 12: a clipboard picture no longer stops a session (large channel writes in pieces), the client never ends over the clipboard, the Windows client fetches a picture at the paste; 20261217.1 = integration-all-next153: Screens on the server (/screens-on-server), screens belong to the device that made them, no idle H.264 decoders, no wait for the decoder check, macOS file copies in pieces, the iPhone client's sources; 20261216.1 = release-20261213.3 + 46: the Screens menu, HEVC encoder ends with its session, clean server stop, reconnect after 1 s, a silent QUIC host waited for once, Mutter input comes back; 20261213.3 = no-Azure build, LAN floor, key on refresh, QUIC close on session end; .2 = quality follows a slow link, X11 horizontal wheel, a pin beats the store) |  | — |
| `freerdp_mac_host` | 20270101.4 [`06c296f4d`](https://github.com/congzhangzh/FreeRDP/commit/06c296f4d677cf4d47a0a1d5047e45c2d0491332) | FreeRDP 3.34.0 @ f79a19def003495423a7b2e6a59a2252b2e37795 (2026-11-30) +992 | our release-20270101.4 (release-20270101.3 + 7: a web gateway for a browser behind SSH, and the session hub itself on Windows and the Mac; 20270101.3 = release-20270101.2 + 11: Windows and Mac computers behind the session hub, openSUSE, and small repairs; 20270101.2 = release-20270101.1 + 0: the same FreeRDP; the app package, a manual, the systems table, all unit tests at GitHub; 20270101.1 = release-20261231.4 + 7: the session hub from a Mac and Windows, and with several users QUIC from the first connection after a logout; 20261231.4 = release-20261231.3 + 11: your computers in the browser through your own hub, and HEVC stays sharp on a fast line; 20261231.3 = release-20261231.2 + 0: the same FreeRDP; the downloaded app can keep a codec chosen in a session; 20261231.2 = release-20261231.1 + 8: the codec, colour and depth can be changed in a running session; 20261231.1 = release-20261230.3 + 0: the same FreeRDP; the web page has a new look; 20261230.3 = release-20261230.2 + 2: a logout of Soul ends the session; the app's one big screen stays one; 20261230.2 = release-20261230.1 + 0: the same FreeRDP; app and server package: an update's signature is checked on the computer itself; 20261230.1 = release-20261229.4 + 5: Linux app: the list of USB devices no longer opens them; Windows: a network adapter in use is never offered and a disk is written out first, the USB switch itself stays off there; 20261229.4 = release-20261229.3 + 16: web page and Windows app: sound, microphone and cameras are switched during a session; Linux app: USB devices too; a server never shares another desktop's screen; 20261229.3 = release-20261229.2 + 1: hub: two computers talk straight to each other; Linux app: sound, microphone and cameras are switched during a session; Windows and Mac servers: QUIC, browsers connect directly; a camera named by the user that is not there is said again; 20261229.2 = release-20261229.1 + 16: hub: two computers talk straight to each other; Linux app: sound, microphone and cameras are switched during a session; Windows and Mac servers: QUIC, browsers connect directly; 20261229.1 = release-20261228.2 + 4: Linux server: a desktop nobody uses gives its picture's memory back, off by default; iPhone: the desktop floats over the other app and its sound goes on; 20261228.2 = release-20261228.1 + 2: Linux server: Soul and sway start beside the desktop you already have; each desktop has a shadow server of its own, named after it; 20261228.1 = release-20261227.2 + 1: Linux server: the session manager can start Soul, a small desktop, for a user who chooses it; 20261227.2 = release-20261227.1 + 15: Linux server with QUIC: a QUIC connection starts the desktop after a restart or a logout, after a good login only; the app says what to do when a new computer does not answer over QUIC only; 20261227.1 = release-20261226.5 + 15: a session hub of your own, a preview for Linux: reach a computer by an ID or a name; Linux server without QUIC and UDP: the desktop comes about 3 seconds sooner; the app's certificate question names the server; 20261226.5 = release-20261226.4 + 2: Linux server: GNOME that the session manager starts without a graphics card draws in one thread, against one cause of a crash; a key no longer types on and on while the line hangs, over TCP too; 20261226.4 = release-20261226.3 + 2: Linux server: a key no longer types on by itself while the line hangs, over QUIC; 20261226.3 = release-20261226.2 + 7: GNOME: no crash when the desktop hangs up while a key goes up, and the clients hear how the session ended; Linux app: back about a second after a change of the network; 20261226.2 = release-20261226.1 + 7: a login right after a logout waits for the old desktop's end; the pointer beside the black bars stays at the picture's edge; 20261226.1 = release-20261225.8 + 6: a client counts the logins a server closes right after they succeed, and stops after 1 at a first connection, 3 for a lost session; 20261225.8 = release-20261225.7 + 2: over QUIC the server waits until the client has read why the session ended; a client reads a reason that has already arrived before it takes the line for lost; 20261225.7 = release-20261225.6 + 26: the Linux app says when the connection is lost and comes back by itself; it asks about a certificate in a window of its own; 20261225.6 = release-20261225.5 + 4: after a logout from GNOME or KDE Plasma the server tells the app so, and the Linux app stays closed; 20261225.5 = release-20261225.4 + 3: GNOME keeps the mouse pointer after a reconnect, the Linux app says when it could not show its certificate question, a browser tab keeps its title while the screen is measured; 20261225.4 = release-20261225.3 + 5: the app keeps the window that says why a connection ended, a stop ends the wait for a silent QUIC server at once, a declined certificate is not asked about again; 20261225.3 = release-20261225.2 + 5: the session manager says within seconds that a server failed to start, the certificate and its key are made and used only as a pair, a covered window on X11 is drawn again; 20261225.2 = release-20261225.1 + 1: the round button builds for Windows too: two names that Windows reserves; 20261225.1 = release-20261224.5 + 16: Linux app: a round button with a panel in place of the bar at the top, the whole picture after leaving full screen, sound in time after a pause; KDE Plasma: input through libei, the screens wake at a login, clicks right after a scale change; 20261224.5 = release-20261224.3 + 12: KDE Plasma unlocks with the RDP login; a locked desktop stays locked when the app reconnects by itself; GNOME comes back at once after a lock; seven safety repairs from the FreeRDP project for the app; 20261224.3 = release-20261224.2 + 3: a repair for QUIC on the Linux server; on GNOME no more magenta block, and the mouse pointer stays where it is when somebody connects; 20261224.2 = release-20261224.1 + 6: a key or mouse button no longer stays pressed on GNOME, and repairs for shared folders; 20261224.1 = release-20261223.2 + 43: repairs for the apps and the three servers, named in the notes once it is out; 20261223.2 = integration-all-next162 = release-20261223.1 + 6: the KWin server sends the first picture of a desktop on which nothing moves, the app's window keeps the size the user gives it, and the Linux app's sound on PulseAudio's interface catches up after the network stood still; 20261223.1 = integration-all-next161 = release-20261222.1 + 25: in the Linux app typing no longer waits for a large picture and a picture crosses the link once, a shared USB device belongs to one session at a time, QUIC goes on when a router gives it another port and comes back at once after a sleep and sooner after a server that ended, and the app ends when a USB device leaves while it closes; 20261222.1 = integration-all-next157 = release-20261218.4 + 3: QUIC comes back after the session manager restarts, web clients hear of it only while it is served; 20261218.4 = integration-all-next156 = release-20261218.1 + 9: a large clipboard picture no longer crawls beside moving pictures, a newer copy ends a large clipboard answer on its way, the Windows client drops sound that piles up after a stall, the iPhone client's copied text; 20261218.1 = integration-all-next154 = release-20261217.1 + 12: a clipboard picture no longer stops a session (large channel writes in pieces), the client never ends over the clipboard, the Windows client fetches a picture at the paste; 20261217.1 = integration-all-next153: Screens on the server (/screens-on-server), screens belong to the device that made them, no idle H.264 decoders, no wait for the decoder check, macOS file copies in pieces, the iPhone client's sources; 20261216.1 = release-20261213.3 + 46: the Screens menu, HEVC encoder ends with its session, clean server stop, reconnect after 1 s, a silent QUIC host waited for once, Mutter input comes back; 20261213.3 = no-Azure build, LAN floor, key on refresh, QUIC close on session end; .2 = quality follows a slow link, X11 horizontal wheel, a pin beats the store) |  | — |
| `freerdp_linux_host` | 20270101.4 [`06c296f4d`](https://github.com/congzhangzh/FreeRDP/commit/06c296f4d677cf4d47a0a1d5047e45c2d0491332) | FreeRDP 3.34.0 @ f79a19def003495423a7b2e6a59a2252b2e37795 (2026-11-30) +992 | our release-20270101.4 (release-20270101.3 + 7: a web gateway for a browser behind SSH, and the session hub itself on Windows and the Mac; 20270101.3 = release-20270101.2 + 11: Windows and Mac computers behind the session hub, openSUSE, and small repairs; 20270101.2 = release-20270101.1 + 0: the same FreeRDP; the app package, a manual, the systems table, all unit tests at GitHub; 20270101.1 = release-20261231.4 + 7: the session hub from a Mac and Windows, and with several users QUIC from the first connection after a logout; 20261231.4 = release-20261231.3 + 11: your computers in the browser through your own hub, and HEVC stays sharp on a fast line; 20261231.3 = release-20261231.2 + 0: the same FreeRDP; the downloaded app can keep a codec chosen in a session; 20261231.2 = release-20261231.1 + 8: the codec, colour and depth can be changed in a running session; 20261231.1 = release-20261230.3 + 0: the same FreeRDP; the web page has a new look; 20261230.3 = release-20261230.2 + 2: a logout of Soul ends the session; the app's one big screen stays one; 20261230.2 = release-20261230.1 + 0: the same FreeRDP; app and server package: an update's signature is checked on the computer itself; 20261230.1 = release-20261229.4 + 5: Linux app: the list of USB devices no longer opens them; Windows: a network adapter in use is never offered and a disk is written out first, the USB switch itself stays off there; 20261229.4 = release-20261229.3 + 16: web page and Windows app: sound, microphone and cameras are switched during a session; Linux app: USB devices too; a server never shares another desktop's screen; 20261229.3 = release-20261229.2 + 1: hub: two computers talk straight to each other; Linux app: sound, microphone and cameras are switched during a session; Windows and Mac servers: QUIC, browsers connect directly; a camera named by the user that is not there is said again; 20261229.2 = release-20261229.1 + 16: hub: two computers talk straight to each other; Linux app: sound, microphone and cameras are switched during a session; Windows and Mac servers: QUIC, browsers connect directly; 20261229.1 = release-20261228.2 + 4: Linux server: a desktop nobody uses gives its picture's memory back, off by default; iPhone: the desktop floats over the other app and its sound goes on; 20261228.2 = release-20261228.1 + 2: Linux server: Soul and sway start beside the desktop you already have; each desktop has a shadow server of its own, named after it; 20261228.1 = release-20261227.2 + 1: Linux server: the session manager can start Soul, a small desktop, for a user who chooses it; 20261227.2 = release-20261227.1 + 15: Linux server with QUIC: a QUIC connection starts the desktop after a restart or a logout, after a good login only; the app says what to do when a new computer does not answer over QUIC only; 20261227.1 = release-20261226.5 + 15: a session hub of your own, a preview for Linux: reach a computer by an ID or a name; Linux server without QUIC and UDP: the desktop comes about 3 seconds sooner; the app's certificate question names the server; 20261226.5 = release-20261226.4 + 2: Linux server: GNOME that the session manager starts without a graphics card draws in one thread, against one cause of a crash; a key no longer types on and on while the line hangs, over TCP too; 20261226.4 = release-20261226.3 + 2: Linux server: a key no longer types on by itself while the line hangs, over QUIC; 20261226.3 = release-20261226.2 + 7: GNOME: no crash when the desktop hangs up while a key goes up, and the clients hear how the session ended; Linux app: back about a second after a change of the network; 20261226.2 = release-20261226.1 + 7: a login right after a logout waits for the old desktop's end; the pointer beside the black bars stays at the picture's edge; 20261226.1 = release-20261225.8 + 6: a client counts the logins a server closes right after they succeed, and stops after 1 at a first connection, 3 for a lost session; 20261225.8 = release-20261225.7 + 2: over QUIC the server waits until the client has read why the session ended; a client reads a reason that has already arrived before it takes the line for lost; 20261225.7 = release-20261225.6 + 26: the Linux app says when the connection is lost and comes back by itself; it asks about a certificate in a window of its own; 20261225.6 = release-20261225.5 + 4: after a logout from GNOME or KDE Plasma the server tells the app so, and the Linux app stays closed; 20261225.5 = release-20261225.4 + 3: GNOME keeps the mouse pointer after a reconnect, the Linux app says when it could not show its certificate question, a browser tab keeps its title while the screen is measured; 20261225.4 = release-20261225.3 + 5: the app keeps the window that says why a connection ended, a stop ends the wait for a silent QUIC server at once, a declined certificate is not asked about again; 20261225.3 = release-20261225.2 + 5: the session manager says within seconds that a server failed to start, the certificate and its key are made and used only as a pair, a covered window on X11 is drawn again; 20261225.2 = release-20261225.1 + 1: the round button builds for Windows too: two names that Windows reserves; 20261225.1 = release-20261224.5 + 16: Linux app: a round button with a panel in place of the bar at the top, the whole picture after leaving full screen, sound in time after a pause; KDE Plasma: input through libei, the screens wake at a login, clicks right after a scale change; 20261224.5 = release-20261224.3 + 12: KDE Plasma unlocks with the RDP login; a locked desktop stays locked when the app reconnects by itself; GNOME comes back at once after a lock; seven safety repairs from the FreeRDP project for the app; 20261224.3 = release-20261224.2 + 3: a repair for QUIC on the Linux server; on GNOME no more magenta block, and the mouse pointer stays where it is when somebody connects; 20261224.2 = release-20261224.1 + 6: a key or mouse button no longer stays pressed on GNOME, and repairs for shared folders; 20261224.1 = release-20261223.2 + 43: repairs for the apps and the three servers, named in the notes once it is out; 20261223.2 = integration-all-next162 = release-20261223.1 + 6: the KWin server sends the first picture of a desktop on which nothing moves, the app's window keeps the size the user gives it, and the Linux app's sound on PulseAudio's interface catches up after the network stood still; 20261223.1 = integration-all-next161 = release-20261222.1 + 25: in the Linux app typing no longer waits for a large picture and a picture crosses the link once, a shared USB device belongs to one session at a time, QUIC goes on when a router gives it another port and comes back at once after a sleep and sooner after a server that ended, and the app ends when a USB device leaves while it closes; 20261222.1 = integration-all-next157 = release-20261218.4 + 3: QUIC comes back after the session manager restarts, web clients hear of it only while it is served; 20261218.4 = integration-all-next156 = release-20261218.1 + 9: a large clipboard picture no longer crawls beside moving pictures, a newer copy ends a large clipboard answer on its way, the Windows client drops sound that piles up after a stall, the iPhone client's copied text; 20261218.1 = integration-all-next154 = release-20261217.1 + 12: a clipboard picture no longer stops a session (large channel writes in pieces), the client never ends over the clipboard, the Windows client fetches a picture at the paste; 20261217.1 = integration-all-next153: Screens on the server (/screens-on-server), screens belong to the device that made them, no idle H.264 decoders, no wait for the decoder check, macOS file copies in pieces, the iPhone client's sources; 20261216.1 = release-20261213.3 + 46: the Screens menu, HEVC encoder ends with its session, clean server stop, reconnect after 1 s, a silent QUIC host waited for once, Mutter input comes back; 20261213.3 = no-Azure build, LAN floor, key on refresh, QUIC close on session end; .2 = quality follows a slow link, X11 horizontal wheel, a pin beats the store) |  | — |
| `avm` | 20261217.1 [`5d587ea06`](https://github.com/congzhangzh/avm/commit/5d587ea06471630fb77b79fca55405e0c6c59ad3) | AVM (AV2 reference) main, our fork | its release {version} on congzhangzh/avm: libavm, AV2's reference encoder and decoder, with our realtime speed work (cpu-used 9 for screens, 10 for camera-like content, tiles packed on the encoder's threads); built with the two ML encoder experiments off (no TensorFlow Lite), as its release kit does | its release kit's gate (56/56 decode vectors on x86_64, aarch64, wasm), then here the AV2 session on the Windows host (`test/windows-host.ps1`) | — |
| `kvazaar` | master-9657b0ba4 [`9657b0ba4`](https://github.com/ultravideo/kvazaar/commit/9657b0ba4c2895b00f9490913cd025965bdfad7c) | its master after 2.3.2 | one kit patch (build/patches/kvazaar/): -Wa,-muse-unaligned-vector-move for GCC only, which llvm-mingw's clang refuses (the Windows hosts); pinned by commit because 4:4:4 (RExt) since b5f9a7ce0 and the 8/10/12 bit multilib since 590e64223 are in no release yet; built static for the three hosts: HEVC in software in all four modes (WITH_KVAZAAR), after the hardware encoders. Recheck at each Kvazaar release and move to its tag. macOS host: 4:4:4 is checked on the encoder side only (no 4:4:4 decoder in the Mac client) | `hevc-h2a-tests` (encode and decode of each mode, FreeRDP's unit tests), the host HEVC sessions | — |
| `xrdp` | 20261110.1 [`2e975a4ea`](https://github.com/congzhangzh/xrdp/commit/2e975a4ea8cee93b9563ce4950c98eb0af6e26e5) | xrdp devel @ 5943357a (2026-10-14) | 132 commits on their way upstream: AV2 with libavm, 4 reference frames by default (`[AV2] dpb_size`), rate control q/cq/cbr/vbr for AV1 and AV2 (`rate_control`) (avm-6e's encoder; AV2 sent as FreeRDP merged it, under the AV1 codec ID with FRDP_2, since release-20261110.1; built with --enable-av2, off in the codec order until the server puts it first), Wayland sessions (wlup: sway, GNOME, KDE), GNOME and KDE with a monitor per RDP monitor and the client's primary as their own (branches feature-wlup-mutter-multimon, feature-wlup-kwin-multimon), and a max_fps setting for them, KWin 6.8's custom modes (kde_output_management_v2 22), AV1 with 4:4:4, encoder paced by the client's frame acknowledgements, Opus sound fixes (#3922: 2 of its 3 commits); plus the JPEG quality byte compared as unsigned, so it builds on ARM64 (branch caps-jpeg-quality-unsigned) | the login test, Xorg and Wayland, on x86_64 and ARM64; the ARM64 fix also by a build with -funsigned-char, which fails without it | [xrdp#3904](https://github.com/neutrinolabs/xrdp/issues/3904) [xrdp#3911](https://github.com/neutrinolabs/xrdp/issues/3911) [xrdp#3912](https://github.com/neutrinolabs/xrdp/issues/3912) [xrdp#3913](https://github.com/neutrinolabs/xrdp/issues/3913) [xrdp#3914](https://github.com/neutrinolabs/xrdp/issues/3914) [xrdp#3915](https://github.com/neutrinolabs/xrdp/issues/3915) [xrdp#3922](https://github.com/neutrinolabs/xrdp/issues/3922) |
| `mutter` | 51.0-1.fc45 | Fedora 45's 51.0-1.fc45 | an opt-in for Fedora 45: Fedora's own source package plus our fix for a Wayland window that lands on the wrong monitor when the monitor layout moves its monitor (2 commits, patches/mutter/0001-0002: the main monitor from the newest pending move after a layout change, also when the client acks an older configure; as of 2026-10-28) and upstream's open fix for touchpad scrolling through libei (3 commits, patches/mutter/0003-0005, merge request !5431 as of 2026-11-14: a scroll step smaller than a wheel notch was dropped, now it scrolls smoothly), release 1.0kit2, so Fedora's next update replaces it | 20 of 20 runs of the All screens check on the right monitor (stock 51.0: 1 of 10 wrong; 0 of 11 vs 5 of 7 with the server on one CPU); scrolling from the web client into a GTK app, on GNOME 50.5 with !5431: 50 touchpad steps worth 2 notches scroll 1.65 notches (2.01 with the SDL client's own fix), 0 without, the mouse wheel 3 of 3 either way; build/build-mutter.sh installs it with Fedora's gnome-shell | [mutter#5162](https://gitlab.gnome.org/GNOME/mutter/-/issues/5162) [mutter!5438](https://gitlab.gnome.org/GNOME/mutter/-/merge_requests/5438) [mutter!5431](https://gitlab.gnome.org/GNOME/mutter/-/merge_requests/5431) |
| `rdp_kit_client` | 20270101.3 [`e0370864f`](https://github.com/congzhangzh/rdp-kit-client/commit/e0370864f12fa39444b2d6722c1e70755c1669de) | its release 20270101.3 | our own connection window, RDP Kit Client (Tkinter; freerdp-tk until 2026-11-28), shipped with the clients and their Python; `rdp-kit-client` / `rdp-kit-client.cmd` starts it (the old `freerdp-tk` / `freerdp-tk.cmd` still do: they print the rename line and start it). Since 0.3.0 it keeps passwords in the system's own store (Credential Manager, Keychain, Secret Service or KWallet) through keyring: the kit bundles keyring and what it needs on each OS, at the versions and SHA-256 of its own uv.lock (`build/launcher.sh`, add_tk_deps) | the smoke test loads it with the bundled Python on every distribution; the build imports keyring and its backend's libraries with it (Linux, macOS) | — |
| `sdl3_wasm` | 3.4.22+timer [`cdc794cf4`](https://github.com/congzhangzh/SDL/commit/cdc794cf428d359acbf59a197d4996d47648cf1a) | SDL `release-3.4.22` | 1 commit: the Emscripten timers are safe to use from any thread. Since 4d8f84f161 (in 3.2.30 and 3.4) they run with pthreads too, but a timeout belongs to the thread that set it: a timer removed from another thread fired through a freed entry ("table index is out of bounds" in `SDL_Emscripten_TimerHelper`), in about 1 of 3 first sessions. 3.4.18 already has upstream's `FS.mkdir("/tmp/filedrop")` guard, which 3.2.30 needed backported (a second window, FreeRDP's retry dialog, threw `EEXIST` and hung a JSPI client after a network drop) | freerdp-web's whole suite on Asyncify and JSPI builds, 28 of 28 runs, `test-capture` and `test-reconnect` included, with the page's pointer-event fix (SDL 3.4 reads the mouse from pointer events); `SDL_timer.c` compiles with `-Werror` | [SDL#16587](https://github.com/libsdl-org/SDL/issues/16587) |
| `freerdp_web` | 20270101.4 [`5a24d690e`](https://github.com/congzhangzh/freerdp-web/commit/5a24d690ed6e8940b4e20dd529c314afd514a3c1) | its release 20270101.4 | our own page, taken by its release tag | its unit tests and page checks (freerdp-web CI), then the web login test | — |
| `ngtcp2` | 1.26.0 [`50370a0bd`](https://github.com/ngtcp2/ngtcp2/commit/50370a0bd213f61df6b3a1b7836423027eac14e4) | its release 1.26.0 | unchanged, pinned by its tag's commit; built static with its OpenSSL backend (crypto_ossl) for FreeRDP's RDP over QUIC (WITH_QUIC) in the Linux host and the SDL clients; not in the web client (a browser has no UDP) nor yet the Windows and macOS hosts | the Linux host's GNOME test: a client with /quic and a dead TCP port through the session manager's --quic | — |
| `libei` | 1.6.0 `8a46bf3d4` | its release 1.6.0 | unchanged, pinned by its tag's commit; the client library alone, built static for the Linux host (AlmaLinux 9 has none) | the Linux host's GNOME test (keys typed through libei) | — |
| `libpng` | 1.6.59 [`cd952f49f`](https://github.com/pnggroup/libpng/commit/cd952f49f95bb27154ae77dbb103032d95f6e580) | its release 1.6.59 | unchanged, pinned by its tag's commit; built static for the Linux host: WinPR's PNG <-> bitmap for the clipboard (WINPR_UTILS_IMAGE_PNG) | `build/check-portable.sh` (no libpng from the system) | — |
| `librfxcodec` | [`0badc062e`](https://github.com/neutrinolabs/librfxcodec/commit/0badc062e96d170af57870480a4aa7cf469302b0) | xrdp's submodule | unchanged: the commit `xrdp` uses | built with xrdp | — |
| `libpainter` | [`379b8fbf4`](https://github.com/neutrinolabs/libpainter/commit/379b8fbf40f309829364bf3414d721f9ba77766d) | xrdp's submodule | unchanged: the commit `xrdp` uses | built with xrdp | — |
| `xorgxrdp` | 20261018.1 [`59d0735c4`](https://github.com/neutrinolabs/xorgxrdp/commit/59d0735c4321b5baff3feaa980a01f78a1c1e96f) | xorgxrdp devel | unchanged: the development commit whose module interface `xrdp` needs | the Xorg login | — |
| `x264` | `b35605ace` | x264 `stable` branch | unchanged: x264 has no releases | the xrdp login tests (H.264) | — |
| `pipewire_xrdp` | 0.2 [`748f562d6`](https://github.com/neutrinolabs/pipewire-module-xrdp/commit/748f562d616590c678d5b06722f3fe5ae9707465) | release v0.2 | unchanged, pinned by its tag's commit; built for Fedora only, which does not package it | built in the Fedora xrdp jobs | — |
<!-- pins: end -->

## Build

```sh
./build.sh            # needs podman or docker; writes dist/sdl3-freerdp-<version>-linux-<arch>.tar.xz
```

The build runs in an AlmaLinux 9 container (glibc 2.34), and links every
library statically except glibc, libgcc_s and libpulse. SDL3 opens X11, Wayland and
its audio backends at runtime, so the same binary works in X11 and Wayland
sessions. `build/check-portable.sh` fails the build if the client needs
any other host library, needs a newer glibc, or exports library symbols.

The archive contains the client, the licences of every component inside
it, and a `MANIFEST` with the versions, hashes and build options.

### Rebuilding quickly

Every build keeps what it can between runs:

| Kept | Where | Off with |
|---|---|---|
| downloads | `~/.cache/rdp-release-kit/sources` | (delete it) |
| built dependencies, rebuilt when their pin or compiler changes | each build's work tree | (delete it) |
| compiled objects (ccache) | `~/.cache/rdp-release-kit/ccache/<build>` | `CCACHE=off` |
| build tools: a builder image per build and distribution, made again after a week or when `build/tools.sh` or `deps/` change | `rdp-release-kit-<build>:<image>` | `BUILDER=off` |

The client and the packages are still configured and built from scratch
on every run, as a release must be; ccache makes that cheap, and a build
from the cache is byte for byte the build without it. `KIT_CACHE=<dir>`
moves the Windows and xrdp work trees and caches elsewhere.

To build a source from a local checkout instead of its pin, edits
included, set `SRC_<name>` for one run or list it in `sources.local`
(never committed):

```sh
SRC_freerdp=$HOME/src/FreeRDP ./build.sh                       # the Linux client
SRC_freerdp=$HOME/src/FreeRDP ./build-windows.sh x86_64        # the Windows client
SRC_freerdp=$HOME/src/FreeRDP ./build-wasm.sh                  # the web client
SRC_xrdp=$HOME/src/xrdp SRC_xorgxrdp=$HOME/src/xorgxrdp \
    ./build-xrdp.sh debian:13                                  # the xrdp packages
echo "freerdp dir $HOME/src/FreeRDP" > sources.local           # every run
```

The checkout's files (those git knows, tracked or new, its submodules'
too) are copied by content, so an unchanged file keeps its time stamp,
and the build tree of a local source is kept and not configured again
while the options stay the same: Ninja or make recompiles only what
changed. `LTO=off` (with a local FreeRDP) skips link-time optimisation;
the Windows and web clients keep ThinLTO's cache between links instead.
The result says so: `-local` in a client's name and an `OVERRIDE` line in
its `MANIFEST`, release `0local1` in an xrdp package's version. CI
refuses any override (`test/overrides.sh` checks that).

Measured with 8 build threads, before these changes → now (the edit: a
new function in one file, so it compiles and links for real):

| | rebuild, nothing changed | one file edited, local source |
|---|---|---|
| Linux client | 36 s → 26 s | 21 s → 5.5 s (`LTO=off`) |
| Windows client (x86_64) | 56 s → 15 s | 5.1 s (ThinLTO, cached), 3.3 s (`LTO=off`) |
| web client | 145 s → 124 s | 55 s → 46 s, of which Binaryen's post-link passes 22 s |
| xrdp packages (debian:13; measured on the preview, now the only xrdp) | 101 s → 43 s | 7 s (xrdp and xorgxrdp local) |

A local xrdp build installs xrdp with its files' time stamps (xorgxrdp
includes its headers from there) and compresses its packages with
`xz -1` (default xz: 6 s for xrdp's).

## Windows client

```sh
./build-windows.sh            # dist/sdl3-freerdp-<version>-windows-{x86_64,aarch64}.zip
```

Cross-compiled in a Debian container with
[llvm-mingw](https://github.com/mstorsjo/llvm-mingw) (clang, libc++, UCRT),
whose one toolchain covers x86_64 and native ARM64 Windows. Every library
is linked statically, with libc++, so the zip holds one `.exe` that needs
only Windows' own DLLs; `build/check-windows.sh` fails the build otherwise.
TLS comes from OpenSSL, static, as in the Linux and macOS builds (LibreSSL
until 2026-11-30): RDP's UDP needs it, used only when asked for
(`/multitransport:udp`). The deprecated
3.x API is left out, as upstream's `scripts/mingw.sh` does.

Wine can not run it: Wine has no `_aligned_recalloc` in its UCRT yet.

## Web client (preview)

```sh
./build-wasm.sh                 # dist/wasm/web/ (the page) and dist/wasm/freerdp-web-<version>.zip
test/wasm-session.sh dist/wasm/web <freerdp-web>/rdp-gateway.sh   # log in from a browser
```

FreeRDP's SDL3 client compiled with Emscripten (6.0.13, pinned by digest),
with the [freerdp-web](https://github.com/congzhangzh/freerdp-web) page and
its passkey vault for saved hosts, both pinned by commit in `sources.lock`.
AV1 is decoded with the browser's WebCodecs, dav1d where those cannot. The
page works from a host that cannot send COOP/COEP headers, such as GitHub
Pages: a service worker adds them for the client's threads.

A browser cannot open TCP connections, so the page reaches the RDP server
through a WebSocket gateway, best in one step over SSH with websockify on
the server (nothing to install on your computer but ssh):

```sh
ssh -tt -L 127.0.0.1:3390:127.0.0.1:3391 user@server websockify 127.0.0.1:3391 127.0.0.1:3389
```

then connect the page to `127.0.0.1:3390`. For the kit's shadow server, use 3388
in place of 3389 (3389 is xrdp's and the system's own RDP server's). From the published page, Chrome
asks whether the site may access other apps and services on this device:
allow it, that is how the page reaches the gateway on 127.0.0.1 (Chrome's
Local Network Access protection). freerdp-web's `rdp-gateway.sh` runs that
line; its README explains each part and the risks: this is a hobby project,
and keeping your servers safe is up to you.

`test/wasm-session.sh` tests it the way a user runs it: the page from a
plain static server without COOP/COEP, the gateway from `rdp-gateway.sh`,
and an RDP server reachable only through SSH (the kit's xrdp in a
disposable container); it passes when the browser's login starts an Xorg
session on the server. With `PAGE_URL=` it tests the published page
instead, granting the local network permission as a user would; CI does
that after every deploy. The test's ssh ignores your `~/.ssh/config`, so
nothing of yours (agent, keys, proxies) reaches the throwaway server.

`SERVER=gnome test/wasm-session.sh …` logs in to GNOME on Wayland instead:
gnome-shell headless with gnome-remote-desktop, in an unprivileged container
(`test/gnome/`; no systemd: the session starts its own bus and PipeWire). Its
client connects without the clipboard channel, because gnome-remote-desktop
aborts when it cannot mount its FUSE clipboard, and a container has no
`/dev/fuse`.

`SERVER=xrdp-gnome` and `SERVER=xrdp-kde` log in through the kit's xrdp, in
AV1, to GNOME (Fedora 45, `test/xrdp-gnome/`) and to KDE Plasma (Arch with
KWin 6.8, `test/xrdp-kde/`, xrdp compiled there from the pinned sources). Both
run systemd as PID 1, so they need podman (rootless here; `PODMAN=` another).
KWin 6.8 renders in software with `/dev/udmabuf`, no GPU, DRM node or vgem;
the user running podman must be able to open it (group `kvm`).

**Several monitors: a ladder.** `test/screens.sh <page dir> <rdp-gateway.sh>
<tests dir> [server …]` runs, for each server, rung 1, the one-monitor login
above, and then, on a fresh server of the same kind, the rung above it:
freerdp-web's own All screens tests (`test-screens*.mjs` of the page; CI
takes the pinned page's), through `SCREENS=<tests dir> test/wasm-session.sh`.
Rung 2 is xrdp with Xorg, against xrdp's upstream release as Debian 13
ships it (`xrdp-original-xorg`; the packages dir `debian` makes
`wasm-session.sh` install Debian's own xrdp) and the kit's xrdp
(`xrdp-xorg`): two screens as a monitor each and as one
wide desktop, the second window's picture, mouse, keys, the captured cursor,
Reconnect, closing it. Rung 3 is GNOME and KDE on Wayland through the
kit's xrdp and its wlup module (`xrdp-gnome`, `xrdp-kde`): a desktop monitor
per screen, this window's the primary, the session's windows kept on it,
also after Reconnect. Its summary (`dist/test/screens/summary.md`) says at
once whether a failure is basic (rung 1 fails already) or one of several
monitors (rung 1 passes, the rung above fails). The CI's `screens` job runs
it for each server on a runner of its own; nothing waits for it, so a red
rung shows without holding a release back.
A rung whose only failures are known ones (`KNOWN` in `test/screens.sh`:
server, check, why) is marked KNOWN in the summary and stays green; any
other failed check still fails it. Known today: `xrdp-gnome`'s "the
session's windows stay on this window's screen", a race in Mutter (when
the layout moves the window's monitor, a pending Wayland move takes the
monitor under the window's old position, about half the time).

`DEMO_VIDEO=demo.mp4 test/wasm-session.sh …` (with any `SERVER=`)
records a demo instead, at 1920 × 1080 with sound: `test/wasm-demo.mjs`
plays a visit (the page, the SSH line, the form, the settings, a session,
typing in a terminal, then `webdemo`: Firefox on the server with web video
next to WebGL, Info, Disconnect), with a pointer, captions and a corner label
(`xrdp + Xfce`, `gnome-remote-desktop + GNOME Wayland`). Chrome's screencast
records the picture; a copy of the page's Web Audio output records the
sound; ffmpeg joins them. The media, Big Buck Bunny (© Blender Foundation,
CC BY 3.0) and the WebGL Aquarium (© Google, BSD), are fetched once by
`test/demo-assets.sh` into `~/.cache/rdp-release-kit/demo`, pinned, never
into the repository. Everything else is synthetic: the user, the password,
the throwaway server. Chrome runs muted, so nothing plays on this
computer's speakers; `KEEP=1` leaves the server running to look inside.
With `DEMO_SCREENS=1` (and `SERVER=xrdp-gnome`), `test/wasm-demo-screens.mjs`
records All screens instead: the page on the left of two 960 × 1080 screens,
Separate screens opens a window on the right one, and both windows' screencasts
are put side by side in one 1920 × 1080 video (no sound).

The demo videos are a kit product. `test/record-demos.sh [server …]` records
them with what a kit commit published (its web client and xrdp packages,
checked against their `SHA256SUMS`; `KIT_COMMIT=newest` for the newest),
encodes them at 720p, and writes `demo.json`. A recording passes only if
the session sent its picture, the remote desktop shows detail, and the web
video can be heard. Each is named for what it shows, the xrdp ones by which
xrdp: `xrdp-original-xfce` (xrdp's upstream release, Debian 13's own
packages), `xrdp-gnome`, `xrdp-gnome-screens` (two screens), `xrdp-kde`
(the kit's xrdp; `xrdp-preview-*` until 2026-10-27, which
`build/site-anchors.json` still knows), and `grd-gnome` (gnome-remote-desktop). After every green build on main, the
`demo` workflow records them, each on its own runner, and publishes them once as
`demo-<YYYYMMDD>.<N>-<kit commit>`; the rolling release carries them too, and
the site, published from a rolling release, shows that release's set. A push to the branch `demo-ci` records
without publishing.

To come: `test/fetch-release.sh <tag>`, fetching a release's web client and
xrdp packages (checked against `SHA256SUMS`), so the tests run on released
builds as easily as on local ones; xrdp with GNOME on Xorg.

**The site** (congzhangzh.github.io/freerdp-web/) is published from here,
by hand, from a kit release: *Run workflow* on `site` (the release, default
the latest; tick **publish**). `build/site.sh <release> <dir>` assembles it:
the release's web client and page, its demo videos with their lasting
addresses (`build/site-anchors.json`) and groups (`build/demo-show.json`), `RELEASE`. Before it goes live,
freerdp-web's page test (`test-page.mjs` at the page's commit) and a browser
login from exactly those files to the release's xrdp, Asyncify and JSPI;
then it goes to freerdp-web's branch `gh-pages` as a commit of its own (a
deploy key for that repository, secret `FREERDP_WEB_PAGES_KEY`), which its
Pages serve, and a login from the published site checks it. Without
**publish**, every check runs and nothing goes live. freerdp-web holds the
page's source and its release tags, which the kit pins; until 2026-10-27 it
published the site itself, pulling the kit's pre-releases back, a cycle that
made every rename a two-repository dance. The pre-release
`web-<YYYYMMDD>.<N>-<kit commit>` (the tested client of the pinned page,
published once on each push) stays, for anyone who wants that client alone.
A pull request builds and tests only.

## Linux host

```sh
HOST=1 ./build.sh     # dist/freerdp-host-<version>-linux-<arch>.tar.xz
test/linux-host.sh gnome   # GNOME 50 headless (systemd, podman), the server as its user unit
test/linux-host.sh xorg    # Xfce on Xvfb, /subsystem:x11
test/linux-host.sh gnome-sesman   # one part of them, as CI runs them side by side (test/linux-host/inside.sh)
```

FreeRDP's shadow server for a Linux desktop: it shares the session that is
already there, as the Windows and macOS hosts do. One binary has two
subsystems and takes, at start, the first that finds a monitor: Mutter (GNOME,
on Wayland or X11, through Mutter's own screen-cast and remote-desktop
interfaces: PipeWire for the picture, libei for the input, Mutter 45 and newer)
and X11 (any other X11 desktop); `/subsystem` lists them, `/subsystem:x11`
forces X11. It is built in the Linux client's AlmaLinux 9 image, with the
host's headers on top (`build/linux/host.Dockerfile`), and links FreeRDP,
OpenSSL, Opus, libaom (AV1), libavm (AV2), libei and libpng statically; from the
system it takes glibc 2.34 or newer, PAM, libsystemd, PipeWire and the X11
libraries (`build/check-portable.sh` checks that list). The archive holds a
systemd user unit, `freerdp-shadow.service`, on 127.0.0.1 only, restarted on
a failure but not after GNOME's Stop (the server then ends with 0), that logs
to the unit's journal through WinPR's journald appender (`WITH_SYSTEMD=ON`,
`WLOG_APPENDER=journald`, INFO), and a README (`build/linux/host-README.txt`):
install, reach it over SSH. Logins are the session owner's own account (PAM,
TLS security). The main way to install it on GNOME is the session manager
`freerdp-shadow-sesman` (FreeRDP's `WITH_SHADOW_SESMAN`) and its system unit
`freerdp-shadow-sesman.service`, which runs as root on 127.0.0.1:3388 and
hands each connection to the shadow server of the GNOME session of the user
it names (see [The session manager](#the-session-manager-runs-as-root)).

`test/linux-host.sh` runs it in a throwaway container with the kit's Linux
client on an Xvfb of its own. `gnome`: GNOME Shell headless with systemd as
PID 1 (podman `--systemd=always`), the package installed as its README says;
the checks read the server's lines from the unit's journal as its user would
(`journalctl --user -u freerdp-shadow`) and are the default subsystem
(Mutter), the `/subsystem` list, AV1 and AV2 frames once the screen changes
(an idle GNOME sends no full frame for a while, so a window with a clock
runs), the server's idle CPU with a client (under 20 %), keys typed through
libei, the session's sound (a 1 kHz tone played into WirePlumber's Dummy
Output, as there is no sound card) reaching the client in Opus as it plays,
another account refused, the sharing stopped from GNOME
(`org.gnome.Shell.Eval`, with GNOME Shell in `--unsafe-mode`) ending the unit
with 0 and no restart, those lines coming from WinPR's journald appender
(`_TRANSPORT=stdout`, identifier `freerdp-shadow-cli`, INFO at priority 6 and
WARN at 4), and the session manager installed as root as the README says: its
unit on 127.0.0.1:3388 only, tester handed to the shadow server of tester's
GNOME (logged in, AV1 frames), a user with no GNOME session refused, and,
once that user is in `freerdp-headless`, a headless GNOME started for them
(logged in, the shadow server's virtual monitor, frames with the screen
changing, its sound, still running after the client leaves). `xorg`: Xfce on
Xvfb, the unit's arguments with
`/subsystem:x11`, AV1 frames, another account refused. CI runs both, on an
x86_64 and an aarch64 runner, in a rootful podman container (`linux-host-test`); the release waits for them and
carries the archive.

### Installing the Linux host

Each release has `freerdp-host-<version>-linux-x86_64.tar.xz` and
`freerdp-host-<version>-linux-aarch64.tar.xz` for ARM64 (their checksums in the
release's `SHA256SUMS`). There are two ways to install it. Both listen on
127.0.0.1:3388, so install one or the other (or give the second a port of its
own, never 3389, which belongs to the system's own RDP servers: GNOME Remote
Desktop, xrdp):

- **[The session manager](#the-session-manager-runs-as-root)**, the main way on
  GNOME: one root service for every user of the computer, there before anyone
  logs in, headless sessions included.
- **[The user unit](#the-user-unit-your-own-desktop-no-root)**, without root, on
  GNOME or any other X11 desktop: it shares the desktop session you're in, for
  your own account only.

### The session manager (runs as root)

`freerdp-shadow-sesman` gives every user of the computer one port to their
own GNOME session, without the user unit; it is the way to install the Linux
host on GNOME. **It runs as root**, as a system service on 127.0.0.1:3388 (the
user unit's port too: install one or the other). It reads the client's first packet only (the user it
names, `Cookie: mstshash=<user>`), finds that user's GNOME Shell, starts the
shadow server in the user's own systemd manager (`freerdp-sesman-shadow-gnome`, one for each
desktop, on a socket in `/run/user/<uid>`) unless it runs already, drops to the user and
relays the connection. It never sees a password: TLS and the login stay in
the shadow server (PAM, the session's owner only). A user with no GNOME
session gets a headless GNOME Shell with a monitor of its own if they are in
the group `freerdp-headless` (the unit's `--headless-group`; it does nothing
until you make the group: `sudo groupadd -f freerdp-headless`,
`sudo usermod -aG freerdp-headless <user>`), and is refused otherwise. The
headless session keeps running after the client leaves, so the next
connection finds the same desktop. As root and before any login, it reads
nothing but that first packet; still, keep the port on 127.0.0.1 (over SSH) or
private. Install it from the same archive,
as root, in `/opt/freerdp-host` (a root service must not run files a user can
change):

```sh
sudo rm -rf /opt/freerdp-host   # an earlier version, if any
sudo tar -xJf freerdp-host-*-linux-$(uname -m).tar.xz -C /opt
sudo mv /opt/freerdp-host-*-linux-$(uname -m) /opt/freerdp-host
sudo chown -R root:root /opt/freerdp-host
sudo cp /opt/freerdp-host/freerdp-shadow-sesman.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now freerdp-shadow-sesman.service
```

Reach it over SSH (`ssh -N -L 13388:127.0.0.1:3388 user@server`),
log in with your own account. Its log: `sudo journalctl -u freerdp-shadow-sesman`;
the shadow server's: `journalctl --user -u 'freerdp-sesman-shadow-*'`. Remove it with
`sudo systemctl disable --now freerdp-shadow-sesman.service`, then delete
`/etc/systemd/system/freerdp-shadow-sesman.service` and `/opt/freerdp-host`.

### The user unit: your own desktop, no root

Install it for your own account, in the desktop session you want to share (the
archive's `README.txt` says the same):

```sh
tar -xJf freerdp-host-*-linux-$(uname -m).tar.xz
mkdir -p ~/.local/opt ~/.config/systemd/user
rm -rf ~/.local/opt/freerdp-host   # an earlier version, if any (your settings stay)
mv freerdp-host-*-linux-$(uname -m) ~/.local/opt/freerdp-host
cp ~/.local/opt/freerdp-host/freerdp-shadow.service ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now freerdp-shadow.service
```

It starts with the desktop session (GNOME starts `graphical-session.target`)
and logs to the unit's journal: `journalctl --user -u freerdp-shadow` (`-f`
to follow it) shows what it shares and who logs in. A desktop that does not
start that target (Xfce, MATE) starts it from its autostart:
`systemctl --user import-environment DISPLAY XAUTHORITY && systemctl --user start freerdp-shadow`.
Stopping the sharing from GNOME's top bar ends the server and it stays
stopped; `systemctl --user restart freerdp-shadow` brings it back.

**Keep it on 127.0.0.1 and reach it over SSH.** The unit binds the server to
the loopback interface only (`/bind-address:127.0.0.1`); do not change that
to open port 3388 to the network (see [Deploying a server](#deploying-a-server-keep-rdp-off-the-internet)).
From the client:

```sh
ssh -N -L 13388:127.0.0.1:3388 user@server &
sdl-freerdp /v:127.0.0.1:13388 /u:user
```

The login is the account whose desktop it is, checked by the system's PAM
over TLS; any other account is refused. Remove it with
`systemctl --user disable --now freerdp-shadow.service`, then delete
`~/.config/systemd/user/freerdp-shadow.service` and `~/.local/opt/freerdp-host`.

Where the journal is kept in memory only (no `/var/log/journal`), journald
keeps no file per user and `journalctl --user` may show nothing: read the
server's lines as root (`sudo journalctl -t freerdp-shadow-cli`), or set
`Storage=persistent` in `/etc/systemd/journald.conf`.

## xrdp packages

```sh
./check-deps.sh               # does each release have what the build needs?
./build-xrdp.sh               # dist/xrdp/<release>/*.deb or *.rpm, for every release in distros.list
./build-xrdp.sh debian:13     # or just one
test/xrdp-session.sh debian:13   # install in a fresh container, log in over RDP: Xorg, then Wayland
```

The kit builds one xrdp, ours: xrdp's development branch with the work
that is on its way upstream, picked on the fork as a release
(`release-<YYYYMMDD>.<N>`, `xrdp` in `sources.lock`, with its two
submodules): Wayland sessions (the wlup module: sway, GNOME through
Mutter's remote desktop API, KDE Plasma through KWin's protocols), GNOME
and KDE with a monitor per RDP monitor, AV1 (FreeRDP's GFX extension, with
4:4:4), smoother video on slow links (the encoder is paced by the client's
frame acknowledgements), Opus sound fixes. xorgxrdp is built from its
development branch, whose module interface it needs. Until 2026-10-27 the
kit also built xrdp's release, 0.10.6.1, as a second line, and this one as
a preview; the preview is now the release, and the pre-releases and
packages lost "preview" from their names (`xrdp-<YYYYMMDD>.<N>-<kit
commit>`).

The packages are built in a stock container of each release, against that
release's PAM, OpenSSL, X11 libraries and Xorg server (xorgxrdp is an Xorg
driver and must match its server exactly). x264 (H.264) and Opus are built
from `sources.lock` and linked statically, because not every release ships
them (Fedora has no x264); Fedora's packages come with PipeWire's xrdp
module (`pipewire-module-xrdp`, a session's sound), which Debian and Ubuntu
package themselves.

What each release needs is in two plain lists, one package per line with
the reason: [`deps/deb.txt`](deps/deb.txt) for Debian and Ubuntu,
[`deps/rpm.txt`](deps/rpm.txt) for Fedora. `check-deps.sh` prints, for each
release, every listed package with the version the release has, and every
run-time dependency of the built packages with the version that would be
installed, each line starting with `ok` or `MISSING`. Run it first when
adding a release to [`distros.list`](distros.list).

The packages are named `xrdp` and `xorgxrdp` and take the place of the
distribution's packages of the same name. Their version says what they
are built from, `0.10.80+<pin's version>.<commit>`, with a `0kit<N>`
release suffix (N: the number of kit commits, so every kit change sorts
higher): the `+` sorts it after 0.10.80 and after the kit's earlier
preview packages (`0.10.80~preview.<N>.<commit>`), which it upgrades, and
before xrdp's next release. Services are not started on install, and the
host keys are made on install, never shipped.

The login screen (`xrdp.ini`) lists `[Xorg]` and the Wayland sessions the
release has: `[GNOME]` (code 31), `[KDE]` (code 32) and `[Wayland]` (sway,
code 30); `sesman.ini` starts them. The first one is the default (xrdp
starts it for a client that sends a password). Fedora is Wayland first: its
desktops have no Xorg session, so the Wayland sessions come first, GNOME is
the default, and `xrdp` only suggests `xorgxrdp` (dnf installs recommended
packages, and Fedora's own xorgxrdp is built for xrdp 0.10). Debian and
Ubuntu list `[Xorg]` first, and `xrdp` recommends `xorgxrdp`. The releases in
`distros.list` are marked for what they cannot have: `no-sway` (sway older
than 1.11, wlroots 0.19: the module captures the screen through the
`ext-image-copy-capture` protocols), `no-kde` (plasma-wayland-protocols
older than 1.21: no output device registry, which the KWin backend needs;
built without it) and `no-av1` (no libaom 3.0: built without AV1, clients
fall back to H.264). Marks go after the image, as many as needed:
`debian:13  no-sway no-kde  <note>`. Debian 12 is not built: GNOME's
backend needs GNOME 46 or newer.

`test/xrdp-session.sh` logs in twice: to an Xorg session (xorgxrdp, an
xterm, picked with `autorun=Xorg`), then to a Wayland one (sway, headless, with a terminal), checking
that sesman starts sway for the user and that the module captures its
output at the client's size; a release marked `no-sway` skips the second.
It also checks that the package has the Wayland module and that the login
screen lists GNOME, and KDE unless the release is marked `no-kde`, and
which session is the default (GNOME on Fedora, Xorg elsewhere). The
GNOME and KDE logins themselves run in `test/wasm-session.sh`
(`SERVER=xrdp-gnome`, `SERVER=xrdp-kde`) and the demos.

How to install them, release by release, is in the notes of every rolling
release (`build/xrdp-install-notes.sh` writes that table).

## Container engine

The scripts use docker when it is installed, podman otherwise (or set
`ENGINE`). Every result above was tested with docker. With rootless podman
the builds work, but the xrdp login test fails on Fedora (no Xorg session
starts); that is not solved yet.

## Performance on different hardware

One build per CPU architecture is enough. The hot paths pick their code
at runtime for the CPU they run on: FreeRDP's primitives (colour
conversion, codecs) use SSE/AVX2 or NEON when present, and dav1d has
hand-written assembly with runtime CPU detection. The kit builds for the
architecture baseline, never `-march=native`, so the binary runs on any
CPU of the architecture. AV1 on the graphics card needs no FFmpeg: the
clients decode through D3D11VA (Windows), VA-API (Linux) and VideoToolbox
(macOS, M3 and newer), the shadow servers encode through Media Foundation
(Windows) and VA-API (Linux); dav1d and libaom take over where the card
can't. `/codec-list` shows what a computer has.

Not included yet: H.264 in the clients (OpenH264 is only usable through Cisco's binary,
which FreeRDP (3.32.2 and the preview) does not find under its current name
`libopenh264.so.8`; the Windows and macOS shadow servers encode H.264 with the
system's own encoder), smart cards, Kerberos, USB redirection, FUSE file
clipboard.

## Deploying a server: keep RDP off the internet

RDP servers are a frequent attack target, and xrdp in particular changes
quickly. Do not expose an RDP port (3389, or the shadow server's 3388) to
the network. Let the server listen on
the loopback interface only, and reach it through SSH, which already
handles authentication, keys and brute-force protection:

```ini
; /etc/xrdp/xrdp.ini
port=tcp://.:3389          ; 127.0.0.1:3389 only
```

```sh
# on the client
ssh -N -L 3389:127.0.0.1:3389 user@server &
sdl-freerdp /v:127.0.0.1:3389 /u:user
```

The same applies to gnome-remote-desktop and any other RDP server.

## Licences

The kit itself (its scripts, workflows and documents) is licensed under
the Apache License 2.0: see [LICENSE](LICENSE) and [NOTICE](NOTICE).

The client combines FreeRDP (Apache-2.0), SDL3 and SDL3_ttf (zlib),
FreeType (FTL), OpenSSL (Apache-2.0), Opus and dav1d (BSD), zlib and
jansson (MIT-style). Their licence texts are in each archive under
`licenses/`.

HEVC is covered by patents. The Linux and Windows clients decode HEVC in software with FFmpeg (LGPL); everywhere else, HEVC uses your GPU's or operating system's codec. Commercial users should check their own HEVC licensing.

**The GPL host (Linux x86_64):** `freerdp-host-<version>-linux-x86_64-gpl.tar.xz` is the same server with x265 added, a second HEVC encoder that's used first when present. Because x265 is GPL, this archive as a whole is under GPL-3.0 (LICENSE.GPL-3.0 inside), and its source is in the same release (the `gpl-source-*` files). The normal host has no GPL code; take this one only if you want x265.
