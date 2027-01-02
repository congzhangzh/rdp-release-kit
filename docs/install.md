# Installing by hand, and every detail

**English** · [日本語](install.ja.md) · [Français](install.fr.md) · [中文](install.zh.md)

**Most people don't need this page.** `uvx rdp-kit-server@latest install` and `uvx rdp-kit-client@latest` bring the right files and set them up; [the manual](https://congzhangzh.github.io/freerdp-web/manual.html) explains them. This page is for a computer without internet, for the files themselves, for the xrdp packages, and for whoever wants to know exactly what is set up.

<a id="what-runs-where"></a>
## What runs where

| System | Connect to it (server) | Desktops the server shows | Connect from it (app) | State |
|---|---|---|---|---|
| **Linux**, x86_64 and ARM64, glibc 2.34 or newer | ✅ `uvx rdp-kit-server` | Wayland: GNOME 45, KDE Plasma (KWin 6.8), sway 1.12 or newer, and our own [Soul](https://congzhangzh.github.io/freerdp-web/soul.html). X11: any desktop | ✅ `uvx rdp-kit-client` | in every release; x86_64 must pass every test |
| **Windows** 10, 11 and Server, x86_64 and ARM64 | ✅ `uvx rdp-kit-server` | the computer's own, the login screen too | ✅ `uvx rdp-kit-client` | in every release; tested on Server 2025 and Windows 11 on ARM |
| **Mac**, Apple silicon | ✅ macOS 13 or newer | the computer's own, the login window too | ✅ macOS 12 or newer | released when a Mac builder is free; else the newest files stay |
| **GNU/Hurd**, Debian, amd64 | ✅ the shadow server, in the steps [below](#on-the-hurd); session manager: not yet | [Soul](https://congzhangzh.github.io/freerdp-web/soul.html), one user and one desktop | not tried | experimental: built from source, not in the release's files |
| **iPhone, iPad** | – | – | 🧪 you build the app yourself from our FreeRDP | not in the App Store |
| **A browser** | – | – | ✅ [the web page](https://congzhangzh.github.io/freerdp-web/), nothing to install | tested with Chrome; [what other browsers lack](https://github.com/congzhangzh/freerdp-web/blob/main/docs/browsers.md) |

<a id="on-the-hurd"></a>
**On the Hurd, step by step.** The server and Soul work there; you build them from source once.

1. Start a Hurd machine: [four ways](https://github.com/congzhangzh/soul-os/blob/main/hurd/start/README.md), one command each.
2. In it, build Wayland, wlroots, GTK and Soul Desktop: [the list](https://github.com/congzhangzh/soul-os/blob/main/hurd/README.md).
3. Build our server: our FreeRDP `release-20270101.6`, the one tried there, with the two `freerdp-…` [patches](https://github.com/congzhangzh/soul-os/tree/main/hurd/patches), then [`rdp/build.sh`](https://github.com/congzhangzh/soul-os/blob/main/hurd/rdp/build.sh).
4. Make a user with a password, called `soul` here, and start that user's desktop and the server with `rdp/soul-rdp start`.
5. Connect to port 3388 with the app or any RDP client, as that user.

```
# on a Linux computer with KVM and Docker or Podman: a Hurd machine
git clone https://github.com/congzhangzh/soul-os && cd soul-os/hurd/start && ./run.sh debootstrap
ssh -i out/key -p 2226 root@127.0.0.1
# in the Hurd, when everything is built (step 2 and 3), as root, for the user "soul"
rdp/soul-rdp start
# on the Linux computer, and leave it open: port 3388 of the Hurd; then connect to 127.0.0.1:3388
ssh -i out/key -p 2226 -N -L 3388:127.0.0.1:3388 root@127.0.0.1
```

You get: the login with your password, the desktop, typing, a picture in AV1 or RemoteFX, and sound when PipeWire runs. Limits today: one user and one desktop, chosen beforehand, because the session manager does not run there yet; no H.264 or AV2, no files or USB; the picture is 1280x720, scaled to your screen. Use a machine that you can lose: its kernel has stopped once under heavy load, and a disk has hung once.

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
the reason: [`deps/deb.txt`](../deps/deb.txt) for Debian and Ubuntu,
[`deps/rpm.txt`](../deps/rpm.txt) for Fedora. `check-deps.sh` prints, for each
release, every listed package with the version the release has, and every
run-time dependency of the built packages with the version that would be
installed, each line starting with `ok` or `MISSING`. Run it first when
adding a release to [`distros.list`](../distros.list).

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
the Apache License 2.0: see [LICENSE](../LICENSE) and [NOTICE](../NOTICE).

The client combines FreeRDP (Apache-2.0), SDL3 and SDL3_ttf (zlib),
FreeType (FTL), OpenSSL (Apache-2.0), Opus and dav1d (BSD), zlib and
jansson (MIT-style). Their licence texts are in each archive under
`licenses/`.

HEVC is covered by patents. The Linux and Windows clients decode HEVC in software with FFmpeg (LGPL); everywhere else, HEVC uses your GPU's or operating system's codec. Commercial users should check their own HEVC licensing.

**The GPL host (Linux x86_64):** `freerdp-host-<version>-linux-x86_64-gpl.tar.xz` is the same server with x265 added, a second HEVC encoder that's used first when present. Because x265 is GPL, this archive as a whole is under GPL-3.0 (LICENSE.GPL-3.0 inside), and its source is in the same release (the `gpl-source-*` files). The normal host has no GPL code; take this one only if you want x265.
