<p align="center"><img src="docs/media/logo.png" width="96" alt=""></p>
<h1 align="center">rdp-release-kit</h1>
<p align="center"><b>You here, you in the cloud: one desktop.</b></p>

**English** · [日本語](README.ja.md) · [Français](README.fr.md) · [中文](README.zh.md)

📖 **[The manual](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.en.pdf)**: one booklet for users and administrators, with security and performance. Also in [中文](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.zh.pdf) · [日本語](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.ja.pdf) · [français](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.fr.pdf).

🧭 **[Solution 1: my home computer](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.en.pdf)**: reach your own computer at home from your laptop or phone, step by step. Also in [中文](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.zh.pdf) · [繁體中文](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.zh-Hant.pdf) · [日本語](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.ja.pdf) · [français](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.fr.pdf)

**Your own computers, within reach: one FreeRDP solution, from the server to the browser.** Free, open source, and made to work together:

- **The shadow server** runs on the computer you want to reach: Linux, Windows or Mac. It shows that computer's own desktop, with sound.
- **The session manager (sesman)** makes a Linux computer ready for everybody who uses it: one port, and each person lands in their own desktop. If you like, it starts one when nobody is logged in: GNOME, KDE Plasma, sway or [Soul](https://congzhangzh.github.io/freerdp-web/soul.html), our own.
- **The web page, [FreeRDP Web](https://congzhangzh.github.io/freerdp-web/),** is FreeRDP itself, running in your browser. Nothing to install where you sit. It can talk straight to our Linux server; for Windows and Mac it needs a small gateway.
- **The app, RDP Kit Client,** for Linux, Windows and Mac: your saved connections in one window.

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

## Start

You need only [uv](https://docs.astral.sh/uv/), a small program installer. It brings the right files for your system.

On the computer you want to reach:

```sh
uvx rdp-kit-server@latest install     # sets it up; `doctor` checks it, `uninstall` removes it
uvx rdp-kit-server@latest link        # a link for your browser
```

Where you sit, the app (or just open the link in your browser):

```sh
uvx rdp-kit-client@latest
```

As installed, the server listens only on its own computer, and you come in through SSH. Never put it on the internet. The manual shows the ways in, several users, updates and your own hub. On a Mac, a release can come without Mac files for a while, and `@latest` then finds nothing; `uv tool install --upgrade rdp-kit-server` and `uv tool install --upgrade rdp-kit-client` take the newest one that has them.

## Something else?

- **Which systems, which desktops:** [what runs where](docs/install.md#what-runs-where), the GNU/Hurd too.
- **A computer without internet, or the files themselves:** [the latest release](https://github.com/congzhangzh/rdp-release-kit/releases/latest), and [Installing by hand](docs/install.md).
- <a id="the-session-manager-runs-as-root"></a><a id="the-user-unit-your-own-desktop-no-root"></a>**Every detail of the servers:** [shadow server](docs/install.md#shadow-server-share-this-computers-own-screen), [session manager](docs/install.md#the-session-manager-runs-as-root), [without root](docs/install.md#the-user-unit-your-own-desktop-no-root).
- <a id="xrdp-packages"></a>**xrdp,** another way on Linux, with its own login screen: [xrdp packages](docs/install.md#xrdp-packages).
- **How it is built and tested:** [building, pins, tests](docs/build.md), [releases](docs/RELEASE.md), [what changed](CHANGELOG.md).
- **A question or a fault:** [issues](https://github.com/congzhangzh/rdp-release-kit/issues).

## Licences

The kit itself is under the Apache License 2.0: see [LICENSE](LICENSE) and [NOTICE](NOTICE). The parts it brings, HEVC's patents and the GPL build: [Licences](docs/install.md#licences).
