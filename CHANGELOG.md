# Changelog

What changed in the kit, and why: the sources it pins (FreeRDP, SDL, dav1d,
xrdp…), how they are built, and how the results are tested. Newest first,
one section per day. Each pre-release (`web-…`, `xrdp-preview-…`,
`pipewire-module-xrdp-…`, `demo-…`) names the kit commit it was built from;
the section of that day says what it holds. What every product is built
from right now, and what our own changes to a source fix:
["The pins at a glance"](docs/build.md#the-pins-at-a-glance).

Every change that alters what is built (a pin, a build option, a patch, a
toolchain) gets an entry here in the same commit.

## Next

- **Pins:** freerdp-web 20270102.4 (a solution book, part 1: my home computer).
- **20270102.4: the same FreeRDP; a solution book, part 1: my home computer.**
- **Pins:** freerdp-web 20270102.3 (the manual's cover shows its release).
- **The solution book:** one short booklet for each problem, built from `docs/manual/solution-*.tex` like the manual. The first part,
  *my home computer*, is in five languages; a release carries its five PDFs beside the manual's four, in `SHA256SUMS` and attested.
  The Traditional Chinese text is made from the Simplified one (`docs/manual/zh-Hant.sh`).
- **20270102.3: the same FreeRDP; the manual's cover shows its release.**
- **The manual's cover shows the release it comes with,** written like the release's tag, `v20270102.3`. Its number is set by hand in
  `docs/manual/version.tex`, and 20270102.1 and 20270102.2 went out without it: their covers still say 20270101.6.
- **20270102.2: a login with another picture size holds; the iPhone app runs several computers at once.**
- **20270102.1: KDE, sway and Soul say what became of the screens; the iPhone app has the round button, its panel and a keyboard button.**
- **20270101.7: a login works while a container of the same user runs a desktop.**
- **The demos' recorder:** `build/ci-ffmpeg.sh` takes BtbN's build of 2026-12-31 (FFmpeg n8.1.4 + 54), the last one of its month, which BtbN
  keeps; the one of 2026-12-03 was deleted.
- **Pins:** freerdp-web 20270101.6 (numbers can be found in the Japanese and Chinese manual).
- **20270101.6: the same FreeRDP; numbers can be found in the Japanese and Chinese manual.**
- **A search for a number finds it in the Japanese and Chinese manual.** LaTeX took their text for Latin, and for Latin the font swaps its
  digits for other shapes, which a PDF's text calls full-width: a search for 3388 found half of its places. `manual.sty` names the script and
  the language now, and `build.sh` fails when a full-width digit stands in a PDF's text. The pages look the same.
- **The manual's four booklets come with the release by themselves,** taken out of the release's own page, so they are in `SHA256SUMS` and
  attested. In 20270101.5 they were added afterwards, and their checksums are in `SHA256SUMS.manual`.
- **Pins:** freerdp-web 20270101.5 (the manual as one booklet for each language).
- **20270101.5: the same FreeRDP; the manual as one booklet for each language, and a short front page.**
- **The front page is short now,** in four languages: the manual, what it is, the clips, and the `uvx` commands. Everything else moved as it
  was: installing by hand, the servers in detail and the xrdp packages to `docs/install.md` (and `.zh`, `.ja`, `.fr`), building, pins and
  tests to `docs/build.md`. `build/pins-table.sh --readme` and `--check` take `docs/build.md`.
- **The manual's source** is in `docs/manual` (LaTeX; `build.sh` makes the four PDFs): one booklet for each language.
- **Pins:** freerdp-web 20270101.4 (one line behind SSH for FreeRDP's server, and the manual in the menu).
- **20270101.4: a web gateway for a browser behind SSH, and the session hub itself on Windows and the Mac.**
- **Pins:** RDP Kit Client 20270101.3, the connection window in the client downloads: your hub in the window.
- **The Linux server archive carries `bin/freerdp-web-gateway`** (`-DWITH_WEB_GATEWAY=ON`): a browser on another computer
  reaches the server with one SSH line, without websockify. The build checks that it is there, runs and needs only
  glibc 2.34; `test/linux-host/inside.sh` checks who it lets in. `rdp-kit-server install` runs it. It needs a FreeRDP
  pin that has the program. `test/freerdp-unit.sh` builds it and runs its tests too.
- **20270101.3: Windows and Mac computers behind the session hub, openSUSE, and small repairs.**
- **Pins:** RDP Kit Client 20270101.2, the connection window in the client downloads (the same window as 20270101.1).
- **A release waits for FreeRDP's own unit tests** (`freerdp-unit-tests`): they were green at GitHub in the round of 20270101.2.
- **Pins:** freerdp-web 20270101.2 (behind a gateway our server's port 3388 comes first, and xrdp's 3389 is the other choice).
- **20270101.2: the same FreeRDP; the app package, a manual, the systems table, all unit tests at GitHub.**
- **Pins:** RDP Kit Client 20270101.1, the connection window in the client downloads: HEVC 4:4:4 first where both computers can
  do it in hardware, and the session hub's commands for a Mac and Windows.
- **Pins:** freerdp-web 20270101.1 (the session hub is no longer for Linux apps only).
- **20270101.1: the session hub from a Mac and Windows, and with several users QUIC from the first connection after a logout.**
- **Pins:** freerdp-web 20261231.4 (your computers in the browser, through your own session hub).
- **20261231.4: your computers in the browser through your own hub, and HEVC stays sharp on a fast line.**
- **A new demo film: "By ID, through your own hub"** (`test/demo-groups/hub.sh`, `hub/`, `record.sh`): three containers, the
  released packages from PyPI: a hub, a computer that joins it, a laptop that reaches it by its nine-digit ID. The film counts
  only if the line typed at the laptop is saved in the file on that computer and no terminal shows an error.
- **The web page can reach your computers through your own session hub** (a preview, Linux hub). `rdp-kit-server hub invite web
  <the hub's address>` prints one link; the browser that opens it joins, sees your computers and connects by a click, and later
  visits need no link. The hub passes the session on sealed, as for the app. Needs UDP to the hub; a network without it: the
  desktop app. Tried in Chromium with a real desktop, in Firefox 153 without one; Safari not yet.
- **`hub-seal.js` and `hub-seal.wasm`** in the web client (`build/build-wasm-client.sh`): FreeRDP's own seal of the session hub for
  the page, with the client's OpenSSL. `test/web-hub`: the page through a hub, in Chrome, in the `wasm` job of a round.
- **20261231.3: the same FreeRDP; the downloaded app can keep a codec chosen in a session.**
- **Pins:** RDP Kit Client 20261231.2, the connection window in the client downloads: a codec chosen during a session can be
  kept for this computer, and the saved connections are written whole or not at all.
- **The films with an xrdp server start sooner** (`kit.yml`, `demo.yml`, `build/xrdp-same.sh`): when this round would build
  the same xrdp packages as the newest finished ones, they record with those at once; otherwise they wait, as before
  (`test/xrdp-same.sh`). GNOME's xrdp film opens the app grid itself: it was missing in 20261231.2.
- **Pins:** freerdp-web 20261231.2 (a server's link opens the form at once).
- **20261231.2: the codec, colour and depth can be changed in a running session.**
- **A faster round, with every check it had** (`kit.yml`, `demo.yml`, `windows-host.yml`, `test/linux-host/inside.sh`,
  `test/windows-host.ps1`): the round of 20261231.1 took 47 minutes for work that fills GitHub's 20 machines for 27.
  The films that show no xrdp start once their files are built (`demo-groups`), not after xrdp's packages; the Linux
  host's checks run in seven parts side by side, 7 to 9 minutes each (they were two lines of 21 and 25), the Windows
  host's checks apart from its videos; the optional ARM64 jobs take fewer machines at once; an apt mirror that trickles
  ends after 4 minutes. The names of all 460 checks were compared before and after: none is missing.
- **Pins:** freerdp-web 20261231.1 (a new look, a page for Soul, and the demo of a desktop that waits for you).
- **20261231.1: the same FreeRDP; the web page has a new look.**
- **Pins:** freerdp-web 20261230.1 (the demos open with Soul and Next leads through them; FreeRDP's own server first).
- **20261230.3: a logout of Soul ends the session; the app's one big screen stays one.**
- **20261230.2: the same FreeRDP; app and server package: an update's signature is checked on the computer itself.**
- **20261230.1: Linux app: the list of USB devices no longer opens them; Windows: a network adapter in use is never offered and a disk is written out first, the USB switch itself stays off there.**
- **Pins:** freerdp-web 20261229.1 (sound, microphone and each camera are switched during a session, from Devices on the toolbar; the microphone works again).
- **20261229.4: web page and Windows app: sound, microphone and cameras are switched during a session; Linux app: USB devices too; a server never shares another desktop's screen.**
- **20261229.3: hub: two computers talk straight to each other; Linux app: sound, microphone and cameras are switched during a session; Windows and Mac servers: QUIC, browsers connect directly; a camera named by the user that is not there is said again.**
- **20261229.2: hub: two computers talk straight to each other; Linux app: sound, microphone and cameras are switched during a session; Windows and Mac servers: QUIC, browsers connect directly.**
- **20261229.1: Linux server: a desktop nobody uses gives its picture's memory back, off by default; iPhone: the desktop floats over the other app and its sound goes on.**
- **20261228.2: Linux server: Soul and sway start beside the desktop you already have; each desktop has a shadow server of its own, named after it.**
- **20261228.1: Linux server: the session manager can start Soul, a small desktop, for a user who chooses it.**
- **20261227.2: Linux server with QUIC: a QUIC connection starts the desktop after a restart or a logout, after a good login only; the app says what to do when a new computer does not answer over QUIC only.**
- **20261227.1: a session hub of your own, a preview for Linux: reach a computer by an ID or a name; Linux server without QUIC and UDP: the desktop comes about 3 seconds sooner; the app's certificate question names the server.**
- **20261226.5: Linux server: GNOME that the session manager starts without a graphics card draws in one thread, against one cause of a crash; a key no longer types on and on while the line hangs, over TCP too.**
- **README: what the project is now stands first.** The shadow server, the session manager, the web page and the app, with one command each for the server and the app; xrdp after them. Three sentences that were no longer true are gone or right again (the session manager starts desktops of its own; our FreeRDP carries changes of our own). The same in Chinese, Japanese and French.
- **20261226.4: Linux server: a key no longer types on by itself while the line hangs, over QUIC.**
- **20261226.3: GNOME: no crash when the desktop hangs up while a key goes up, and the clients hear how the session ended; Linux app: back about a second after a change of the network.**
- **20261226.2: a login right after a logout waits for the old desktop's end; the pointer beside the black bars stays at the picture's edge.**
- **Pins:** freerdp-web 20261226.2 (a late Allow in the browser's question is enough: the page connects once more by itself).
- **A round is meant to be 5 to 7 minutes shorter** (a calculation from three measured rounds; not yet run). The page's login tests wait for the xrdp packages of Debian 13 only, which are a job of their own now (`xrdp-debian-13`); the Windows host is built from the start of the round, and only its tests wait for the web client (`windows-host-build`, `windows-host`); the longest recordings start first. No test was dropped or changed.
- **A release needs only Linux x86_64 to be green; Windows, macOS and Linux ARM64 are optional.** A job of theirs that has no machine 2 minutes after it was queued is no longer waited for, and a system whose build or test failed stays out of the release, which then waits for a person's go; the notes name it (`build/optional-systems.py`, [docs/RELEASE.md](docs/RELEASE.md)). Every ARM64 job is now a job of its own (`<job>-arm64`), with the same steps. The per-round `xrdp-…` pre-release holds the x86_64 packages only; the ARM64 ones are in the release.
- **20261226.1: a client counts the logins a server closes right after they succeed, and stops after 1 at a first connection, 3 for a lost session.**
- **Pins:** freerdp-web 20261226.1 (while the line is gone it says Reconnecting…, the log no longer covers the desktop, and a server that hangs up right after the login isn't asked again and again).
- **20261225.8: over QUIC the server waits until the client has read why the session ended; a client reads a reason that has already arrived before it takes the line for lost.**
- **Pins:** freerdp-web 20261225.8 (after a logout the page says so, forgets the password and doesn't connect again by itself).
- **20261225.7: the Linux app says when the connection is lost and comes back by itself; it asks about a certificate in a window of its own.**
- **20261225.6: after you log out of GNOME or KDE Plasma, the Linux app closes and stays closed.** Before, it could connect again by itself and open a new desktop. The web page can still miss a logout; this version doesn't repair that yet.
  - Not tested on GitHub in this version: the desktop app with a USB stick that can't be opened. The demo job for it (desktop-usb-unopenable) was red, because the machine had no USB stick to offer; the app was never started.
  - No Mac app: GitHub had no Mac free.
- **Pins:** freerdp-web 20261225.6 (the page says what we ship today and what is in the way, its demos stand in five groups, the tab keeps its right title, letters are no longer late beside a large picture).
- **20261225.5: GNOME keeps the mouse pointer after a reconnect, the Linux app says when it could not show its certificate question, a browser tab keeps its title while the screen is measured.**
- **20261225.4: the app keeps the window that says why a connection ended, a stop ends the wait for a silent QUIC server at once, a declined certificate is not asked about again.**
- **20261225.3: the session manager says within seconds that a server failed to start, the certificate and its key are made and used only as a pair, a covered window on X11 is drawn again.**
- **Pins:** freerdp-web 20261225.3 (what you copied last stays; a part of the page that doesn't load is said).
- **20261225.2: the round button builds for Windows too: two names that Windows reserves.**
- **20261225.1: Linux app: a round button with a panel in place of the bar at the top, the whole picture after leaving full screen, sound in time after a pause; KDE Plasma: input through libei, the screens wake at a login, clicks right after a scale change.**
- **Linux server on KDE Plasma: the mouse and keyboard go through libei**, KWin's own interface for a remote desktop, as on GNOME, instead of `fake_input`. The kit already links libei into the server. From KDE's protocol files `dpms.xml` (LGPL-2.1-or-later, the same package) replaces `fake-input.xml`: the server uses it to switch the screens on at a login. `NOTICE`, `build/lgpl-sources.sh` and KDE's test say so.
- **20261224.5: KDE Plasma unlocks with the RDP login; a locked desktop stays locked when the app reconnects by itself; GNOME comes back at once after a lock; seven safety repairs from the FreeRDP project for the app.**
- **20261224.3: a repair for QUIC on the Linux server; on GNOME no more magenta block, and the mouse pointer stays where it is when somebody connects.**
- **AV1 from a server without a graphics card: no magenta block any more.** Right after connecting, a small magenta block could stay over the button at the top left of a GNOME desktop. AV1 with full (4:4:4) and with normal colour (4:2:0) alike; AV1 encoded on a graphics card doesn't use this library.
  - `build/patches/aom/0002-Extend-IntraBC-frame-borders-with-2-threads.patch`: libaom's own repair (3ca3bea9a39b, 2026-10-12), in no release yet; drop it when the pinned libaom contains it. In 40 recorded connections the block came 12 times before and never with it, at the same size. In a made picture of moving text, through the encoder alone, it also ends wrong pixels where text comes in over the edge; nobody has seen that in a real session.
- **Pins:** FreeRDP 20261224.3 for the apps and the three servers (20261224.2 + 3).
- **Pins:** FreeRDP 20261224.5 for the apps and the three servers (20261224.3 + 12).
- **Pins:** FreeRDP 20261225.1 for the apps and the three servers (20261224.5 + 16).
- **Pins:** FreeRDP 20261225.2 for the apps and the three servers (20261225.1 + 1).
- **Pins:** FreeRDP 20261225.3 for the apps and the three servers (20261225.2 + 5).
- **Pins:** FreeRDP 20261225.4 for the apps and the three servers (20261225.3 + 5).
- **Pins:** FreeRDP 20261225.5 for the apps and the three servers (20261225.4 + 3).
- **Pins:** FreeRDP 20261225.6 for the apps and the three servers (20261225.5 + 4).
- **Pins:** FreeRDP 20261225.7 for the apps and the three servers (20261225.6 + 26).
- **Pins:** FreeRDP 20261225.8 for the apps and the three servers (20261225.7 + 2).
- **Pins:** FreeRDP 20261226.1 for the apps and the three servers (20261225.8 + 6).
- **Pins:** FreeRDP 20261226.2 for the apps and the three servers (20261226.1 + 7).
- **Pins:** FreeRDP 20261226.3 for the apps and the three servers (20261226.2 + 7).
- **Pins:** FreeRDP 20261226.4 for the apps and the three servers (20261226.3 + 2).
- **Pins:** FreeRDP 20261226.5 for the apps and the three servers (20261226.4 + 2).
- **Pins:** FreeRDP 20261227.1 for the apps and the three servers (20261226.5 + 15).
- **Pins:** FreeRDP 20261227.2 for the apps and the three servers (20261227.1 + 15).
- **Pins:** FreeRDP 20261228.1 for the apps and the three servers (20261227.2 + 1).
- **Pins:** FreeRDP 20261228.2 for the apps and the three servers (20261228.1 + 2).
- **Pins:** FreeRDP 20261229.1 for the apps and the three servers (20261228.2 + 4).
- **Pins:** FreeRDP 20261229.2 for the apps and the three servers (20261229.1 + 16).
- **Pins:** FreeRDP 20261229.3 for the apps and the three servers (20261229.2 + 1).
- **Pins:** FreeRDP 20261229.4 for the apps and the three servers (20261229.3 + 16).
- **Pins:** FreeRDP 20261230.1 for the apps and the three servers (20261229.4 + 5).
- **Pins:** FreeRDP 20261230.2 for the apps and the three servers (20261230.1 + 0).
- **Pins:** FreeRDP 20261230.3 for the apps and the three servers (20261230.2 + 2).
- **Pins:** FreeRDP 20261231.1 for the apps and the three servers (20261230.3 + 0).
- **Pins:** FreeRDP 20261231.2 for the apps and the three servers (20261231.1 + 8).
- **Pins:** FreeRDP 20261231.3 for the apps and the three servers (20261231.2 + 0).
- **Pins:** FreeRDP 20261231.4 for the apps and the three servers (20261231.3 + 11).
- **Pins:** FreeRDP 20270101.1 for the apps and the three servers (20261231.4 + 7).
- **Pins:** FreeRDP 20270101.2 for the apps and the three servers (20270101.1 + 0).
- **Pins:** FreeRDP 20270101.3 for the apps and the three servers (20270101.2 + 11).
- **Pins:** FreeRDP 20270101.4 for the apps and the three servers (20270101.3 + 7).
- **Pins:** FreeRDP 20270101.5 for the apps and the three servers (20270101.4 + 0).
- **Pins:** FreeRDP 20270101.6 for the apps and the three servers (20270101.5 + 0).
- **Pins:** FreeRDP 20270101.7 for the apps and the three servers (20270101.6 + 1).
- **Pins:** FreeRDP 20270102.1 for the apps and the three servers (20270101.7 + 2).
- **Pins:** FreeRDP 20270102.2 for the apps and the three servers (20270102.1 + 2).
- **Pins:** FreeRDP 20270102.3 for the apps and the three servers (20270102.2 + 0).
- **Pins:** FreeRDP 20270102.4 for the apps and the three servers (20270102.3 + 0).

## 2026-12-24

### 20261224.2

- **Shared folders: deleting no longer takes files it shouldn't. Please update the app on every computer you share folders from, and the server on Linux.**
  - *Full folders.* `rmdir` in the session on a shared folder that isn't empty is now refused, as on an ordinary disk. Before, it deleted what was in the folder, on your own computer, and Git did this by itself.
  - *Links.* `rm -r` in the session no longer deletes the files behind a link to another folder. For now the session can't delete a file through such a link ("Permission denied"), and can't remove the link itself or the folder that holds it either; do that on your own computer. Opening, saving and renaming through a link work as before.
  - *Why both.* The repair for links is in the app. With an old app they are not protected, even if the server is new.
  - *Known.* A shared folder can look empty and still say "Directory not empty", when it holds a link whose target is gone. Earlier releases do it too. Delete that folder on your own computer.
  - *Known, Windows app.* On a shared folder a file that was just renamed can't be opened for a moment, so making a Git repository there can fail now and then with "Permission denied". Run the command again. No file is lost. Earlier releases do it too.
- **On a GNOME desktop a key or mouse button no longer stays pressed after you let go of it. Please update the server on Linux.**
  - *GNOME: a stuck key or mouse button.* When you clicked or let go of a key in the moment the desktop's virtual mouse or keyboard was being replaced, it could stay pressed on the desktop, and connecting again didn't help; only a restart of the server did. It could happen in everyday use. Now it comes up by itself: in the last test nothing stayed pressed in 24 of 24 tries, and none of 60 ordinary clicks and 60 letters was lost. When we forced that moment, the release before held it 12 of 12 times.
  - *New: when another device connects to the same desktop,* a second person's or your own phone, a key or mouse button that is being held at that moment is let go, a drag too. Press it again. This is what makes connecting again always help.
  - *Known, GNOME: a small magenta block.* In some connections, 2 of 20 in our last test, a small block in the top left corner of the picture turns magenta and can stay for the whole connection; words in it stay readable. It appears when something small in that corner changes right after connecting, so connect again: most connections don't have it. It happens with AV1 encoded without a graphics card, and earlier releases do it too, at least since 20261222.1. The repair is being tested.
  - *Tested on GNOME.* KDE Plasma, sway and X11 were not tried for this; if a key or button sticks there, please tell us.
  - *How to update.* The app: `uvx rdp-kit-client@latest`; if you installed it, `uv tool install rdp-kit-client@latest`. The server: `uvx rdp-kit-server@latest install`; it keeps your settings, and `uvx rdp-kit-server rollback` brings the version before it back.
  - *If you can't update yet:* restart the desktop server with `uvx rdp-kit-server restart` when it happens. Your programs keep running; the connection drops for a few seconds.
  - *Everything else* is as in 20261224.1, with its security repairs. If you haven't installed that one, this release brings both.
  - *What changes:* the server for Linux and the apps for Linux and Windows. Built anew without a change: the web page and the server for Windows.
  - *No Mac files.* GitHub had no Mac free, so this release is for Linux and Windows; they come later. Until then on a Mac connect only over SSH, a VPN or a network you trust.
- **Pins:** FreeRDP 20261224.2 for the apps and the three servers (20261224.1 + 6).

### 20261224.1

- **Security: please update the app and the server. On a network you don't trust, somebody between you and the server could read your password.**
  - *The app.* Somebody in between could make the app connect without modern encryption and read your password, without any question on your screen. Now the app refuses and says why. Earlier releases are affected; connections over SSH or a private network (VPN) are not. We know of nobody who used it. **If you connected over a network you don't trust, change that password.** If you can't update yet, add `/sec:rdp:off` to the connection's extra arguments (tried with the Linux app, and with the Windows app in Wine). No Mac files yet: on a Mac connect only over SSH, a VPN or a network you trust until they are here.
  - *Web page, reload it if it is open.* It refuses such a connection too. Before, a server without modern encryption could read your password there too, without any question, and so could somebody on the network between the page's gateway and the server. **If your gateway reaches the server over a network you don't trust, or you used the installed web app's *Direct TCP* on such a network, change that password.** If you serve the page from a copy of your own, as the installed app with *Direct TCP* needs it, replace its files with this release's freerdp-web zip, then clear the browser's cache for that address and reload the page, or start the app again. The options in a link to the page can now only set things such as picture, sound and size; before, they could also switch safety off, for example the certificate question. A link still chooses the server, and a server's ready link brings its certificate along, so no question comes for a new host: open such links only from somebody you trust, and look at the address before you type your password. What you type into "Extra options" yourself still counts.
  - *Web page, the Log.* When the page let go of a key for you, the Log could name that key, also a single letter of something you typed. Now it never names a character key. If you shared a Log from the page, check its lines with "let go on the remote side".
  - *Servers without modern encryption are refused now, Ubuntu 24.04's own xrdp too.* As Ubuntu 24.04 installs it, xrdp can't read its own key and offers only the old encryption. Run `sudo usermod -aG ssl-cert xrdp` and `sudo systemctl restart xrdp` on that computer; then the app connects without any option. The xrdp of Debian 13, Ubuntu 26.04, Fedora 44 and AlmaLinux 9 connects with modern encryption as it is. A very old server that knows nothing better: only if you know it and trust the network, add `/sec:rdp` to the connection's extra arguments.
  - *The servers.* This release takes over safety repairs from the FreeRDP project for the servers on Linux (KDE too) and Windows. Most concern the part of the connection before the login. They are a precaution: we know of nobody who used such a fault, and some can't be reached in a server as we install it.
  - *Update first* if you start the downloaded server program, or install its Windows service, by hand without `/bind-address`: it listens on every address of the computer. A server installed with `uvx rdp-kit-server` listens only on the computer itself unless you chose another address.
  - *Windows app: shared folders.* We closed a gap in the check that keeps a server inside the folder you share.
  - *How to update.* The app: `uvx rdp-kit-client@latest`; if you installed it, `uv tool install rdp-kit-client@latest`. Without `@latest` an installed app stays at its old version. The server: `uvx rdp-kit-server@latest install`; it keeps your settings, and `uvx rdp-kit-server rollback` brings the version before it back on Linux and Windows. Downloaded files: take the new ones from this page. The app in them refuses unsafe servers too, but its connection window is an older one: it shows only a short message, "No safe encryption with this server". The app from `uvx` also shows what to do.
- **Also in this release:**
  - *Windows server: reconnecting.* The connection could drop once when you reconnected, and came back by itself after 1 to 5 s. Now it stays: 50 of 50 times in Wine; without the repair 17 of 35 dropped.
  - *Windows server: copying from your computer.* Since 20261110.1, the first Windows server with a clipboard, nothing you copied in our app, neither text nor files, reached the Windows desktop. Now text does. With our Linux app, files do too when you start the server program yourself.
  - *Windows server as a service: no files for now.* When the server runs as a Windows service, as `uvx rdp-kit-server` installs it, copying files is switched off in both directions, for safety. This also takes away copying files from the Windows desktop to the Linux app. It comes back in a later release.
  - *Windows server: temp folder.* With an unusually long path of the temp folder, the Windows server could delete a file there. Repaired.
  - *Desktop app from `uvx`: closing at its start.* The app could close right at its start. It was rare, and earlier releases did it too. Repaired.
  - *Web page, dropping files.* When the session can't take a file you drop on it, or you drop a link or text beside a field, Chrome could open it in a new tab instead of handing it to the session. Now nothing opens, and for a file the page says why it wasn't copied.
  - *Known, web page:* an older copy can still replace a newer one, and a large picture can now and then stop typing, as in the notes of 20261223.1. The repair is being tested.
  - *Linux: updating the server.* On KDE Plasma or sway with the session manager, and on GNOME with the desktop's own server, `install` said "already installed" and asked you to uninstall first, which lost your settings. Now it updates and keeps them.
  - ***Known, shared folders on our Linux server: files can be lost.*** `rmdir` in the session on a shared folder that isn't empty deletes what is in it, on your own computer, instead of refusing. Git does this by itself, for example at a `git checkout`, and files Git doesn't know are gone too. `rm -r` also follows a link to another folder and deletes the files there, even outside the shared folder, without a message. Earlier releases do both as well. Until the next release, don't use Git or `rmdir` inside a shared folder, don't delete folders there that contain links, and share only what you have a copy of. The repair is on its way.
  - *Known, GNOME: a small magenta block.* In some connections, 2 of 20 in our last test, a small block in the top left corner of the picture turns magenta and can stay for the whole connection; words in it stay readable. It appears when something small in that corner changes right after connecting, so connect again: most connections don't have it. It happens with AV1 encoded without a graphics card, and earlier releases do it too, at least since 20261222.1. The repair is being tested.
  - *Known, GNOME: a stuck key or mouse button.* Rarely, a key or mouse button can stay pressed on the desktop after you let go of it, and connecting again doesn't help. Restart the desktop server to free it: `uvx rdp-kit-server restart`. A repair is being tested for the next release.
  - *Known, Windows app: files.* It copies text and pictures between your computer and the session, but no files yet. The Linux app copies files.
  - *Known from the last release.* The other points named as "Known" in the notes of 20261223.1 and 20261223.2 are the same in this release.
  - *No Mac files.* GitHub had no Mac free, so this release is for Linux and Windows; they come later.
- **Pins:** FreeRDP 20261224.1 for the apps and the three servers (20261223.2 + 43), freerdp-web 20261224.1.

## 2026-12-23

### 20261223.2

- **On KDE Plasma the picture is there as soon as you connect; in the Linux app the window keeps the size you give it, and the sound catches up after a network hiccup. Update the server for KDE, and the app for the window and the sound.**
  - *KDE Plasma, black picture.* When nothing moved on the desktop, a connection could show a black picture, or one of two monitors was black, until something on the screen changed. Now the picture is there: 40 of 40 times with an Intel graphics card and 40 of 40 times on desktops started by the session manager. The last release was black in 10 of 12 and in 4 of 10.
  - *The window keeps its size.* When you tiled the window to half the screen, stretched it or dragged its corner, it could jump back to its first size, also after a reconnect. Now it stays. Tested with the Linux app on X11, openbox, GNOME and KDE, and with the Windows app in Wine, not on a real Windows computer. Nobody has tried the Mac app.
  - *Linux app, sound after a network hiccup.* When the line stood still for a moment, the sound stayed behind the picture until you connected again. Now it catches up by itself within about 3 s, and several hiccups don't add up. After a cut of 15 s it was 0.2 s behind the picture, after three cuts of 3 to 5 s in one session too; without the repair it stayed about 16 s and about 4 s behind. The sound that was held up during the cut is skipped, a short message tone too. Tested once each on PulseAudio and PipeWire, without a real sound card.
  - *Known, Linux app: gaps in the sound while a large picture comes.* While a large picture crosses a slow line, the sound has gaps, up to about 8 s in our test (1.2 MB at 500 kbit/s). Afterwards it is in time again; without the repair it stayed 9 to 22 s behind.
  - *Linux app, sound output that fell asleep (PulseAudio).* When the computer's sound output slept for a while during a session, the sound came back 9 to 12 s late and stayed so. Now it is back to where it was before within about 1.4 s.
  - *Known, Linux app: late sound from the start.* With PulseAudio the sound can be about 1.4 s behind the picture from the beginning, when the computer's sound output was asleep as you connected, and it can stay so for the whole session. The last release does it too. The repair comes later.
  - *Known, KDE Plasma, sharing your own session.* The fix for clicks that land beside the pointer after you change a monitor's scale is not in this release yet, although the last notes said so. Restart the server after changing the scale.
  - *Known, desktop app: it can close right at its start.* This is rare; start it again. Earlier releases do it too. The repair comes later.
  - *No Mac files.* (Added after the release.) GitHub had no Mac free, so this release is for Linux and Windows; on a Mac `uvx` keeps bringing 20261223.1.
  - *Known from the last release.* The other points named as "Known" in the notes of 20261223.1 are the same in this release.
- **Releases without Mac files:** when GitHub has no Mac to build or sign them, a release goes out without them and says so; a Mac job that ran and failed still stops it.
- **Pins:** FreeRDP 20261223.2 for the apps and the three servers (20261223.1 + 6).

### 20261223.1

- **A large picture no longer stops your typing for long, in the Linux app and on the web page; a shared USB device belongs to one session at a time; connections over QUIC come back sooner. Update the server as well as the app.**
  - *USB, please update the server.* When a connection broke and the app came back, a shared USB stick could be plugged in on the server while the old session still had it, and Linux could carry on with the old disk over the new connection. Now a device belongs to one session at a time. After a break it comes back once the old session has let it go: about 11 s over TCP and about 30 s over QUIC in our tests.
  - *Known, USB.* Two computers connected at once, each with a stick of the same model: the second one is refused after 60 s, because the server can't tell them apart. A file being written when the connection breaks stays incomplete, as before.
  - *Typing during a paste (Linux app).* While a large picture was on its way over a slow line, the app stood still until it had arrived or was given up. Now typing goes on meanwhile. With a 1.2 MB picture at 500 kbit/s the longest pause was 0.34 s in 6 of 7 pastes and 4.0 s in one. That one probably has the cause named below under "very weak Wi-Fi"; we have no record that shows it for that run. No letter was lost. The last release stood still for about 9 s each time and never delivered the picture on the same line.
  - *Web page: typing after a large picture.* When you copied a large picture in the session over a slow line, the page sent it back to the session and your keys waited behind it, for half a minute and longer; a key could also repeat by itself, sometimes hundreds of times. Now typing goes on: in our test with three pictures of 1.2 MB at 500 kbit/s the longest pause afterwards was 0.32 s, or 0.53 s with a server of the last release, and no key repeated. If the page is open while you update, reload it.
  - *Known, web page: an older copy can replace a newer one.* (Added after the release.) You copy something in the session, switch to another tab or program before it has arrived, and copy something else there. When you come back to the page, it can put the session's older copy over yours without a word, and yours is gone from your computer. This is so for text and pictures; we showed it in Chrome by forcing the moment and don't know how often it happens. The slower the line, the likelier. After a copy in the session, stay on the page for a moment; a picture of 1.2 MB at 500 kbit/s needs about 40 s. If you copied something elsewhere in the meantime, copy it again after you have been back on the page. For a second or two after a copy, a paste in the session can also give the older one. Earlier pages do it too. The repair is being tested.
  - *Known, web page: a large picture can still stop typing.* (Added after the release.) On a slow line the page can now and then still send a picture that you copied in the session back to it. Your keys then wait, and a key can repeat by itself; none is lost. We saw it with 1 picture of 15 at 500 kbit/s, with a pause of 7.6 s. Earlier pages did it with every such picture. After you copy a large picture on a slow line, wait two minutes before you press Backspace, Delete or Enter. That fits a picture of 1.2 MB at 500 kbit/s; a larger picture or a slower line needs longer, and another copy starts the wait again. The repair comes later.
  - *Known, web page.* You copy a picture in the session, then files in the session, then that same picture on your own computer: it may not be sent to the session. Copy something else on your computer and paste it in the session first, then copy the picture again.
  - *Clipboard managers.* A copied picture crosses the line once, also when a clipboard manager such as CopyQ asks for it in two forms: 0.9 MB at 500 kbit/s arrived after 14 to 16 s while typing went on (one round each on X11 and Wayland; before: 15.5 s, with typing standing still all that time).
  - *Mac app.* A picture that takes longer than 9 s to arrive can be pasted afterwards, without copying it again.
  - *PNG pictures* with 16 bits per colour can be pasted (tested on the pictures alone, not in a session).
  - *QUIC, another network address.* When the app's address changes, for example because a router gives it another port, the session goes on. Before, it stood still for 30 to 40 s and connected again.
  - *QUIC, a server that ended.* When the server or its session manager crashes or restarts, the picture is back after 1 to 10 s in the desktop app and 7 to 18 s in the browser, one run each. The last release's desktop app needed about 40 s. A user whose desktop the server doesn't start in advance comes back over TCP and uses QUIC again from the next connection.
  - *QUIC, after sleep.* When the computer was asleep for longer than 30 s, the app connects again at once instead of after half a minute to more than two minutes, also with a USB device shared. Tested by holding the Linux app still for 40 s: back after 0.3 s in 21 of 21 rounds, the last release after 30 s or 135 s. Nobody has tried a real laptop yet.
  - *USB, closing a session.* The app no longer hangs when a USB device is unplugged while it closes a session.
  - *`/auto-reconnect-max-retries:0`* means unlimited in the app's window too. Before, it gave up at the first lost connection.
  - *Installing the server on Linux.* `install --enable-quic` is enough for a browser to be the first to connect: it turns UDP on with it (unless you chose `--disable-udp`) and ends with the ready link. If you have no desktop running, it says so. An update alone changes no setting. If you already use QUIC from an earlier release, run `install --enable-udp` once, so that the first connection after a server start uses QUIC too.
  - *Updating or restarting the server on Linux* no longer leaves browsers without a server for ten seconds, and the server starts again even if the update is interrupted. Uninstalling removes its last folder.
  - *Corrected words.* The installer said that a plain install lets you connect before anyone logs in. That needs `install --mode headless`; it now says so.
  - *Known, very weak Wi-Fi.* When a large picture fills the line for more than 3 s, typing over QUIC can stand still for a few seconds, in the app and on the web page: up to 5.8 s on our test line, 6.5 s when we provoked it. Most likely your computer asks for its neighbour's network address then, and the question waits behind the picture. Then all letters arrive, none is lost. We haven't seen it on a real Wi-Fi, and a slow internet line behind a good router shouldn't do it. The last release makes the same pause when we provoke it.
  - *Known, coming back after a long cut.* When the network was away for more than about 15 s, the app can need up to about 16 s after it returns, because it tries again only every 15 s by then. The last release waits the same way.
  - *Known, no word at first when the connection is lost.* The picture just stands still. The desktop app says nothing during a cut of 15 s; in one of two minutes its message came after 41 s. The web page says "Reconnecting…" about 7 to 11 s after the cut, in one long cut after 21 s. In a short cut the last release does the same.
  - *Known, after coming back.* GNOME's overview can be open; close it with Escape before you type. The last release does it too. On the web page the Log can cover the lower part of the picture; close it with a click on its title. The last release does it too.
  - *Known, Linux app: sound falls behind.* When the line stands still for a moment, the sound stays behind the picture by that time until you connect again: 13 s after a 15 s cut in our test with the last release. A large picture pasted over a slow line does it too, about 9 s in our test, and you meet that more easily now that such a paste succeeds. Disconnect and connect again to bring the sound back in step. The repair comes with the next release.
  - *Known, Linux app: the window can jump back to its first size.* When the window's size changes in one step, as when you tile it to half the screen or stretch it to the screen's full height, the window and the desktop can go back to the first size at once, so that it looks as if nothing happened. We saw it with the last release on X11, GNOME and KDE. Dragging the window's corner mostly works, but now and then the window ends at the first size (seen on KDE, 2 of 10 times, on GNOME and with the openbox window manager), and it can flicker between the two sizes while you drag (GNOME, openbox). After a reconnect it went back to the first size too (one try, X11). Full screen (Alt+Shift+Enter) works. Windows and Mac are not tested, but from reading the code it can happen there too.
  - *Known, a small block in a wrong colour.* In some connections a small magenta block stays in the top left corner until that part of the screen is drawn again: 1 of 10 in our test with the last release, 1 or 2 of 10 with this one. We have seen it with AV1 4:4:4 encoded without a graphics card; the cause isn't known yet.
  - *Known, web page.* If a part of the page doesn't load on your first visit, the Connect button can stay without effect and without a message. Reloading the page usually helps. The last page does it too.
  - *Known, desktop app: it can close right at its start.* This is rare; start it again. Earlier releases do it too. The repair comes later.
  - *Known, KDE Plasma, sharing your own session.* If you change a monitor's scale while the server runs, clicks land beside the pointer. A server started with the scale already set clicks right, so restart the server after changing the scale. The fix comes with a later release.
  - *Known, KDE Plasma, black picture.* When nothing moves on the desktop and you move the mouse while you connect, the first connection after a server start usually shows a black picture, or one of two monitors is black, until something on the screen changes. With the last release it happened at 12 of 12 first connections in our test, and at 4 of 12 when connecting again (one and two monitors, no graphics card). With an Intel graphics card it was 10 of 12 connections, and on desktops started by the session manager 4 of 10. It could last more than a minute. Opening a window brought the picture back; moving the mouse alone did not always. This release does it too. The repair comes with the next release.
- **The web page 20261223.2:** a picture copied in the session is no longer sent back to it, the first visit loads the client every time, and a server whose certificate is not the pinned one is named with both
  fingerprints again.
- **Pins:** FreeRDP 20261223.1 for the apps and the three servers (20261222.1 + 25), freerdp-web 20261223.2.
- **The page's demos stand in five groups, sorted by a visitor's question.** `build/demo-show.json` is the only place for groups, order and names (four
  languages); `build/site.sh` puts them into the site's `demo.json` as `groups`. A clip missing in one round turns grey on the page, "not recorded yet",
  and never stops a release; an unknown address fails in the `scripts` job (`test/demo-show.sh`). `test/demo-groups/groups.json` keeps only what the
  recorder needs.
- **Every demo says when and with which FreeRDP it was recorded** (`recorded.date`, `recorded.version` in `demo.json`); the stray comma in `recorded.host` is gone.
- **CI takes Docker Hub's base images from mirrors first** (`build/ci-mirror.sh`): Docker Hub limits anonymous pulls per address, GitHub's runners share
  theirs, and a demo of 2026-12-22 failed on it before our code ran.

## 2026-12-22

- **FreeRDP release-20261222.1: QUIC comes back after the session manager restarts.**
  - *Linux server with the session manager.* When only the session manager restarted, the desktop's server never took QUIC again: every client went over
    TCP until that server ended too. Now the next connection brings QUIC back: 3 of 3 restarts on GNOME, 10 of 10 in a new unit test (before: none).
  - *Web clients* are told of QUIC only while the server really serves it.
  - *Known.* A client connected over QUIC at the moment of the restart notices after 30 s; with automatic reconnect it comes back by itself, over QUIC.
- **The archive of pruned pre-releases** is packed without the name of the account that runs the script.

## 2026-12-18

- **FreeRDP release-20261218.4: the server fix of 20261218.1 is really in the servers now; sound on Windows no longer stays late; a new copy no longer waits behind a large picture.**
  - *Correction.* The servers in kit 20261218.1 were still FreeRDP 20261217.1: only the apps had the new version. "A large copied picture no longer hangs
    the server" and "the session manager writes why a connection ended" are true from this release on. Update the server.
  - *Sound in the Windows app.* After the network stood still for a moment, the sound stayed behind by that moment until the session ended. Now the app
    skips what piled up: in our test 2.8 to 5.3 s behind became about 0.2 s.
  - *Clipboard.* A new copy on the server ends a large picture that is still on its way: at 500 kbit/s the new copy arrives in 2 to 4 s (before: not within
    2 minutes), and the waiting paste gets nothing instead of a part. It needs this release on both sides; with an older app the picture goes through first, as before.
  - *A copied picture beside a video.* The picture gets a fair share of the link while the desktop moves, also when the browser itself is slow: a 1.7 MB picture
    copied on the server arrived in 2.3 to 4.5 s beside a video (five runs on GitHub's machines), and at 500 kbit/s no key was lost meanwhile.
  - *iPhone app (sources only, not in the downloads).* Text copied on the phone reaches the server.
  - *Installing the server on a Mac* waits up to 15 s for the old server to end, instead of stopping with "something else listens on port".
  - *A check for this.* A round now stops when the FreeRDP versions of the apps and the servers are not the ones the notes name, and a release when a server
    archive was not built from its pinned commit.
- **Passed on Linux, to be tried by hand later:** the Windows sound by ear on a real PC; copying from a Windows program to the server.

- **FreeRDP release-20261218.1: a large copied picture no longer hangs the server; the Windows app no longer freezes or ends over the clipboard.**
  - *Correction:* the server fix is not in this release, only the app's; it comes with the next one.
  - *The server.* A picture copied on the server is now offered to the app and sent only when you paste it, in pieces that leave room for the
    picture of the desktop and your keys. Before, a large picture (17 MB in our test) filled the link: on a slow link keys were lost and the session
    stopped answering. At 500 kbit/s: 0 of 201 keys lost (before 162), and a new connection works while a picture is on its way.
  - *The app.* A clipboard that fails, or an answer that comes too late, no longer ends the session. On Windows a copied picture is fetched when you
    paste it, on a thread of its own, so the window never stands still while it arrives.
  - *The session manager* writes in its log why a connection ended.
- **Known limits.** Update the app together with the server: with an older app and a slow link, a large copied picture may not arrive. On a very slow link,
  after you paste a large picture, newer copies from the server arrive only once it is through (17 MB at 500 kbit/s with a moving desktop: more than
  30 minutes). Paste a picture copied on the server before you end the session. Copying from a Windows program to the server has not yet been tried on a
  real Windows PC with this build.

## 2026-12-17

- **FreeRDP release-20261217.1, rdp-kit-client 20261217.1, rdp-kit-server 20261217.1, libavm 20261217.1: you choose what happens to the server's screens; a second device no
  longer changes them; AV2 decoding needs less memory.**
  - *Screens on the server.* Each connection can say what happens to the session's screens: Auto, Make new screens, or Keep the server's
    (`/screens-on-server:auto|make|keep`). When the server did something else, the app says
    what and why in one sentence. Make new screens removes the session's extra screens; their windows move to the ones that stay.
  - *Several devices.* With virtual screens on GNOME, the screens belong to the device that made them. A phone that joins no longer makes your desktop the
    phone's size or moves your windows. Once the first device has left, or has been silent for 10 s, the next one may make its own. A view-only connection
    never changes them.
  - *Ticked screens.* The setting Server's screens is now called Screens to show. When the server can't show only the screens you ticked, the app says so; to
    look at one, clear the ticks and use Screens in the session's top bar.
  - *AV2.* The decoder needs about 30 % less memory for a 4:4:4 stream with several threads (in our test on Linux 924 MiB instead of 1,314), and is no slower.
  - *Connecting.* The window no longer stands still right after connecting while the video decoders are checked (2.2 s on one Windows PC), and a connection no
    longer keeps idle H.264 decoders open, which held a graphics device and its threads.
  - *Copying files from the server on macOS.* Files are fetched in pieces the link can carry: below about 117 KB/s, copies of larger files used to fail. (Not yet tried on
    a real Mac or a real slow link.)
  - *rdp-kit-server.* status, update and restart count the clients connected over QUIC too (Linux, your own user), so a restart no longer
    thinks that nobody is connected.
- **Known limits.** The sentence about the screens needs the new server; an older one is named as too old or unknown. KDE and wlroots keep their own rules and don't
  answer yet. The app's window grows by about three lines of text while a session runs. The connection window inside the
  client archives is still 20261212.1, without the new settings: they come with rdp-kit-client from PyPI (`/screens-on-server` works in both).

## 2026-12-16

- **FreeRDP release-20261216.1, rdp-kit-client with Screens: look at one of the server's screens; memory, restarts and
  HEVC size changes fixed.**
  - *Screens.* The client's top bar has Screens: all of the server's screens, or only one, fitted to the window
    (`/sdl-screen:all|<n>`). It is your own view: the server and everyone else connected keep theirs. With several monitors
    each can show another screen. rdp-kit-client keeps the last pick per connection.
  - *HEVC after a size change.* Changing the screen size during a session with the default 10-bit HEVC no longer leaves a
    white picture (before: every time, 6 of 6 runs; now right after every change).
  - *The server.* A session's HEVC encoder ends with the session, and its freed memory goes back to the system. SIGTERM ends
    the server cleanly within 3 s. Two clients leaving at once no longer abort it. Input comes back after GNOME closes
    its input connection. On a slow link the first detailed picture no longer goes out too big. (Not yet tried on a
    real slow link.)
  - *Reconnect.* After a server restart the client tries again after 1 s, not 15.
  - *QUIC.* Auto waits for a host that does not answer QUIC only once, not at every reconnect.
  - *Several monitors.* With /multimon the first click on another monitor counts, at its place (before, it was lost or landed
    on the first monitor).
  - *The mouse pointer.* With the picture scaled and bars beside it, the pointer is drawn exactly where it clicks. With
    /sdl-view:actual in a window smaller than the session, the session no longer ends when the pointer changes.
  - *Words.* /gfx says which codec the build lacks; a codec the server can't send ends the session once, with the reason; the
    client says once that the connection is slow.

## 2026-12-13

- **FreeRDP release-20261213.3: no frozen client after a QUIC drop; a fresh picture when a decoder falls back.** When a
  QUIC session ends, its connection now closes, so the client reconnects at once instead of waiting on a dead
  connection; a write no longer erases a read's "try again" (the "error 11" that ended sessions). A client whose
  hardware decoder fails mid-stream asks for a fresh picture, and the server sends one. A slow browser no longer pulls
  a fast link's quality down, and the shadow builds without the Azure encoder.
- **FreeRDP release-20261213.2, freerdp-web 20261213.2: video keeps up on a slow link; a pin is a pin.** On a slow link
  (measured at 190 kbit/s, 180 ms, TCP, 5120x1600 HEVC 4:4:4) the shadow lowers the picture's quality within the form the
  user chose and refines it when the screen is still (or every second while busy): a small change reaches the screen in
  2.2 s instead of 32 s, sound in about 1 s on average instead of 30 s, no freezes (0 of 49 periods, before 37 of 37). AV1
  and AV2 follow the link on TCP too; Opus steps from 96 to 32 kbit/s below 1 Mbit/s; a fast link stays as it was. The X11
  shadow turns the horizontal wheel the way the client turned it. A pinned certificate fingerprint now wins over the known
  hosts store: a wrong pin refuses the connection even for a stored, CA-valid or /cert:ignore'd certificate (before, a
  stored certificate connected). The page's check knows the transport mode (freerdp-web 20261213.2).
- **FreeRDP release-20261213.1, freerdp-web 20261213.1: one transport choice of four** (Boss Cong: "a force mode … easy
  debug and easy understand"). `/transport:auto|quic|tcp+udp|tcp`: Auto tries QUIC first and goes on over TCP after 5 s
  without an answer, saying why; a named mode is kept or the connection ends with the reason, never another transport, no
  retry and no auto-reconnect after a refusal. The connection's name ends with the mode, "(forced)" or "(auto: why)", and
  each connect logs "transport: asked <mode>, got <name>" (a second line when RDP-UDP comes up). The page offers the same
  four (a mode this browser can't do is greyed with the reason); the browser client says it takes /transport
  (`Module.freerdpTransports.mode`). A USB device the user may not open is named in plain words, with what to do. Measured
  against a real shadow (18 cases): a closed UDP port costs Auto 0.0 s, a dropped one 5.0 s.
- The web demos visit the page again when its service worker reloaded it too early (web-camera, run 49008073143), and
  connect-ws / connect-iwa check the new Transport rows.

## 2026-12-12

- **FreeRDP release-20261212.7** (the batch above, round 48990784648, failed 7 jobs; fixed and run again): .6 + 2. A
  client that stays connected has its own screens followed again (unplug one, plug one back), while a client that
  connects with fewer screens still keeps the session's monitors and windows; the gfx byte count names the AV1 codec
  only where AV1 is built (the four HEVC test builds with AV1 off failed to compile). The Linux host's scale check
  starts its own one-monitor server; web-connect-iwa checks the installed app's "TCP + RDP-UDP" row;
  desktop-usb-unopenable is a plain test in every demo round (XFAIL 48988066903 on .4, XPASS 49006421354 on .6); a
  groups-only demo dispatch may take its files from a kit run (`files_from_run`).

- **FreeRDP release-20261212.6, freerdp-web 20261212.3** (one batch, one round). FreeRDP .6 = .4 + 10:
  windows keep their monitors across connects and a new GNOME session starts with its client's monitors (.5);
  the shadow paces the graphics pipeline in bytes once a queue shows and sends it after the other channels, so
  sound and acknowledgements go first on a slow link (bed at 190 kbit/s: frames in flight 8 → 1-2, the
  acknowledgement delay 4-14 s → 1.6-8 s, sound steady); a client whose QUIC connection gets no answer within
  5 s of its first request goes on over TCP and says why (it used to wait forever); a never-seen certificate
  is called new, a changed one changed (the two texts were swapped); the shadow's TLS key is 0600 in a 0700
  folder; a USB device the client matches but can't open no longer aborts the client; the QUIC handshake logs
  its peer and ALPN; the web client's connection is named as its page names it ("TCP + RDP-UDP" in the
  installed app). freerdp-web 20261212.3: the installed app tries WebTransport first, then Direct TCP, said
  in plain words; RDP-UDP beside TCP through Direct Sockets; "UDP blocked, using TCP only" when it is; the
  Direct toggle keeps the typed Server; the Save bar names the files.
- **The demo groups record all 18 entries on the CI runner**, the camera and USB ones included: the camera is
  primed and WirePlumber watches it as `rdp-kit-server install --enable-camera` sets it up (seat monitoring
  off), the portal's camera answer is given at bed up, the USB stick is the kernel's g_mass_storage on its own
  dummy_hcd (built on the runner from a sha256-pinned source; a shared vhci controller deadlocked
  SET_CONFIGURATION), and the client redirects it by address. A test entry, `desktop-usb-unopenable`, proves
  the client lives on with a device it can't open (dispatch only, not published).

- **The web client speaks RDP's UDP, for the installed web app** (the owner's yes, "installed app, yes",
  for the demo entry "web iwa native tcp udp"). The web client moves from LibreSSL to OpenSSL 3.5.10,
  as the Windows client did on 2026-11-30, because FreeRDP builds RDP-UDP (MS-RDPEUDP, MS-RDPEMT) with
  OpenSSL only: `WITH_RDPEUDP=ON`, `WITH_RDPEUDP_DEFAULT=OFF`, so the client tries UDP only when the
  page passes `/multitransport:udp`. `build/wasm/sockfs-datagram.js` (linked with `--post-js`) lets the
  page carry it. Emscripten opens a UDP socket as a WebSocket, exactly as a TCP one, so while it builds
  a socket's peer it names the kind in `globalThis.freerdpSockfsPeer`, and the installed app's page opens
  a Direct Sockets UDP socket for it. A UDP socket gets a peer only when the page sets
  `websocket: { udp: true }`; otherwise it fails at once and the session stays on TCP, so a browser tab
  never sends datagrams through its gateway. The client says it has UDP as
  `Module.freerdpTransports.rdpeudp`. Emscripten reports a UDP socket as always readable, so FreeRDP's UDP
  thread would never wait; the file makes it readable only with a datagram queued. It also answers FreeRDP when
  it names the connection (`Module.freerdpSocketName`, from the page's socket object): over the installed app's
  Direct Sockets the stats line then reads "TCP + RDP-UDP (…)", through a gateway still "WebSocket + RDP-UDP",
  once the pinned FreeRDP asks (FreeRDP branch feature-web-transport-name, the PO's ruling). LibreSSL leaves
  `sources.lock`, since no product uses it now. Sizes (gzip): the Asyncify client 4.78 → 5.71 MB, the
  JSPI client 3.77 → 4.37 MB.

- **QUIC on the first connect, a plain notice when it isn't, and xrdp optional** (FreeRDP release-20261212.4,
  freerdp-web 20261212.2; Boss Cong: "ok, keep the chosen fix, go go go"). The session manager starts the shadow server
  of each user on its pre-start list who has a desktop running (`--prestart-file`, written by rdp-kit-server), after a
  boot, a crash or an install, so the first connect finds QUIC ready; the user name still travels only inside the
  encrypted channel, after the client has checked the server. A QUIC server whose certificate differs from the saved
  one sends the client to TCP, which checks the same saved certificate, with a notice and never a prompt; a new
  certificate is saved only after the logon. The QUIC holder sends another user's client to TCP before any password,
  with "Connected over TCP, not QUIC: QUIC on this machine is served by another user's desktop". The web page's Get a
  client says it reaches FreeRDP's server by WebTransport on port 3388, the gateway being for xrdp only. A failed xrdp
  build no longer stops the release or the site (Boss Cong: "xrdp is optional, shadow server and sesman first"): the
  notes point to the last release whose xrdp packages work. The demo groups' bed runs on the CI runner (AppArmor
  unconfined, as the kit's other systemd containers there).

- **xrdp is optional for the release** (Boss Cong: "xrdp is optional, shadow server and sesman first"). A failed
  xrdp build no longer stops the rolling release or the site: every other job must still pass, the release goes out
  without the xrdp packages (one line in its notes in place of "Install xrdp", the xrdp part of its `install.json`
  kept from the release before, `xrdp_release` naming it), and the web client's login test, the demos
  (`XRDP_COMMIT=newest`) and the site's logins (`build/release-xrdp-debs.sh`) take the newest xrdp packages before it.

- **The demo groups, a microphone that no longer stalls QUIC, and a client crash fixed** (FreeRDP release-20261212.3;
  Boss Cong: demo groups v5, "go go go, release when ready"). The site's demos come in four groups (How it connects,
  Devices, Clipboard, Codecs and stats): 9 desktop entries (TCP, QUIC, TCP + UDP, the stats overlay, all six software
  codec forms, text, pictures and files on the clipboard, camera and USB) and 9 web entries (WebSocket, the installed
  app's own TCP, WebTransport, the stats panel, AV1 and AV2 decoded in the page, the clipboard and files), each proven
  on both sides before it is kept (`test/demo-groups/`); camera and USB run on CI only. The shadow server sends the
  microphone as Opus (24 kbit/s) instead of raw PCM (768 kbit/s, more than a slow uplink carries, which held up every
  QUIC acknowledgement), the audio-input channel names the client's format by its index as [MS-RDPEAI] says, and the
  client names its transport "TCP + RDP-UDP" once the UDP tunnel carries channels. The client no longer aborts now and
  then in its first second: a check of the stream pool read its counters without the pool's lock (an upstream change of
  2026-11-19), so another thread could change them between the two reads; ThreadSanitizer saw 42-49 races per run
  before, none after. The Linux SDL client gets libpng, so a picture copied on either side crosses the clipboard as PNG.

- **One address for FreeRDP's server in the web client, and the codec list does what you tick** (freerdp-web
  20261212.1, rdp-kit-client 20261212.1, FreeRDP release-20261212.1; Boss Cong's faults of 2026-12-12, "go and
  release, please"). The page's first field is now **Server** (host:3388, by WebTransport: its one port carries TCP,
  UDP and QUIC); the WebSocket gateway moved into Advanced as the xrdp path, and a server's certificate is kept under
  its own address (old saved hosts move over without a false "certificate changed"). In RDP Kit Client a codec row no
  longer jumps when you tick or untick it, and a re-ticked H.265 comes back 4:2:0. Both send only the ticked codecs, in
  order, never `:off` (a `/gfx` list has meant exactly the codecs it names since FreeRDP 20261120.2; FreeRDP's tests now
  pin the clients' strings); with none ticked they say so and do not connect. The shadow server's stats socket now
  names each channel's bytes (rx/tx) and QUIC's unacknowledged bytes, so a stalled session shows which channel fills
  the link. The QUIC stall over a slow path is not fixed in this release: it goes to the next batch.

## 2026-12-07

- **The web client checks the server's certificate, and full screen belongs to the page** (freerdp-web 20261207.1;
  Boss Cong: "1 2 3 please"). The page no longer passes `/cert:ignore`: a server's certificate is trusted on first
  use and a changed one is refused before any login (`/cert:tofu,deny`); the page says what changed (both SHA-256
  fingerprints) and "Trust the new certificate" pins the new one; a host may carry its own pin (Advanced). A /cert:
  option in Extra still wins. Proven with a TLS-intercepting proxy between the gateway and a kit host: the old
  page sent the password through it, the new one stops with 0 bytes after TLS. Also: Chrome's Local Network
  Access question is named before a WebTransport connection to a private address (and waited for); one ready
  link (`#wt=…&hashes=…&pin=…`, in the URL fragment, never sent to a server) sets a host up; the clipboard goes
  into the client only while a session runs in a ready runtime; a hint when an RDP port (3389, 3388) is typed as
  the gateway; Alt+Shift+Enter and FreeRDP's full-screen hotkey are taken by the page, so the client's own soft
  full screen (a partial picture) never starts. `build/site.sh` runs the page's `stamp-version.sh`: every script
  and stylesheet of the site loads with `?v=<kit release>`, so a browser never mixes a cached script of one
  release with the client of another (the clipboard's "_emscripten_stack_get_current is not a function"). The
  white full screen in Chrome on a Mac is not reproduced yet: its proof waits for the Mac.

- **A USB stick from the client opens without the admin password, and a microphone no longer holds up USB** (FreeRDP release-20261207.1; Boss Cong: "tag .6, go .7 batch, start the USB member"). With `--enable-usb`, the session manager records which user each client USB port belongs to, and the server's polkit rule lets that user, and only that user, mount, eject and power off the stick without the admin password; other users and the computer's own disks still ask, and uninstalling removes the rule. When the password would still be asked (the rule is not installed, or the system asks anyway), the client's stats panel shows one notice under USB, with the install command when the rule is missing. On Fedora with SELinux enforcing, the stick still asks for the password; a policy module comes later. The client's channels: every queued message leaves each time the client wakes (it was one), and returning a buffer to its pool no longer moves the whole list, so a fast channel such as a microphone no longer starves the USB device channel (100 000 messages: 55 ms). Checked: the real polkit daemon on Debian 13 and Fedora 45 (14 of 14 each), the session manager's tests also under AddressSanitizer, the new channel-queue and buffer-pool tests (each fails without its fix), the merged tree's 257 tests, then this round. Not yet on a real GNOME desktop: that proof runs on the released build.

## 2026-12-06

- **A minus switch now always turns a thing off** (FreeRDP release-20261206.6, freerdp-web 20261206.2). Before, -microphone, -sound, -printer, -smartcard, -ssh-agent and others turned it ON (-ssh-agent forwarded your SSH agent). If you used one to turn something off, it was on; update. -gfx now turns the graphics pipeline off too, and a minus with a value (-usb:id:…, -drive:…) is refused with the reason. Also: a server with two bind addresses and QUIC on one port starts (it failed to start); the client's stats panel shows every codec's hardware and software round, and why one is missing; on a computer without a GPU the VA-API rows say "no GPU render node"; the web page learns no WebTransport address through an SSH tunnel (it waited 1-5 s per connect) and Firefox's refusal names "no session for you yet". Checked: each piece's tests and live proofs, the merged tree's 84 related tests, then this round.

- **Batch: no 30-second hang, USB that works for every user and every stick, a stalled client no longer slows the others, WebTransport for the web client, FFmpeg AV1 decode** (FreeRDP release-20261206.5, freerdp-web 20261206.1; Boss Cong: "agree for this batch as new release go", "push and release, and go on"). A crashed shadow server ends its clients at once instead of holding the session manager for 30 seconds while its core dump is written. The session manager attaches the clients' USB devices for the shadow servers (the group freerdp-usb, read at each attach, so a new member needs no new login), and the client is told on screen why a device is not shown. A USB 3 device (a SanDisk stick on a USB 3 port) enumerates: its descriptor is shown as a USB 3 device shows itself on a USB 2 port. A client that stops reading is disconnected after 20 seconds with a line saying so, and no longer holds every other client at its rate; an idle or minimized client is never dropped. Browsers reach the server over WebTransport on the server's UDP port (the certificates are kept a year ahead and the server tells the page its port and hashes; the gateway stays the fallback). FFmpeg can decode AV1 (FREERDP_AV1_FFMPEG) and convert 8-bit 4:2:0 through libswscale. Checked: each piece's own tests and proofs, the merged tree's 62 related tests, then this round. Not yet seen in a browser: the page learning the server's hashes by itself (its unit tests pass); the PO checks it on the host.

- **Hotfix: a refused USB device no longer crashes the Linux server** (Boss Cong: "for the latest release, windows even not usable and always hung"). A Windows client redirecting a USB stick that the host could not attach (the session server lacked the freerdp-usb group) made the server retract the device, which closes its channel inside the read loop; the loop then read the closed channel and the shadow server stopped on an assertion (FreeRDP_WTSVirtualChannelRead, server.c:1760). The client saw a frozen picture for 30 s, reconnected and crashed again. FreeRDP release-20261206.4 = integration-all-next138 = release-20261206.3 + 1: the read loop stops once a message closed its channel; the refused device goes, the session stays. New test TestUrbdrcServerRefuse replays it through a fake WTS table (without the fix: a read on a NULL channel). Still open: the session server's groups (USB attach itself), and the session manager closing the client at once when the server exits.

- **Windows server: AV1 on an NVIDIA RTX through Direct3D 12 Video Encode** (Boss Cong's "dig the RTX AV1 D3D12 invalid argument now"; freerdp-comp-codec-g1). FFmpeg 8.1.3's av1_d3d12va was refused by an RTX 5070 Laptop GPU (ValidationFlags 0x10) and, once past that, wrote streams no decoder could read. The new Windows-host FFmpeg patch build/patches/ffmpeg/host/0003-d3d12va-av1-required-features.patch asks for the driver's required features (loop restoration, CDEF, auto segmentation), sets the per-frame segmentation flag, writes the transform mode the driver allows (TX_MODE_SELECT), and marks inter frames as not updating the CDFs at frame end, as the driver encodes them; it copies the driver's segmentation into the header (not yet seen in use: an INFO line names the first segmented frame). Proof on that GPU: 8 streams x 60 frames at 1080p (desktop, scroll, noise, mixed; CBR 4 Mbit/s and CQP) decoded by dav1d and libaom, 480/480 frames, 0 errors, the same picture from both; /codec-list now puts D3D12VA first for AV1 4:2:0 8-bit there. Known, not fixed: FFmpeg sets enable_loop_filter where it means enable_restoration (quality only). FreeRDP release-20261206.3 = integration-all-next137 = release-20261206.2 + 2: the CQP quality reaches the D3D12 AV1 encoder (qindex through global_quality; a refused rate control fails with the reason); docs.

- **FreeRDP 20261206.2: the web client links again** (story #656). Kit round 47628039933 on 20261206.1 failed in wasm-build: main() called the /control door (findDoor, maskCredentials, run), whose source is not built under Emscripten (wasm-ld: undefined symbol sdl::control::findDoor). release-20261206.2 = integration-all-next136 = release-20261206.1 + 2: the door's block is left out of the web build (fix-sdl-control-wasm 5dcafa918, on the door's own branch), and TestFreeRDPCodecHevcVaapi skips when no HEVC 4:2:0 encoder exists (a machine with no GPU render node and no software HEVC encoder).

- **FreeRDP 20261206.1: the client's /control door; the codec system with every GPU and AV2 10-bit** (story #656, the final batch; Boss Cong's "wait codec av2 done and make the final release"; freerdp-comp-ctl-g1, freerdp-comp-codec-g1). release-20261206.1 = integration-all-next135 = release-20261205.10 + 20: /control (a program drives the SDL client through a local pipe; refused for a server off the allow list; Windows overlapped pipe I/O; defaults only from a file Administrators own; the reason a connection ended is logged). The 10 s hard stop of /control is proven only through the test-build switch (FREERDP_SDL_CONTROL_TEST_STUCK_STOP, BUILD_TESTING only). Codec system: the forms and backend orders are data; the encoders follow the list and the server's /codec-list is the trace; Windows hardware backends try every GPU, the high-performance one first; AV1's GPU encoders (D3D12, Media Foundation) are in the lists (on an RTX 5070 Laptop D3D12 refuses AV1 Main and the NVIDIA AV1 MFT takes it, checked with /codec-list on a Windows laptop); Media Foundation encodes HEVC 4:4:4 8-bit where the GPU takes AYUV (NVIDIA); AV2 10-bit, 4:2:0 and 4:4:4, both ways, with the server's /codec:av2:bit-depth:10 as for AV1; the server order stays HEVC, AV1, AV2. Known: TestFreeRDPCodecHevcVaapi fails on a machine with no GPU render node and no software HEVC encoder (a test fix rides the next pick).

- **FreeRDP 20261205.10: Windows reconnects keep their drives; no silent codec lowering** (story #656; Boss Cong's "go release the next batch"; freerdp-comp-ctl-g1, freerdp-comp-codec-g1). release-20261205.10 = integration-all-next134 = release-20261205.9 + 3. **Windows rdpdr:** the DRIVE_HOTPLUG window class was never unregistered (UnregisterClassW 1412), so the next session's registration failed (RegisterClassEx 1410) and rdpdr died: a second session in one process and every auto-reconnect on Windows lost their drives. Upstream's fix 782e85f17 (Eduardo Arias), cherry-picked; it supersedes our older e236989b9. Proven on a real Windows laptop over ssh: without it 0 of 3, with it 3 of 3 (two sessions in one process; an auto-reconnect after a TCP reset back with its drive in 0.75 s). **No silent lowering:** a form the client named (HEVC 10-bit, 4:4:4, AV2) is sent or the session is refused with the reason (ERRINFO_GRAPHICS_MODE_NOT_SUPPORTED); an open request is chosen by the server's order, its choice logged at INFO; the client's dialog names the refused form and the client ends for good (exit 162). Local: ctest 80 of 80 related (12 new refusal cases); a container end-to-end of the refusal was still running at the pick.

## 2026-12-05

- **FreeRDP 20261205.9: QUIC no longer drops on a short network blip** (story #656; his Windows client's QUIC sessions ended 15-30 s in, or ~45 s after the clock wrap; freerdp-comp-camera-g8). release-20261205.9 = integration-all-next133 = release-20261205.8 + 1. After the handshake, the QUIC client closed its connection on any error of its connected UDP socket, logged only at DEBUG; an ICMP error for an earlier datagram (a port closed for a moment, a mesh route flapping) arrives as exactly such an error (ECONNREFUSED; on Windows WSAECONNRESET), so the client went silent, the server closed it after 30 s idle and the client quit with 147. Now these errors are soft after the handshake (RFC 8085 5.2), the first one logged at INFO; before the handshake nothing changes (a refused QUIC still falls to TCP in 1-2 ms). RDP-UDP already treated them so. Local: TestQuic with a port that closes for 300 ms mid-transfer (without the fix it stops at 937104 of 4194304 bytes; with it 3 of 3), a container A/B at 2560x1440 AV1 4:4:4, 236 ms (kit 20261205.5's client dies at the blink, the fixed one lives), focused ctest 34 of 34. Not proven on his laptop (it was off the mesh).

- **FreeRDP 20261205.8: one port only, the camera on a long link and after a reconnect, AV1 10-bit** (story #656; Boss Cong's "ship it in the next release now"; freerdp-comp-quic-g2, freerdp-comp-camera-g7, freerdp-comp-av1-g1). release-20261205.8 = integration-all-next132 = release-20261205.6 + 10 (release-20261205.7 = the same without the last commit, picked before it joined; never shipped). **One port only:** a bare `/quic` means QUIC on the connection's own UDP port, for the client and for a standalone shadow server alike; the session manager answers QUIC only on its TCP port; nothing listens on 3387 any more (his word: "no need care about old clients, I will tell them"). An old client's bare `/quic` gets no answer and goes on over TCP. **Camera:** the server keeps enough sample requests in flight for the link, ceil(fps × (3·RTT + 300 ms)) + 1, at most 32 (his laptop to this host: 6.2 → 15.0 fps); a camera refused because another session owns it waits, and gets it when the owner lets go, or after 10 s when the owner sends no frame (his reconnect left the camera with the dead session). **AV1 10-bit:** 4:2:0 and 4:4:4 between our server and clients, named like HEVC (`/gfx:AV1:i420:10`, `/gfx:AV1:i444:10`; the server's `av1:bit-depth:8|10`, default 8), two FRDP_1 caps bits because released servers echo an unknown bit (one bit would be a silent downgrade); Windows decodes AV1 Main 10 on the GPU through D3D11VA (P010), 4:4:4 stays dav1d on every GPU. **Words:** the SDL top bar says (sw)/(hw) (it showed "libaom » dav1d" with neither), the overlay says why a stream is not on the GPU, `/codec-list` has rows for AV1 10-bit and AV2, a strict codec refusal shows its reason in the dialog and Esc/Enter close it. Local: the integration built here, ctest 300 of 313 (the 13 static-link "Not Run" release-20261205.4 has), focused 45 of 45; each lane's own end-to-end test in an isolated namespace (one port: new and old clients, session manager and standalone; camera: a lossy 236 ms rig and a hung owner; AV1: 9 negotiation cases with old and new peers). Not yet on a real GPU: D3D11VA Main 10 (his laptop was off the mesh). test/linux-host: the QUIC checks follow (the session manager holds only UDP 3388; the drop check drops 3388 and proves a bare `/quic` dials it).

- **FreeRDP 20261205.6: one port for everything, through the session manager** (story #656, his word of 2026-12-05; freerdp-comp-quic-g2). release-20261205.6 = integration-all-next130 = release-20261205.4 + 5. The session manager's UDP port now carries both RDP-UDP (Windows' own Remote Desktop and Windows App) and our RDP over QUIC: its listener sorts each new sender by its first datagram (an RDP-UDP SYN per MS-RDPEUDP stays RDP-UDP; a QUIC Initial goes to a relay) and hands QUIC to the user's shadow server over a socket pair. It answers QUIC on its own port (3388) and on 3387. A client asks for the one port with `/quic:3388`; a bare `/quic` stays on 3387 for now, so it still reaches every kit host, the installer's user-unit hosts (a standalone shadow server, QUIC on 3387) included: servers first, clients after. release-20261205.5 moved the bare `/quic` to the connection's port, which would have cost those hosts their QUIC (a 5 s wait, then TCP); the product owner caught it, its kit round was cancelled before publishing, and it never shipped. Local: focused ctest 45 of 45 with new listener tests (a build without the Initial filter fails them); full ctest: only the static-link "Not Run" failures release-20261205.4 has; end to end in an isolated namespace: TCP and RDP-UDP on 3388 as in release .4, QUIC with /quic:3388 and with a bare /quic (3387) through the session manager, and a standalone shadow with /quic:3387 reached by a bare /quic; the relay costs between nothing and about 10 ms of acknowledgement delay on a loaded box (a quiet A/B follows).

- **Dependency updates (story #656):** OpenSSL 3.5.10, LibreSSL 4.4.1 (the web client's TLS), dav1d 1.5.5, libaom 3.15.3, and RDP Kit Client 20261205.6 in the clients (its notes name the Windows QUIC fix). Deferred, each with its reason on its issue: FFmpeg 9.1 (a major version), zlib 1.4, SDL 3.4.22 (the web build's timer patch must be proven again) and llvm-mingw 20261202 (the Windows toolchain: its own round).

- **FreeRDP 20261205.4: the Windows client over QUIC no longer quits after about half an hour** (story #643, his bug of 2026-12-05). release-20261205.4 = integration-all-next128 = release-20261205.3 + 1. WinPR's nanosecond clock on Windows multiplied the performance counter by 10^9 before dividing by its rate; at the usual 10 MHz the product passed 2^64 after 1845 s of uptime and wrapped, so the clock ran back every 30.7 minutes, and ngtcp2 aborted the client on its check that time never runs back (`conn->log.last_ts <= ts`). It now converts whole seconds and the rest apart: exact and monotonic. Local: the old and the new formula over 40 days at 3, 10, 24 MHz and 2.4 GHz (old: 1873 backward jumps at 10 MHz; new: none, exact to 1 ns); not yet a session on a Windows machine past 31 minutes.

- **FreeRDP 20261205.3: clicks stay alive on GNOME 51** (story #643; freerdp-comp-shadow-g12). release-20261205.3 = integration-all-next127 = release-20261205.2 + 1. The Linux shadow on Mutter asks for a whole frame by pausing the stream and starting it again; on the resume Mutter 51 replaces the libei pointer and drops the old one without releasing a button it held, and GNOME's seat then counts that button as still down and drops every later press: clicks died until the server restarted. The request now waits while a mouse button is down and runs after the button-up (a picture that repairs the gap meanwhile ends the wait); a button pressed during the pause is released before the stream starts again. Local: a GNOME 51 container rig, 0 of 5 without the fix, 5 of 5 with it; ctest on the fix 225 of 227 (the same 2 codec tests outside the change); the integration's tree equals the tested tree.

- **FreeRDP 20261205.2: the GPU first on every server, the Windows input method, and the Linux client's GPU video** (story #637, the broaden batch; freerdp-comp-encode-g2, freerdp-comp-sdl-g6, freerdp-comp-camera-g5, freerdp-comp-zerocopy-g2). release-20261205.2 = integration-all-next126 = release-20261205.1 + 30. The servers encode on the GPU first, in one order: on Windows Media Foundation's H.264 on the GPU, and AV1 through D3D12 (FFmpeg's av1_d3d12va) before Media Foundation; on Linux H.264 through VA-API (FFmpeg's h264_vaapi, AVC420): the host loads libva at run time (build/linux/va-shim), so without libva or a render node it starts and offers no H.264, as before, and says why. Each hardware encoder is checked once against a software reference (the quality floor; with no software encoder in the build, "used as it is") and the verdict is kept. The SDL client on Windows keeps the local input method out of the session's windows (keys reach the server, not the IME). The Linux shadow takes a v4l2loopback camera that rdp-kit-server primed with keep_format. The proven decode line names the depth that decoded; the strict client says "doesn't send AVC444" when no AVC444 frame ever came. The Linux SDL client can show H.264 and HEVC (8 and 10 bits) straight from the GPU (FREERDP_GPU_PRESENT=on: VA-API surfaces to EGL by dma-buf, no read-back; off by default; `check` compares it with the read-back picture). Local: the integration's server and codecs built in Debian 13, ctest as release-20261205.1 (the same 2 known failures); before the pick, each lane on a real machine: zero copy 7 of 7 on the NUC (Intel iHD), VA-API H.264 on the NUC (31.5 dB against OpenH264's 27.0 at the same rate), Windows MF/IME on the Windows laptop, the camera sink on the loopback rig. README ×4: H.264 on Linux from a graphics card with VA-API.

- **FreeRDP 20261205.1 and freerdp-web 20261205.1: the user's keys, and Linux first** (story #634, join point 1: Linux client and server; freerdp-comp-sdl-g5, freerdp-comp-web-g6, freerdp-comp-encode-g2, freerdp-comp-zerocopy-g2's step 1). release-20261205.1 = integration-all-next125 = release-20261204.4 + 8. The SDL client: Alt+Shift+Enter is full screen and back, nothing else (the top bar no longer takes it); the top bar shows on every full-screen change, the window manager's too; /multimon leaves full screen as ONE window with every server screen side by side, fitted, and sends no new monitor layout, and goes back to full screen on every display; nothing is grabbed at start: Alt+Shift+G grabs the keyboard and the mouse, a lone Ctrl+Alt tap (Ctrl+Option on a Mac) or Alt+Shift+G releases both, and every key and button the server holds goes up. The Linux shadow's AV1/AV2 encode only the damaged area (and a periodic whole picture for one frame); VA-API H.264 reads a picture back only where it changed. Two test fixes (testLastDecode asks the decode order; testHEVCBitDepthOption makes its encoder as the server does). The page (20261205.1): the same grab rules in the browser (Pointer Lock, Keyboard Lock in Chrome/Edge full screen; Esc frees the pointer), Info's AV1 decoder row filled again from the WebCodecs glue, a reconnect no longer reads the old client's stats names. Local: the Linux client and host built from the integration; test/linux-host.sh xorg 96 PASS / 0 FAIL. The build fix: `cmake --build` keeps the configure's PKG_CONFIG_LIBDIR.

- **macOS client: FreeRDP.app answers for its own camera and microphone** (his bug: "the camera redirect from mac to
  linux never work"). macOS asks the *responsible* process for a privacy permission, and a program started by
  fork/exec inherits its starter's: through `bin/sdl-freerdp`, the client was judged by Terminal's (or a CI agent's,
  round 47450366555: "responsible path = /opt/hca/hosted-compute-agent") Info.plist, entitlements and grants, never
  by FreeRDP.app's. New `FreeRDP.app/Contents/MacOS/freerdp-disclaim` (`build/macos/freerdp-disclaim.c`): posix_spawn
  with `POSIX_SPAWN_SETEXEC` and `responsibility_spawnattrs_setdisclaim`, so the client replaces it (same pid, pipes,
  process group, exit code: what RDP Kit Client relies on) and is its own responsible process. The shim execs it;
  `FREERDP_NO_DISCLAIM=1` keeps the old way. `test/mac-client-shim.sh` checks the responsible pid (was INFO only).
  README camera line: the product owner's new words ×4 (rdp-product-plan drafts/readme-mac-camera.v3.md, through
  `build/macos/make-strings.py`): macOS asks whether FreeRDP may use the camera, however it was started.

## 2026-12-04

- **FreeRDP 20261204.4 = 20261204.3 + one test fix** (round 47382150912 stopped on two checks, both from the new decoder
  order, none from decoding): the H.264 test lets a failed decode move to the next decoder (VideoToolbox hardware to
  software on a Mac runner without it), and `test/windows-hevc` reads the new decoder line ("D3D11VA declined: <level>:
  <why>"). 20261204.3 was picked but never shipped. Round 47390890261 then stopped on the macOS host test, which read the old decoder
  line too: it now takes the proven one ("HEVC 10-bit decoder: VideoToolbox (hardware)"). FreeRDP Web's Info row "AV1 decoder" shows "–" while
  WebCodecs decodes (FreeRDP names a browser decoder only in its debug log; a known gap, to be filled again): the web test reads the
  decoder from the page's "Live" row then.

- **FreeRDP 20261204.3: the clients decode on the GPU first; stuck clicks and the slow first QUIC connect fixed**
  (story #630: freerdp-comp-hevc-win-g4, freerdp-comp-decode-unix-g2, freerdp-comp-quic-g1, freerdp-comp-latency-g1).
  release-20261204.3 = integration-all-next123 = release-20261204.2 + 12. Decoders follow one order per codec and platform,
  hardware first, each proven by its first picture: Windows D3D11VA (now H.264 too), D3D12VA, Microsoft Media Foundation on
  a D3D11 device; Linux VA-API on every render node, NVDEC; macOS VideoToolbox hardware, its software decoder last. AV1
  4:4:4 stays dav1d (no GPU decodes Profile 1). The SDL overlay shows Live, Server and This client, with why a stream is
  not on the GPU. The kit's client FFmpeg gains the hwaccels: Windows `--enable-d3d12va` + h264_d3d11va(2), h264_d3d12va,
  hevc_d3d12va; Linux vaapi + nvdec (nv-codec-headers, driver 530+). The session manager answers a QUIC attempt with a
  refusal while no shadow holds the port, so a first connect falls to TCP in 0.06 s instead of 5 s. The shadow releases
  the mouse buttons a client leaves down, and (Mutter) the pressed buttons before a monitor change: a click during the
  client's layout change left a button down in GNOME for good (clicks did nothing, scroll worked). Checked in a container
  (GNOME 50 headless, our SDL client, TCP and QUIC); on TX 18 decode sessions without errors; the NUC decodes through VA-API.

- **FreeRDP 20261204.2: HEVC on the Windows host's GPU** (freerdp-comp-hevc-win-g1 and -g2). release-20261204.2 =
  integration-all-next122 = release-20261204.1 + 3 (65778b3d4, e98c758ad, b0aa82f9d). The Windows shadow encodes HEVC in
  this order: D3D12 Video Encode through the host's own static LGPL FFmpeg (`hevc_d3d12va`), then Media Foundation
  (4:2:0 only; the stream now says full range, as the data is), then Kvazaar. 4:4:4 8-bit goes to the GPU when the
  driver offers HEVC RExt 4:4:4 (a kit FFmpeg patch for the host only, `patches/ffmpeg/host/0002`); a GPU without it
  (AMD Radeon 610M) declines and Kvazaar encodes. 10-bit stays Kvazaar. Checked on an RTX 5070 Laptop, 1920x1080:
  4:4:4 QP 22 45.3 dB at 21 ms/frame of CPU (Kvazaar 39.9 dB at 99 ms), 4:2:0 31.7 dB at 18 ms; every stream decoded
  without errors by FFmpeg in software and through D3D11VA. The INFO line names the encoder ("HEVC 4:4:4 encoder:
  D3D12VA <GPU> (hardware)"); the Windows build checks the exe carries it. No vendor SDK (NVENC, QSV, AMF): the owner's choice.

- **FreeRDP 20261204.1: a quiet log level keeps the QUIC or TCP line** (the product owner's check of rdp-kit-client
  20261204.1, F1; fixed by freerdp-comp-hevc-win-g1). release-20261204.1 = integration-all-next121 = release-20261203.13 + 1
  (9e41445d7): `/log-level` and `/log-filters` now also reach the loggers WinPR makes outside its tree (`WLog_Create`):
  the transport's logger is made with the connection, before the command line is read, so at `/log-level:WARN` with
  `/log-filters:com.freerdp.core.transport:INFO` it stayed at WARN and "connected over QUIC (…)" never showed (the
  environment's WLOG_FILTER worked). A generation counter makes every logger read the filters and levels again after
  a change; WinPR's new TestWLogIndependent fails without it.

## 2026-12-03

- **FreeRDP 20261203.13: VA-API HEVC converts the colours on the GPU too** (freerdp-comp-hevc-g6). release-20261203.13 =
  integration-all-next120 = release-20261203.12 + 1 (be22b39e2): the Linux shadow server's VA-API HEVC 4:2:0 encoder
  turns the BGRX frame into NV12 with the GPU's video processor (BT.709 full range) instead of the CPU; the CPU only
  copies the changed part of the frame. A driver without video processing converts on the CPU as before, and the
  server says so once. Measured on the Intel Apollo Lake NUC (HD Graphics 500): 1080p CPU time per frame 13.5 ms →
  6.7 ms (-51 %), the same picture (Y/CbCr within 1 of the CPU path, PSNR equal); frames per second are bound by the
  GPU encoder (~35 ms), so they barely move (14.8 → 15.4). Not yet measured in a real session on the NUC.

- **FreeRDP 20261203.12: honest QUIC fallback words; the demos' FFmpeg pinned** (the product owner's check of the QUIC
  release, F2). release-20261203.12 = integration-all-next119 = release-20261203.11 + 1 (7f6b3b41b): "over TCP: QUIC
  got no answer … (if this was the first connection since the server started, the next one can use QUIC; otherwise the
  server doesn't offer it here)"; it used to promise QUIC next time even against Windows, a firewall or a server
  without QUIC. `build/ci-ffmpeg.sh` takes BtbN's dated autobuild-2026-12-03-12-48 (FFmpeg n8.1.4) by name and
  SHA-256, and BtbN's rolling "latest" only if that one is gone: "latest" answered 404 while BtbN rebuilt it, in three
  rounds today (the client-uvx demo, round 9).

- **FreeRDP 20261203.11: HEVC on the GPU through VA-API on Linux** (freerdp-comp-hevc-g5; Boss Cong's go, after "the NUC
  has VA-API, why no hardware acceleration?"). release-20261203.11 = integration-all-next118 = release-20261203.10 + 1
  (2b794e48d): the Linux shadow server encodes HEVC 4:2:0 8-bit with VA-API, ahead of x265/Kvazaar, through the AV1
  path's run-time libva loader (no link dependency); 4:4:4 and 10-bit stay Kvazaar (never a lower form than asked, so an
  open client still gets 4:4:4); `/codec-list` names it, and a server that can't use it says why once (e.g.
  "/dev/dri/renderD128: Permission denied (is the user in the group render?)"). Measured on an Intel Apollo Lake NUC
  (HD Graphics 500): 1080p 43 ms vs 353 ms CPU per frame, a 27 % smaller stream, same PSNR; a real session 14.6 fps at
  70 % of a core vs Kvazaar's 4.5 fps at 197 %. CI runners have no GPU, so the kit's checks still see Kvazaar.

- **FreeRDP 20261203.10: no false "AV1 encoder" errors on a client; QUIC's fallback through a dropping firewall checked**
  (freerdp-comp-udp-g5; the product owner's must-fix-small). release-20261203.10 = integration-all-next117 =
  release-20261203.9 + 1: a client answers "which codecs do I decode" without creating encoders, so a build without libaom
  no longer logs "AV1 encoder requires libaom, recompile …" twice at each session start; a failed one-time setup no
  longer carries on. Kit: the Linux host test drops UDP 3387 both ways and checks that a client with /quic says "over
  TCP: QUIC got no answer at 127.0.0.1:3387 in N s" within about 5 s (the cap) and holds the session over TCP.
  pins.notes +417.
- **RDP over QUIC, the one QUIC release** (freerdp-comp-udp-g5; Boss Cong: "merge this 3 to 1"). FreeRDP
  release-20261203.9 (integration-all-next116 = release-20261203.8 + 1): each connection says its transport in one INFO
  line, "connected over QUIC (UDP <host>:<port>, BBRv3)" or "over TCP: QUIC got no answer at <host>:<port> in N s (a
  first connection starts the server's QUIC: the next one can use it)", never a silent fallback; the SDL bar's Info has a
  Transport row, and the web page's copy of the statistics gets it too. With it: rdp-kit-server `install --enable-quic`
  and rdp-kit-client's "Use QUIC when the server offers it" (disabled, with the reason, through SSH or a proxy).
  pins.notes +416.
- **RDP over QUIC in the products (opt-in)** (freerdp-comp-udp-g5; Boss Cong: "make QUIC part of the product, so the
  next client and server can enable it easily"). FreeRDP release-20261203.8 (integration-all-next115 = release-20261203.6
  + the 18 QUIC commits (release-20261203.7) + 3): the session manager takes `--quic[=port]` (UDP 3387 by default) and
  each user's shadow server then also listens for RDP over QUIC on the session manager's own addresses only, never where
  TCP doesn't; a taken port is a WARN naming its holder, and the session goes on over TCP. The Linux host and the Linux,
  Windows and macOS clients are built with QUIC (ngtcp2 1.26.0, BBR by default, `/quic-cc` to choose); a client asks
  with `/quic` and falls back to TCP when nothing answers. The web client, the Windows and macOS hosts stay without it.
  Kit: the Linux host test restarts the session manager with `--quic`, checks the shadow listens on 127.0.0.1:3387 only,
  and runs a session over QUIC with the TCP port dead. pins.notes +415.
- **FreeRDP Web 20261203.5: a window per screen** (freerdp-comp-web-g5; plan step 4, web row W4). In Chrome and Edge,
  Server screens ▾ > "A window per screen": the page shows the server's first picked screen, and each further one opens in
  its own window, one per click, placed on another of this computer's screens (filling it) where the browser allows, else a
  window of its shape on this one; mouse and keys map back to that server screen. Firefox and Safari say why and show the
  picked screens together, as before. The page's Chrome job opens the windows and checks their places, sizes, slices and a
  click; the real permission prompt and a second physical monitor need a person. Also fixed: since 20261203.1 the page threw
  an error each second while a session was starting (harmless to the session; an abilities check ran before the session
  had started); zh and ja list their items with their own commas. 20261203.4 was never tagged (its test found that error).
- **FreeRDP 20261203.6 and FreeRDP Web 20261203.3: pick the server's screens from the web page, and saved hosts remember**
  (freerdp-comp-web-g5; plan step 4, web rows W2 and W3). The toolbar's "Server screens" picks which of the server's screens the page shows, live,
  without a reconnect (refusals are said, with the reason); it is hidden when the server or the client can't pick.
  FreeRDP: the web client sends the pick from its own thread, so the page never waits on the channel, and a new
  picture size reaches the page at the next frame (a quick second pick on a still screen kept the old size). Kit:
  the web login cells check W0 to W2 against xrdp (no lists, no picker), and a new shadow cell runs the page against
  our own FreeRDP shadow server with two screens: the lists, the live pair, a pick of screen 2 (1280x800 to
  1024x768, the same session). release-20261203.6 = integration-all-next113 = release-20261203.4 + 2; pins.notes
  +394. Page 20261203.3 (W3): each saved host keeps its server's abilities and screens in the browser (never a password; tied to
  the address, with the date); Video marks each codec with what the server could do last time, and Server screens ticks are
  asked for as soon as the next session's server tells its list: a hint, never a block. Its Chrome job tests it with no server.
- **FreeRDP 20261203.4 and FreeRDP Web 20261203.1: the web page shows what each end can** (freerdp-comp-web-g5;
  plan step 2, web rows W0 and W1). The page's Info has four new rows: the codec pair in use (the server's encoder
  and the browser's decoder), what this server can (a codec this browser can't play is marked), what this browser
  can, and the server's screens; an older server: "this server doesn't tell its abilities". FreeRDP: the web client
  copies what the server tells as each message arrives, not only when a frame ends, so a still screen gets the
  codec pair too (it was missed now and then). release-20261203.4 = integration-all-next111 = release-20261203.3 +
  1; pins.notes +392.
- **FreeRDP 20261203.3: the top bar, his design** (freerdp-comp-sdl-g4; Boss Cong's words). One state for the whole
  bar in every window: pinned, it stays; unpinned, it hides 3 s after the pointer leaves it. Hidden, nothing is drawn
  (no handle, no strip; the top edge opens nothing). Alt+Shift+Enter shows or hides it (that Enter never reaches the
  server); going full screen shows it, and it hides 3 s later. `/sdl-topbar:on|off|pin` (off: no bar, the key goes
  to the server), `,left|right` places the shown bar. The 20261203.2 handle is gone.
  release-20261203.3 = integration-all-next110 = release-20261203.2 + 1 (pinned with 20261203.4 below).
- **FreeRDP 20261203.2: the top bar in each window, near a corner if you like; closing a screen's window** (freerdp-comp-sdl-g4; the
  product owner's check of 20261203.2). With a window for each server screen, each window has its own handle and
  the open or pinned bar shows in the window the pointer is in. `/sdl-topbar:[on|off|pin][,left|right]` puts the
  handle near a corner instead of the top centre (64 px from the edge, so GNOME's clock and hot corner stay
  reachable); a bad value is refused. Kit: the xorg cell connects with the bar pinned, checks its log line and one
  pixel of the bar, and keeps the window's picture (topbar.png in the job's artifact), plan row 3's proof.
  Closing one screen's window drops that screen live (the server stops sharing it, the other windows go on; the
  bar's Screens brings it back; a refused change is said in the log, the last window ends the session), the
  product owner's answer. release-20261203.2 = integration-all-next109 = release-20261202.23 + 3 (.1 was never
  pinned); pins.notes +390.

## 2026-12-02

- **FreeRDP 20261202.23: a pick ends with its last client** (freerdp-comp-shadow-g11; the product owner's check of
  20261203.1 found it). When the client that picked leaves and none is left, the server shares the screens it
  started with again (/monitors or the default), so the next user never gets a screen they did not ask for. Kit:
  screens_pick and gnome_pick check that. GNOME's log no longer says "a client picked" when the server goes back by
  itself: the recording lines say what, the line before them says why. release-20261202.23 =
  integration-all-next107 = release-20261202.21 + 2 (.22 was never pinned); pins.notes +387.
- **FreeRDP 20261202.21: a window for each of the server's screens, and a top bar** (freerdp-comp-shadow-g11 and
  freerdp-comp-sdl-g4; plan steps 4c and 3). The shadow server shares any set of picked screens, each as its own
  surface at its place (X11: cut from the picture; Mutter: one recording of each picked monitor, a stream Mutter
  ends is recorded again); `/server-screens:1,3,windows` (or `:windows`) opens a window for each, sized to its
  screen and named after it. Old clients get the same surfaces in one window, or one per monitor with /multimon.
  The SDL client has a thin bar at the top: a small handle in the top centre opens it (never the whole edge, so the
  remote desktop's own top bar stays reachable), with the server's screens, fit or 1:1, the codec pair, full
  screen, the USB and camera state, Ctrl+Alt+Del, disconnect (asks once) and a pin; `/sdl-topbar:on|off|pin`, on by
  default (off in the browser). Also: a /multimon window that follows the server shows its new picture at once.
  Kit: gnome_some (GNOME with three monitors, the client picks 1 and 3, two windows). Not yet shown live: scales
  other than 1, a real window manager placing the windows, the bar's full-screen switch, Windows and Mac.
  release-20261202.21 = integration-all-next105 = release-20261202.20 + 5; shipped in 20261203.2; pins.notes +385.
- **RDP Kit Client 20261203.1 in the clients** (the kit still had 20261202.4): the Display tab remembers what each
  server said last time, its codecs and its screens (a hint, never a block: every codec stays choosable), with
  "Each in a window of its own"; from 20261202.8, the camera pick and the USB lists.
- pins.notes: the 1:1 key reads `right Shift+V` (GitHub took the bracketed modifier for a tag), and the test column
  no longer carries an old count.
- **FreeRDP 20261202.20: the server's screens, and which of them you see** (freerdp-comp-shadow-g11 and
  freerdp-comp-sdl-g4; plan step 4, pieces a and b). The shadow server tells each client its screens over the
  statistics channel (number, size, place, primary, shared; again when they change), and a client can pick which
  are shown: the server changes its picture to the picked screens without a reconnect (X11: any one screen or all;
  Mutter: one of GNOME's own monitors, by recording that monitor instead; other systems, the session manager's
  virtual monitors and several-but-not-all answer "can't change screens live yet"). A pick is refused, with the
  reason, against an old list (the new one follows), for a screen that isn't there, above the admin's /monitors,
  or while another client shares the picture. The SDL client: /server-screens:2 (or 1,2), the screens and the
  pick's answer in its overlay and log, and the statistics channel on by default (-sdl-astats turns it off; about
  50 bytes a second). An older server or client ignores all of it. Proof: ctest (the PDUs both ways, an old
  reader), a two-screen X11 server painted red and blue (screen 2 shown, checked by pixel), a GNOME 50 container
  with two monitors, and linux-host's new screens_told, screens_pick and gnome_pick checks. The client keeps any
  list a server may send whole (32 abilities, 16 screens; TestAstatsPdu's worst case). FreeRDP
  release-20261202.20 = integration-all-next104 = release-20261202.16 + 6 + 3c54e2532 + 6ecd040a3 (the web
  client builds again: one overlay function was defined outside its "not for the web" block) + 53921bcb1 (a pick
  sends the new picture at once, also on a screen where nothing moves). Releases 20261202.16 to .19 were never
  pinned: round 47006803541 stopped on the kit check's own 240-character cut of the client's list (fixed in the
  check), round 47014105951 on the web build, round 47018339489 on a pick that waited for the next change on
  screen; pins.notes +380.

- **FreeRDP 20261202.20 (with the screens below): each end says what it can** (freerdp-comp-shadow-g11 and freerdp-comp-sdl-g4; Boss Cong:
  "ability lead use", plan step 2). The shadow server probes, in its own thread at start (never while a client
  connects), every codec × 4:2:0/4:4:4 × 8/10-bit it can open, and tells each client the list over the statistics
  channel (/astats), with the encoder and hardware or software ("abilities probed in N ms, M entries: ..."); it
  probes again at most every 60 s while clients are connected and tells them only a change. An older client skips
  the new message. The SDL client shows "This client can", "This server can" and the pair in use ("live: HEVC 4:4:4
  10-bit: Kvazaar (software) → VideoToolbox (hardware)") in its overlay and once each in its log; against an older
  server: "this server doesn't tell its abilities". Proof: ctest (the PDU both ways, an old reader skipping it, the
  overlay model), rig sessions against the new and the old server, and linux-host's new abilities_told check.
  FreeRDP release-20261202.16 = integration-all-next100 = release-20261202.15 + d58311731 + 1a2a4efb1 + 975ef0795;
  pins.notes +371.

- **FreeRDP 20261202.15: the session manager listens on several addresses** (freerdp-comp-shadow-g10; Boss Cong: "yes,
  and retrying, and provide a switch error or retry"): `--bind 127.0.0.1,[::1],192.0.2.2` (at most 5, IPv6 in
  brackets) opens a TCP socket on each and, with `--udp`, RDP's UDP on each, on the one `--port`; a malformed entry
  stops the start (exit 2, naming it). `--missing-address=retry` (the default) starts on the addresses there and tries
  a missing one every 5 s ("<address>:3388: waiting for the address to appear", then "listening on <address>:3388 now
  (TCP and UDP)"), for an interface that comes up after the session manager at boot; `--missing-address=error`
  refuses to start instead (exit 1). One address: every start line as before. Proof: TestSesmanBind (+ the other
  TestSesman*), a network-namespace run (3 addresses, 2 added late, error mode, a bad entry), and the gnome job's new
  check (`--bind 127.0.0.1,127.0.0.2`: both start lines, UDP on both, a real client over RDP-UDP on 127.0.0.2, then
  back to one address). FreeRDP release-20261202.15 = integration-all-next99 = release-20261202.13 + cb7535ce9 +
  c1cd5cca4 (release-20261202.14 was withdrawn unpinned); pins.notes +368.
- **FreeRDP 20261202.13: a bind address it cannot read stops the shadow server** (freerdp-comp-sdl-g3; found by the
  product owner): `/bind-address:127.0.0.1,[::1` (a missing `]`, or anything after it) was logged and then taken as
  success, so the server ran without that address; now it refuses to start and names the address, and the TCP
  listener's error names the address and port. TestShadowBindAddress; ctest 235/235. Upstream has the same bug (in
  the ledger). FreeRDP release-20261202.13 = integration-all-next98 = release-20261202.12 + d18a6795c; pins.notes +366.
- **FreeRDP 20261202.12: the SDL client fits the server's screen** (freerdp-comp-sdl-g3; Boss Cong's screens plan, step 1:
  fit first, 1:1 as a choice): a server screen of another size than the window (a Windows or Mac shadow server, its
  two screens side by side as one desktop) is drawn whole, scaled with its aspect kept, centred, with black bars, the
  pointer following the fit; a fixed-size window fits too (it was stretched before). `/sdl-view:actual`, or
  `<modifier>+V` (default right Shift + V) in the session, shows it 1:1, panning with the pointer. A server that
  rounds the size asked for down by up to 16 px stays 1:1. Unchanged: `/smart-sizing`, `/multimon`, RemoteApp, the
  browser. Proof: ctest 234/234 (TestSDLLocalFit); a two-screen 5120x1440 shadow into a 1470x956 window, 15/15 checks
  (picture, bars, pointer, the hotkey). Not yet run against a real Windows or Mac server. FreeRDP release-20261202.12
  = integration-all-next97 = release-20261202.11 + 09ace2979 (pinned as part of 20261202.13).
- **freerdp-web 20261202.2: FreeRDP Shadow first** (freerdp-comp-web-g4; Boss Cong: Shadow over xrdp; the product
  owner's tagline ×4): the page's intro shows the shadow server's demos first (Windows, Mac, Linux two screens, Windows
  with the native client), then this kit's `demo.json` order; the tagline names FreeRDP Shadow first, then xrdp, with
  HEVC and AV1 decoded by the browser; the README opens its demos with the Windows and Mac shadow clips. Page CI
  46923297252.
- **freerdp-web 20261202.1: Share a USB device (preview)** (freerdp-comp-web-g4; Boss Cong: "browser USB to preview"):
  in Chrome and Edge, the page's Session settings › Devices lends USB devices to the remote computer, picked before
  Connect in the browser's own list, one per click, through the JSPI web client's urbdrc and libusb's WebUSB backend
  (above). The normal page only, not the installed app. Green: the page's CI 46919382699, and this kit's
  `web-usb-e2e` run 46916657093 (device, seen, used, unplugged; the one-runner KNOWN line). Real devices not yet tried.
- **Browser USB end to end, a job on demand (`web-usb-e2e`)** (freerdp-comp-web-g4, from the probe
  `probe-web-usb` and freerdp-comp-usb-g3's 146c4a0): the kit's normal web build (the JSPI client with USB, the
  Asyncify one without: the job checks both) with freerdp-web's page at `page_ref`, in headed Chrome on one
  runner, lends a virtual vendor-class device (`usbip-device.py`, `KIT_USB_VENDOR=1`) to the Latest Linux host:
  device, seen, used (a GET_DESCRIPTOR through the whole chain and back), unplugged; and the page's own
  `test-usb.mjs`. On one runner the host's copy can't be configured (both copies on one vhci_hcd share its
  bandwidth_mutex; run 46904227928): a KNOWN line, never a FAIL. For the release manager before a site release
  with the page's USB button; not on every push (a web build, a host, Chrome). Not yet run.
- **USB devices from the browser, the build (preview, the web client's JSPI build only)** (freerdp-comp-web-g4,
  from freerdp-comp-usb-g2's probe `probe-web-usb`, CI run 46331581427): the JSPI web client (`jspi/`, the one
  Chrome and Edge run) is built with FreeRDP's urbdrc and a static libusb 1.0.30 with its Emscripten backend
  (WebUSB), and exports `libusb_get_version`, the page's sign that the client has USB. It has a FreeRDP build tree
  of its own (`build/freerdp-usb`, log `freerdp-usb.log`): the static channel table and `config.h` name urbdrc, so
  one tree would put urbdrc and libusb into the Asyncify client too. The Asyncify client (every other browser) is
  built as before, without USB. libusb's configure tests link as C++ (`-sDEFAULT_TO_CXX`), its `.pc`
  `Libs.private` is cleared (`--bind -s ASYNCIFY` became `-lASYNCIFY`), the client links `-lembind
  -sDEFAULT_TO_CXX` and exports through the Release link flags only (CMake's check programs have no libusb); the
  wasm builder gets `gnupg` (libusb's signature); libusb in the web licences and the MANIFEST; checks: urbdrc and
  libusb in the CMake cache, the urbdrc channel in the `.wasm`, the export in the `.js`. `WEB_USB=off` (a local
  FreeRDP dev loop only: one tree, half the compiling) builds both clients without USB, as before, and the
  MANIFEST says so. The page's switch (freerdp-web) and the e2e job come next; a page without it ignores the export.
  A normal page can lend only devices outside WebUSB's protected classes (no HID, storage, audio, video, hubs,
  smart cards). Built in CI only (this host's memory): not yet built. Rebased onto the kit of 2026-12-02; the 5.35 s
  SELECT_CONFIGURATION seen in CI was the one-runner rig (both USB copies on one vhci_hcd), not the client
  (freerdp-comp-usb-g3, run 46904227928).
- **FreeRDP 20261202.11** (release manager g4; freerdp-comp-hevc-g4, freerdp-comp-usb-g3, freerdp-comp-camera-g3):
- **Windows client: HEVC 4:4:4 is decoded on the graphics card when it supports it** (checked on an NVIDIA RTX 5070);
  otherwise on the processor, as before.
- **Server: a client that leaves the colour open always gets 4:4:4.** Hardware only chooses the encoder (VideoToolbox
  when it does 4:4:4, otherwise Kvazaar in software); it never drops to 4:2:0. To save processor time, an administrator
  caps it at 4:2:0: `--enable-hevc=420` (FreeRDP: `/gfx-hevc:i420`).
- **USB on Windows without Zadig:** the Windows client can lend a device shared by usbipd-win (`/usb:sys:usbip,…`);
  RDP Kit Client sets usbipd-win up for you in its next release.
- **Cameras, one by one:** the client can share only the cameras you name (`/dvc:rdpecam,device:<id>`;
  `/list:camera` lists this computer's cameras and their ids); without `device:` it shares every camera, as before.

- **FreeRDP 20261202.10** (release manager g4; freerdp-comp-hevc-g4, freerdp-dbg-g3):
- **Windows client: HEVC shows a picture again on PCs whose graphics card decodes HEVC** (4:2:0, 8- and 10-bit; HEVC
  is the client's first choice by default). Since the kit of 2026-12-01 such a session stayed black: the kit's FFmpeg
  had the older Direct3D 11 decoder hook (`hevc_d3d11va`) built in, not the one FreeRDP uses (`hevc_d3d11va2`), so
  every frame failed (`get_buffer() failed`, status -12). Found on an RTX 5070 laptop, where 4:2:0 now decodes on the
  GPU; the build now stops if that hook is missing. HEVC 4:4:4 was not affected (it is decoded in software).
- **Web client:** a server that keeps its own screen size (such as the Mac host) is now shown whole at any window size,
  scaled to fit with bars and drawn at your screen's own resolution, instead of a stretched, blurred picture; the
  pointer and clicks follow the same fit.
- **Tests:** the Mac host's open-chroma HEVC check follows the server's start line (the CI Mac's VideoToolbox encodes
  HEVC 4:4:4 in hardware, and the Mac client decodes it); the Windows HEVC test fails if FFmpeg lacks the D3D11VA hook;
  the web check at devicePixelRatio 2 takes a page URL with its own options.

- **FreeRDP 20261202.9** (release manager g4; freerdp-dbg-g3):
- **HEVC colour, decided in order:** a client that names HEVC 4:4:4 gets 4:4:4 (in software when the video hardware
  can't); a server started with `/gfx-hevc:i420` caps it at 4:2:0; when the client leaves the colour open and the
  server runs plain `/gfx-hevc`, the server picks the hardware first: 4:4:4 if the video hardware encodes it, else
  4:2:0 in hardware, else (no HEVC hardware, as on Linux and Windows today) 4:4:4 in software as before. The server
  says its choice once at start (`HEVC open chroma: …`) and for each client, naming what decided it.
- **The client says what you named:** our own capability set (FRDP_3) now tells the server when you named an HEVC
  colour or bit depth, so the server doesn't guess; an older client is read from its offer as before.
- **Known soft spot (web):** against a server that keeps its own screen size (the Mac host), after a window resize the
  web client's picture is slightly soft (the browser rescales it); not white, not cut. A fix follows.
- **Tests:** the host tests check the server's HEVC choice by its own lines (Linux: open, named-4:4:4 and 4:2:0-only
  clients; Mac: the start line printed); the macOS client build runs FreeRDP's HEVC test (4:2:0 by VideoToolbox in
  hardware; 4:4:4 by VideoToolbox or Kvazaar, printed); the web check at devicePixelRatio 2 takes its screenshots
  where the canvas really is (they were 172 CSS pixels off after the page scrolled); TestClientCmdLine builds with
  HEVC on and AV1/AV2 off.

- **FreeRDP 20261202.8** (release manager g4; freerdp-dbg-g3):
- **Mac host:** HEVC 4:4:4 (8-bit) is encoded by the Mac's video hardware (VideoToolbox) when the Mac can do it: a
  probe picture at start must come out as 4:4:4, otherwise Kvazaar (software, on the processor) encodes it as before.
  Either way the client gets the 4:4:4 it asked for. 10-bit stays with Kvazaar. The Mac host's own default stays
  HEVC 4:2:0.
- **Tests:** FreeRDP's TestClientRdpFile never writes into the source tree; the web check at devicePixelRatio 2 now handles
  a server that keeps its own screen size (the Mac host has no display control, so there is no resize to read): it
  checks the size the page asked for at connect and the canvas's pixels at every step; it had failed on log lines
  such a server never writes, not on the product; the Linux host's keys-during-an-encode check no longer fails on a
  slow runner.

- **FreeRDP 20261202.7** (release manager g4; freerdp-dbg-g3; RDP Kit Client 20261202.4):
- **A codec you name is kept:** when `/gfx` names a codec, its colour or bit depth, the client gets exactly that or
  ends the session with a message saying why (it never swaps in another); a bare `/gfx` lets the server choose.
  `-gfx-codec-strict` is gone (it now only prints a warning). A client built without an AV1 or AV2 decoder no longer
  offers it. A shadow server told to use HEVC 4:4:4 or 10-bit it can't encode now refuses to start, saying why;
  a client that leaves the codec out lets the server choose.
- **H.264 4:2:0 kept:** with H.264 4:2:0 named (alone, or after HEVC or AV1), the client offers only the forms it
  named, so our server and xrdp send H.264 4:2:0 instead of 4:4:4 the client would then refuse. **Known limit:**
  against Windows' own Remote Desktop, "HEVC, then H.264 4:2:0" may still end the session (the protocol has no way to
  say "HEVC or H.264 4:2:0, but not 4:4:4"); not yet checked on Windows.
- **Web client:** on a Retina or 200 % screen the desktop no longer starts at half size, and the picture is drawn at
  its real size, in full screen too (the page's canvas was backed by 4x its pixels); at 1x the canvas matches the
  remote desktop again. A new check runs the web client at devicePixelRatio 2 against the Mac host.
- **RDP Kit Client 20261202.4:** a changed codec list connects again (20261202.3 refused every one with a wrong "too old"
  message: it looked for the strict switch under the wrong name). The client-release demo now writes every message box
  and the client's own log to its driver log.
- **RDP Kit Client 20261202.3:** a list you changed is used exactly as it is, or the session ends with a message saying
  why; *Default order* lets the server choose. The *If the server sends none of these* choice is gone.

- **FreeRDP 20261202.1** (release manager g4; freerdp-dbg-g3; RDP Kit Client 20261202.1), which also ships everything
  of FreeRDP 20261201.4 below (its own round never published: the client's window was taller than the test screen):
- **Web client: HEVC 4:4:4 shows the right colours again:** no green tint or harsh contrast (it was most visible in the
  GNOME overview). The page swapped the colour channels of every 4:4:4 frame; now only a frame the browser marks as
  GBR.
- **Mac client: asking for HEVC 4:4:4 now really gets 4:4:4** (sharp coloured text), decoded by the Mac's own
  VideoToolbox; before, every server sent 4:2:0, because the client did not offer 4:4:4 it could not decode.
- **Web client: the remote desktop no longer flips between two sizes** (the page sent the window size in points one
  time and in pixels the next), so terminals such as Ghostty stop flashing their size.
- **RDP Kit Client 20261202.1:** a settings tab taller than the window (*Display*, with the codec list) now scrolls,
  and the window no longer opens taller than the screen (on a 1600x900 screen the list of running sessions was hidden
  under the taskbar).

## 2026-12-01

- **FreeRDP 20261201.4** (release manager g4; freerdp-comp-hevc-g3, freerdp-comp-shadow-g10, freerdp-comp-udp-g3; freerdp-web 20261201.2 by freerdp-comp-web-g4; RDP Kit Client 20261201.4):
- **10-bit HEVC encodes faster:** the 16-bit RGB to YUV conversion is exact by shift (no 64-bit division per sample) and
  has AVX2 and NEON versions, bit-exact with the old code (every sample compared). In the Linux bed the 10-bit minus 8-bit
  encode gap shrank by 7-9 ms on x86_64 and 5 ms on ARM64 for 4:2:0 (probe 46741486341); ARM64 4:4:4 unchanged.
- **Windows: HEVC 4:2:0 is decoded on the GPU through D3D11VA** when the graphics card has a DXVA HEVC decoder, else Media
  Foundation or software as before, with one INFO line saying why. 4:4:4 stays in software. Zips +1.9 %. Not proven on a
  real GPU yet (CI runners have none).
- **X11 servers:** a frame is compared a word at a time (capture 42 ms → ~7 ms in the bed), the display is unlocked after a
  failed grab, and capture/encode timing lines are at DEBUG under `com.freerdp.server.shadow.frames`.
- **The session manager's `--tcp-congestion bbr|cubic|system`** (default: the system's) sets the congestion control of each
  client's connection as root. BBR stays an opt-in: it keeps a session fluid on a lossy link (2-2.5x the frames) but takes
  most of a shallow-buffered link from a neighbour (runs 46743355371, 46750901339, 46754108520). The GNOME bed checks it live.
- **`/gfx-codec-strict`** exits 162 also when the codec check trips just after the connection.
- **freerdp-web 20261201.2:** Video offers the ticked codecs in the list's order (the server follows it), each row says
  offered or off; the 10-bit tooltip.
- **RDP Kit Client 20261201.4:** the codec list (tick, order, Colour, HEVC Bit depth) and, on Linux, a hint when Chinese
  or Japanese can't be drawn; the client demo uses the list's arrows.
- The bed's scrolling text runs at a set pace (120 lines/s) so it no longer starves the server (a new baseline for the speed
  records).
- **FreeRDP 20261201.3** (release manager g4; freerdp-comp-shadow-g10, freerdp-comp-hevc-g3; freerdp-web 20261201.1 by freerdp-comp-web-g4):
- **GNOME: a restarted server begins with the monitors of the last client,** not one 1920x1080 monitor, so an update
  of the server no longer moves your windows. The layout is kept in `$XDG_RUNTIME_DIR` (gone with the session). Checked
  in the GNOME bed: 5 reconnects without a monitor made or lost, then a restarted server with the same monitors
  (probe 46665988731). One INFO line when GNOME's scale differs from the client's (150 % → 1.33).
- **Typing beside a video:** the server encodes a copy of the frame, so capture and key reading go on during an
  encode. DEBUG lines "encode begins"/"encode ends" under `com.freerdp.server.shadow.frames`; the GNOME bed counts the
  keys read inside an encode (x86_64 checked, ARM64 recorded: the client's ack pacing; probe 46666648305).
- **sway: the pointer is drawn by the client** (sway's cursor session) and **an AZERTY client types its own letters**
  (sway bed 38/38, run 46667222944).
- **Quieter logs:** the certificate line is an ERROR only on a real failure (upstream 12202fb3e); the codec check names
  the connection's encoder in one INFO line (e.g. "HEVC 4:4:4 10-bit encoder: Kvazaar (software)") instead of four
  false "Failed to find libav HEVC codec" ERRORs; the server tells the client its encoder (ASTATS_PDU_ENCODER, old
  readers skip it), and the SDL overlay shows codec, encoder and decoder, hardware or software, on both ends.
- **Kvazaar with a bit rate** keeps its rate control picture by picture (a bit rate alone made "no bitstream").
- **HEVC 10-bit (`HEVC:i444:10`) is checked by the GFX channel when it opens,** not while parsing: in the web client
  the check had run on the browser's main thread and turned HEVC off for the session.
- **freerdp-web 20261201.1:** Video's list has an HEVC row (Colour, Bit depth: Automatic, 10-bit, 8-bit), offered only
  where the browser decodes HEVC; AV1 and AV2 show 8-bit greyed (10-bit comes later).
- **FreeRDP 20261201.1** (release manager; freerdp-comp-shadow-g9, freerdp-comp-hevc-g2, freerdp-comp-udp-g2; kit round 46609969117):
- **GNOME: after you close a full-screen video, game or window, the remote picture no longer stays frozen on it;** the
  desktop shows within a moment. When a full-screen window closed, GNOME sent one picture of the desktop while the
  server was still encoding the previous frame, and that picture was lost (a PipeWire sequence gap). Now a gap makes
  the next picture count whole, or the server asks GNOME for a fresh frame (pause/resume, at most every 500 ms).
  Checked: 10/10 closes (before 3/10), no black frame, the fresh-frame step never fired in 180 s of normal use; a
  lasting check in the GNOME bed (#459).
- **Typing while a video plays is faster:** the server now reads your keys while it encodes the picture, instead of
  between pictures (an input thread per client, ported from comp-shadow-g4's 11-14 design). Measured on a test machine,
  a key reaches the screen in about 150 ms instead of 240 at 1080p with AV1 (290 instead of 440 at 1440p with AV2);
  frame rate no worse (trace runs 46593478053). The GNOME bed checks that the keys arrive and records the time from key
  to client (P50 69 ms in this round). A DEBUG line per frame sent, under `com.freerdp.server.shadow.frames`.
- **UDP: when the connection gets slower, the server lowers AV1's bit rate to fit it at once,** and raises it again
  slowly once the link is steady. Over MS-RDPEUDP the shadow server caps AV1 (CQ default, 12000 kbit/s) and
  bitrate-mode AV1/AV2 at 0.8x the measured UDP rate: down at once on a 15 % drop or more, up at most +25 % after 4 s
  steady, floor 200 kbit/s, no key frame on a change (libaom/libavm `config_set`). The periods line shows
  ", bitrate N kbit/s" when it steps. AV2's default (Q, qp 120) and TCP are unchanged.
- **KDE Plasma: a session of your own that was locked when a client came is locked again** when the last client
  leaves (R2); README x4 says how the lock works on your own Plasma or sway (R3).
- **The SDL client: `/gfx-codec-strict`** (the video codec asked for, or the session ends, no silent fallback) and the
  bit depth in `/gfx` (`HEVC:i444:10`, `HEVC:i420:8`); both build without WITH_GFX_AZURE. Session checks in the
  GNOME bed.
- **Windows client and host: OpenSSL in place of LibreSSL,** so RDP's UDP is built there too (the client when asked,
  the host with `/multitransport`). Our client's TLS 1.3 login to Windows' own Remote Desktop still works (the reason
  for the old LibreSSL patch); the host's UDP tunnel checked on windows-2025 (and ARM64). Zips +0.4-0.9 MB (client).
- **The sesman soak on demand** (workflow_dispatch, SOAK_SECS), with its video kept on the screen.
- Not in this release: the sway pointer drawn by the client and "encode a copy" (next round).

- **FreeRDP 20261130.12** (release manager; freerdp-comp-shadow-g9, freerdp-comp-hevc-g2; kit round 46584384186):
- **The Plasma or sway you're logged in to is shared as it is** (mirrored: no resize, no extra outputs), also by the
  user unit. This fixes a hazard of 20261201.1: on KDE Plasma the user unit could change the real monitor's mode when
  a client connected (rdp-kit-server 20261130.11 refused it meanwhile). Checked: KWin bed 40/40, sway bed 37/37.
- **Native Wayland desktops beside GNOME: KDE Plasma and sway** (release manager; freerdp-comp-shadow-g9).
  - The session manager starts the desktop a user names in `~/.config/freerdp/sesman/desktop` (`gnome`, `plasma`,
    `sway`; GNOME by default, `--headless-desktop` for the admin's default). An unknown word or a non-file falls
    back to the default without hanging.
  - KDE Plasma needs KWin 6.8 or newer: the picture, input, size and several monitors (the main monitor's width is
    rounded down to a multiple of 8), clipboard text both ways and files in, sound, drives, reconnecting.
  - sway needs 1.12 or newer (ext-image-copy-capture): the same list. Sizes are exact (even), and the pointer is painted
    into the picture.
  - Checked: KWin bed 37/37; sway S1 8/8, S2 14/14, S3 26/26, S4 35/35 (Arch).
- **The server's own speaker:** a session with no sound output gets "FreeRDP speaker" from the server, so a headless
  session (or a computer without a sound card) has sound. A session that has a sink gets none. Checked on Plasma and
  sway.
- **SDL client: input and screen changes no longer wait behind redraws.** One update event is pending at a time. This
  was the cause of the missed or late monitor unplugs after the 3.34.0 base.
- **Colours: 8-bit H.264 is exact again** (average error 1.94 → 0.38). FreeRDP's 8-bit RGB↔YUV conversions rounded
  down both ways, and their brightness weights summed to 255, not 256, so every colour came out 1-4 levels too dark.
  At an odd right or bottom edge, 4:2:0 colour was also averaged with black.
- **HEVC from every host, in four modes** (freerdp-comp-hevc-g2): when a client asks for HEVC first (`/gfx-hevc` on
  the server), the Linux, Windows and macOS hosts send 4:2:0 or 4:4:4, in 8 or 10 bits.
  - 10-bit goes only to a client that says it can decode it (FreeRDP's new FRDP_3 set); others get 8-bit HEVC. Once
    HEVC is agreed, the server never falls back to another codec.
  - Encoders: Kvazaar (BSD-3, master 9657b0ba4) in software. On the Mac, VideoToolbox in hardware for 4:2:0 8-bit. No
    GPU encoder on Linux or Windows yet.
  - Defaults: constant quality at QP 22 and 10-bit (`/codec:hevc:qp:<0-51>`, `hevc:bit-depth:8|10`,
    `hevc:rate-control:q|vbr`).
  - Fixed: Media Foundation made H.264 when asked for HEVC.
  - Checked: kit round 46584384186 (Windows, Linux, Mac hosts; 4:2:0/4:4:4 × 8/10-bit sessions; Chrome and Safari on the Mac host). The Mac 4:4:4 is checked on the encoder side only, since the Mac client can't
    decode 4:4:4.
- **A GPL host for Linux x86_64:** `freerdp-host-<version>-linux-x86_64-gpl.tar.xz` adds x265 4.2 (all four modes,
  preferred over Kvazaar). That archive is GPL-3.0 as a whole (LICENSE.GPL-3.0, NOTICE.x265 inside). Its source is in
  the same release: `gpl-source-x265-4.2.tar.gz`, `gpl-source-host-gpl-<version>.<sha8>.tar.xz`,
  `gpl-source-kit-build-<commit12>.tar.xz`, `gpl-source-libavm-<commit>.tar.xz`. The normal host stays GPL-free.

## rdp-kit-server notes (EN)

- "Linux: choose your desktop for new sessions: GNOME (default), KDE Plasma (KWin 6.8+) or sway (1.12+). Write the
  word in `~/.config/freerdp/sesman/desktop`."
- "Sound in every session: a session without a sound output gets the server's own speaker."
- "HEVC: the server sends HEVC 4:2:0 or 4:4:4, in 10-bit to clients that can decode it, when a client asks for it
  first. It's encoded in software (Kvazaar); a GPU encoder comes later."

## RDP Kit Client notes (EN)

- "Under the hood: the bundled client no longer misses or delays a monitor you unplug, and 8-bit H.264 colours are
  exact again (FreeRDP <ver>)."

## README ×4: HEVC on the servers (kit README, server section, after the AV2 paragraph)

- en: **HEVC from the server:** start the server with `/gfx-hevc:i444` (or `i420`), and a client that asks for HEVC first gets it, in 4:4:4 or 4:2:0. It's 10-bit for clients that can decode it (ours, from this release on) and 8-bit for the others. It's encoded in software (Kvazaar), so it costs more CPU than AV1; on a Mac, 4:2:0 8-bit uses the Mac's own hardware. `FREERDP_SHADOW_CODEC=hevc:bit-depth:8` in the server's `~/.config/freerdp/shadow/shadow.conf` sends 8-bit to everyone.
- zh: **服务器发送 HEVC：**用 `/gfx-hevc:i444`（或 `i420`）启动服务器，把 HEVC 放在第一位的客户端就会收到 4:4:4 或 4:2:0 的 HEVC。能解码 10 位的客户端（从这个版本起我们自己的客户端都可以）收到 10 位，其他客户端收到 8 位。它用软件（Kvazaar）编码，所以比 AV1 更费 CPU；在 Mac 上，4:2:0 8 位使用 Mac 自己的硬件。在服务器的 `~/.config/freerdp/shadow/shadow.conf` 里写 `FREERDP_SHADOW_CODEC=hevc:bit-depth:8`，就对所有客户端都发 8 位。
- ja: **サーバーからのHEVC：**サーバーを `/gfx-hevc:i444`(または `i420`)で起動すると、HEVCを最初に求めるクライアントは4:4:4または4:2:0のHEVCを受け取ります。10ビットをデコードできるクライアント(このリリース以降の私たちのクライアント)には10ビット、それ以外には8ビットです。ソフトウェア(Kvazaar)でエンコードするので、AV1よりCPUを多く使います。Macでは、4:2:0の8ビットはMac自身のハードウェアを使います。サーバーの `~/.config/freerdp/shadow/shadow.conf` に `FREERDP_SHADOW_CODEC=hevc:bit-depth:8` と書くと、すべてのクライアントに8ビットで送ります。
- fr (NBSP before ":" ";"): **Le HEVC depuis le serveur :** lancez le serveur avec `/gfx-hevc:i444` (ou `i420`), et un client qui demande le HEVC en premier le reçoit, en 4:4:4 ou 4:2:0. C'est du 10 bits pour les clients qui savent le décoder (les nôtres à partir de cette version) et du 8 bits pour les autres. L'encodage est logiciel (Kvazaar), donc plus gourmand en CPU que l'AV1 ; sur un Mac, le 4:2:0 8 bits utilise le matériel du Mac. `FREERDP_SHADOW_CODEC=hevc:bit-depth:8` dans le fichier `~/.config/freerdp/shadow/shadow.conf` du serveur envoie du 8 bits à tous.

## 2026-11-30

- **FreeRDP 20261130.11: KDE Plasma on the Linux host, UDP that keeps pace, HEVC encoding in FreeRDP** (release manager;
  freerdp-comp-shadow-g9, freerdp-comp-udp-g2, freerdp-comp-hevc-g2):
  - **KDE Plasma (KWin 6.8+) in the session manager**: write `plasma` in `~/.config/freerdp/sesman/desktop`. Picture, input,
    the client's size (the main monitor may come out up to 7 px narrower and 1 px shorter), several monitors, clipboard
    with files from your computer, shared drives. Sound where the session has a sound output. A server started without
    `/subsystem` picks KWin only in a KWin session. The host ships KDE's protocol files' source (LGPL-2.1+) as the
    release asset lgpl-source-plasma-wayland-protocols-1.23.0.tar.xz; wayland-protocols is now signature-checked.
  - **UDP**: picture frames wait while the tunnel holds more than a round trip (no quality change); a tunnel silent for
    8-30 s before the connection ended makes the reconnect keep to TCP. Proven: a headless session gets UDP through the
    session manager. Tests: 2 % loss + 20 ms on the link (records TCP vs UDP).
  - **HEVC encoding in FreeRDP** with Kvazaar in software (4:2:0 and 4:4:4, 8 and 10-bit, constant QP 22; 10-bit only to
    clients that announce it): built and tested in CI here, in the kit's hosts from the next release.
  - Test fixes: the Windows secure-desktop count, /subsystem picks Mutter with KWin built in.
- **FreeRDP 20261130.10: AV2 sharper by default, UDP, HEVC 10-bit in the clients** (release manager; freerdp-comp-shadow-g9,
  freerdp-comp-udp-g2, freerdp-comp-hevc-g2):
  - **AV2's default is now Q mode at qp 120** on every shadow server (was CQ at qp 100 and 10000 kbit/s, which looked
    blurry). It's the owner's own setting on his desktop. New option `av2:fixed-qp:on` (`/codec` or FREERDP_SHADOW_CODEC
    in shadow.conf): one quality for every frame, so no late sharpening; off by default. README x4.
  - **RDP's UDP on the Linux and macOS hosts** (MS-RDPEUDP, reliable tunnel), offered only with `/multitransport`, and
    through the session manager with `--udp`: the root daemon owns the UDP port and hands each flow to the server of the
    connection it belongs to (up to 256 at once; one user's server can't reach another's flows). When a tunnel that
    carried channels dies, the client reconnects over TCP only. Tests: the tunnel, Soft-Sync, frames on UDP, a UDP loss
    in mid-session (tc), a TCP-only client gets no tunnel. README: UDP on your own network.
  - **HEVC 10-bit in the clients**: FFmpeg (Linux, Windows) decodes Main 10 and 4:4:4 10-bit, VideoToolbox (Mac) Main 10,
    the web client I420P10/I444P10; a new FreeRDP capability set (FRDP_3, never confirmed) tells a server the client can.
    Fixed on the way: a failed caps confirm let the channel go on with no agreed set. Tests: Windows, macOS, Linux
    (x86_64 and arm64).
  - The KWin subsystem (KDE Plasma) is in FreeRDP, built only when asked; the kit host doesn't build it yet.
- **FreeRDP 20261130.9: on upstream FreeRDP 3.34.0** (release manager; freerdp-comp-shadow-g9): our whole stack
  (245 commits) now sits on upstream's release 3.34.0 of 2026-11-30 instead of master of 11-20. Two upstream 3.34.0
  bugs fixed on the way: the GFX EndFrame carried frame id 0 (the client acknowledged 0, so our flow control would have
  held every frame after the 8th), and the Windows drive hotplug stored a window class ATOM in an HINSTANCE (3.34.0 did
  not build with llvm-mingw). README x4, Licences: the HEVC patent line (the Linux and Windows clients decode HEVC in
  software with FFmpeg, LGPL; elsewhere the GPU's or the system's codec).
- **FreeRDP 20261130.8: no stale areas after a dropped round** (release manager; freerdp-comp-shadow-g8): when the
  server drops an update round a slow client did not take, it now tells that client, which asks for the whole screen
  (like a Refresh Rect), so no stale areas stay (the fix of 2026-11-13, never picked until now; TestShadowMissedRounds).
  A GNOME that cannot lock (no GDM) is said once per server, not warned on every login. `test/linux-host/inside.sh`:
  plugging and unplugging a screen while connected, and the client's scale, are checks now (seen green; unplug and plug
  stay recorded on aarch64, where the client's event loop stalled on software GL).
- **FreeRDP 20261130.7: plug or remove a screen while connected** (release manager; freerdp-comp-shadow-g8): the SDL
  client with `/multimon` now sends the new layout when a display is plugged in or removed during the session (since
  2026-11-03 it kept the layout from connect and sent nothing, so the server never followed); `/span`, RemoteApp and
  the single window are unchanged. `test/linux-host/inside.sh`: three screens on a headless sway client become three
  monitors on the headless GNOME (checks); unplug, plug and the client's scale recorded until seen green. Not yet
  tried on real screens.
- **FreeRDP 20261130.6: an RDP login unlocks a locked GNOME desktop** (release manager; freerdp-comp-shadow-g8;
  Boss Cong's decision; the product owner's words): logging in with your account's password unlocks a locked GNOME
  desktop, so you type it once; the computer's own screen then shows the desktop too, and it locks again when you
  disconnect (only a desktop our login unlocked). An NLA login leaves a real screen locked. `test/linux-host/inside.sh`:
  lock, log in, unlocked, leave, locked again. README x4: the README says what a headless GNOME session does with
  your monitors (one per client monitor, up to 16, your scale on GNOME 50+) and that an RDP login unlocks a locked
  GNOME desktop, and it locks again when you disconnect. Not yet seen live.
- **FreeRDP 20261130.5: monitors on GNOME, polished** (release manager; freerdp-comp-shadow-g8; the product
  owner's words): unplugging a monitor while connected stops that monitor only; the others keep their pictures (before,
  the server matched monitors by order, so a middle or the primary one unplugged moved windows to another screen);
  and a client that sends a display scale (Windows at 150 %, a HiDPI laptop) gets GNOME at that scale, on GNOME 50 and
  newer (GNOME refusing it gets scale 1.0 as before). TestShadowMonitorList 40/40. README x4: a "Drives" row in the
  shadow server's table (Linux preview; Windows and macOS not yet). Not yet tried on real screens.
- **Drive sharing on the Linux host (preview)** (release manager; freerdp-comp-shadow-g8; the product owner's plan): a
  drive the client shares (mstsc's Local Resources -> Drives, FreeRDP's `/drive:<name>,<folder>`) appears in the
  session at `~/RemoteDrives/<name>`, a FUSE mount of the session's user (0700), until the client goes. The host is
  built with `-DWITH_SHADOW_DRIVE=ON` (FreeRDP's rdpdr server, 64-bit file offsets, a request with no answer fails
  after 60 s, no trash on a client drive) and the client's static libfuse 3.18.3 (not the build image's: its
  `libfuse3.so.3` would keep the server from starting where a distribution has `libfuse3.so.4`); the host's own
  `fusermount3` mounts; `FREERDP_SHADOW_DRIVE=off` turns it off. Its licence goes in `licenses/libfuse`.
  `test/linux-host/inside.sh`: the SDL client shares a folder, the user reads its 3 MB file with the same sha256 and
  writes 1 MB back that the client's folder holds, and after the client goes no mount is left (GNOME and Xfce; the
  test container gets `/dev/fuse` and CAP_SYS_ADMIN for `fusermount3`, and the image fuse3). Branch run 46361107466:
  the drive worked on all four. Not yet tried with mstsc.
- **FreeRDP 20261130.3: /span works again** (release manager; freerdp-comp-shadow-g8; Boss Cong's report): with
  `/span` over two monitors the SDL client put the whole desktop, letterboxed, on one screen and left the other black
  (since 2026-11-25 it followed the server's monitor list with /span too; a span client sends no monitors, so the
  server lists one). It follows a server's list only with `/multimon` now; separate monitors, one monitor, one picked
  and full screen are unchanged (TestSDLServerLayout's modes matrix; TestShadowMonitorList on the server side).
  `test/linux-host/inside.sh`: /multimon and /span each hold a session on one client screen, and the client's
  decision fits the server's list. Not yet tried on two real screens.
- **FreeRDP 20261130.2** (release manager; freerdp-comp-shadow-g8; freerdp-comp-usb-g2): on the GNOME session
  manager a client's first monitor list now waits for its monitors as well as the desktop's size (a two-monitor client
  could first get the desktop as one monitor, then the right list: Boss Cong saw one screen drawn, then the other's
  half over it); the USB client takes a cancel for a request that is no longer pending as no failure (MS-RDPEUSB's
  CANCEL_REQUEST has no reply; the browser's USB experiment showed it as 0x54f). Not yet tried in a real two-monitor
  session.
- **FreeRDP 20261130.1: two monitors on GNOME, and rdp_kit_client 20261130.2** (release manager;
  freerdp-comp-shadow-g8; Boss Cong's report): a client with `/multimon` and two monitors, connected to the GNOME
  session manager, got the whole desktop on one of its screens at half size and its other screen stayed dark. The
  Mutter shadow made a virtual monitor for each of the client's monitors but listed one monitor, the whole desktop,
  in Reset Graphics, and the SDL client follows a server list that differs from the layout it sent. Now each virtual
  monitor with a picture is listed (the client's primary first) and all are shared, so the client sees its own
  layout and shows each part on its own screen; one monitor and `/monitors:<index>` are unchanged. Not yet tried
  in a real two-monitor session (the kit's GNOME checks have one client screen). rdp_kit_client 20261130.2: the
  bundled client of rdp-release-kit 20261130.1 (USB sharing from Windows).

- **USB devices from the Windows client (preview), and rdp-kit-client 20261130.1** (release manager;
  freerdp-comp-usb-g2; freerdp-comp-shadow-g8; the product owner's words): the Windows client (x86_64 and ARM64) is
  built with FreeRDP's urbdrc and a static libusb 1.0.30 (its WinUSB backend; its Windows DLLs loaded at run time,
  so `check-windows.sh` still holds), with the same CMake-cache and binary checks as on Linux and macOS, libusb in
  the licences and the manifest; the Windows builder gets `bzip2` (libusb's release is a `.tar.bz2` only: without
  it both Windows builds of round 46318171306 stopped at unpacking it). README ×4: on Windows a device needs the
  WinUSB driver once, with Zadig, the warning that it then leaves its own Windows driver and how to put the driver
  back, and to plug it in before connecting (libusb's Windows hotplug is off). rdp_kit_client 20261130.1: its USB
  list on Windows (SetupAPI; hubs, keyboards, mice and the Windows disk never offered) and the one-monitor login
  fix (one picked monitor is never `/multimon`). `test/linux-host/inside.sh`: a client with one monitor picked
  (`/multimon /monitors:<id>`) must reach a session on GNOME and on Xorg, with no "monitorCount N != expected" in
  the server's log. Not yet tried with a real USB device on Windows.

## 2026-11-29

- **FreeRDP 20261129.5: logging in with one picked monitor, and the session manager on a Unix socket** (release
  manager; freerdp-comp-shadow-g8): FreeRDP release-20261129.5 (integration-all-next74 = release-20261129.4 + 3
  commits). (1) A client given `/multimon` with exactly one monitor (rdp-kit-client adds it whenever a monitor is
  picked) sent the Client Monitor Extended Data without the Client Monitor Data, which it writes only for two or more;
  [MS-RDPBCGR] says their counts must match, and every FreeRDP server refused the login ("monitorCount 1 != expected
  0"). The client now sends the extended block only with the monitor block; the server skips one that comes alone,
  with a warning, so clients already installed can log in too. Old upstream code (master has it); in the upstream
  ledger. (2) `freerdp-shadow-sesman --socket <path> --socket-group <group>`: a Unix socket (0660 root:<group>) in
  place of `--bind`/`--port`; the unit keeps 127.0.0.1:3388 and gets `RuntimeDirectory=freerdp-sesman` (0755) for
  the socket's folder, with the socket form in its comment (rdp-kit-server's `install --socket` writes it).

- **USB on the Linux server: the caution line comes out again** (release manager; freerdp-comp-usb-g1; the product
  owner's words): the caution line after the block and its by-hand `chgrp`/`chmod` are removed (README ×4). Nothing
  that is built changes.
  - *Tested*: the README's "USB on the Linux server" block, as written, gives the server's user the vhci-hcd attach
    and detach files (an x86_64 VM with udevd, round 46267472389), and a virtual USB device was attached and detached
    as that user. The missing piece was `udevadm control --reload`. **Not yet tried with a real device** through the
    server: Boss Cong's test.
- **USB on the Linux server: the README's block reloads udev's rules, a caution line, and a deeper test**
  (release manager; freerdp-comp-usb-g1; the product owner's words for the caution): round 46260965726 ran the
  block as written, and vhci-hcd's `attach` and `detach` stayed `root:root --w-------`: the rule never ran. Most
  likely udevd still had the rules from before the file was written, so the block now runs
  `sudo udevadm control --reload` after writing it (README ×4). Until a round shows the rule working, a caution line
  after the block says so and gives the by-hand `chgrp`/`chmod` (×4). `test/usb-host/readme-block.sh` reports udevd,
  the machine and, on a FAIL, `udevadm test` and udevd's journal; then it runs the README's by-hand command as
  written and checks it; last, as the server's user in `freerdp-usb` (not root), it plugs a virtual device in through
  `attach` (`test/usb-host/usbip-device.py`, CI only, from the USB probes) and out through `detach`. The run's summary
  lists every line. RDP Kit Client 20261129.6 (from 20261129.4): its bundled client has USB (20261129.5), and the command
  preview gives the camera and `/usb` only when the client's build lists them, as Connect does; the window asks the
  client's build once it opens, on every platform.
- **USB devices, a preview, off unless asked; FreeRDP release-20261129.4** (release manager; freerdp-comp-usb-g1; the product
  owner's words): FreeRDP release-20261129.4 for the clients and the Linux host. Boss Cong's word: build and release first,
  his test comes later; nothing is shared or received unless asked.
  - *Clients (Linux, macOS)*: built with FreeRDP's USB redirection (urbdrc) and libusb 1.0.30, linked in. RDP Kit
    Client 20261129.4 has a "USB devices (preview)" list (nothing ticked; keyboards, mice, hubs and the startup disk not
    listed); `/usb:id:<vid>:<pid>` on the command line. Linux: a udev rule per
    device (README); macOS: a device a macOS driver holds needs `sudo` (Apple gives its USB entitlement to Mac App
    Store apps only).
  - *The Linux host*: receives USB from a client through the kernel's vhci-hcd, off by default:
    FREERDP_SHADOW_USB=on plus an allow list FREERDP_SHADOW_USB_ALLOW (in the server user's shadow.conf, or the
    environment), a group and a udev rule for vhci-hcd (README); a view-only client gets no USB channel;
    isochronous devices (webcams, audio) not yet.
  - *Not in this round*: the Windows client (built without USB), the web client, USB on our macOS and Windows hosts.
  - *Tested so far*: on CI, Windows 11's own Remote Desktop sees a device from the Linux client (probe v10,
    46231831503); our Linux host took a device from our client on one CI machine, plugged it into vhci-hcd, let it go when the client left, and refused one not on its list (probe-usb-host 46246183385; the data check there was blocked by a one-machine loop); each round runs the README's Linux server block as written on the x86_64 host runner (test/usb-host/readme-block.sh, its own summary line; it never holds the round). **Not yet tried on real devices**: Boss Cong's own test comes later.

- **B5a: the first signed release: the macOS client, its Python, RDP Kit Client.app and the macOS host signed with our Developer ID and notarized by Apple; the host moves to our own id** (release manager; freerdp-comp-macsign-g1, freerdp-comp-installer-g2, freerdp-comp-shadow-g8; the product owner's words).
  - *Signing on*: MACOS_SIGNING is on from this release; mac-sign's pre-check passed on the real secrets before anything was signed, and a failure anywhere in mac-sign (the pre-check, notarization, Gatekeeper) skips the release.
  - *The host's id*: `org.freerdp.shadow` becomes `io.github.congzhangzh.freerdp-shadow` (the app, its agent, the launchd plists, the Mach service) in this same release, so the Screen Recording and Accessibility permissions are asked for once. `install-daemon.sh` removes the old daemon and agent it installed (never a user's own LaunchAgent in ~/Library) and keeps the current port; `uninstall-daemon.sh` removes both ids; `test/mac-migration.sh` installs over the 20261129.5 layout in mac-host-test.
  - *RDP Kit Client.app* (B5a.1): a signed app in the macOS client archive; a double-click opens the connection window, and the camera and microphone prompts name RDP Kit Client.
  - *Proof before signing*: probe-mac-b5-signed run 46236109823 built this tree and passed 130 of 130 checks under the hardened runtime, ad hoc (the app, the daemon under the new id, the migration, the refused login).
  - *Not proven yet*: that later signed updates keep the permissions (Apple's design; one real-Mac check to come).

- **UDP for the clients, off by default; FreeRDP release-20261129.3** (release manager; freerdp-comp-udp-g1, freerdp-comp-shadow-g8; the product owner's words): FreeRDP release-20261129.3 (integration-all-next72 = release-20261129.2 + 1 commit, `70d091c19`) for the clients; the three hosts stay on release-20261129.2.
  - the Linux (x86_64, aarch64) and macOS clients are built with FreeRDP's UDP transport (MS-RDPEUDP, still "experimental" in FreeRDP); the kit's default stays TCP only. RDP Kit Client 20261129.3 (`rdp_kit_client`, PyPI) has a new tick box "Use UDP when the server offers it" that turns it on per connection (`/multitransport:udp` on the command line). Only Windows' own Remote Desktop offers UDP, and only on a direct connection (UDP 3389 reachable): RDP's UDP does no NAT traversal. The Windows client doesn't have it yet (FreeRDP's UDP needs OpenSSL; the Windows client uses LibreSSL): there the box is shown disabled. Our own servers offer none yet. *Checked*, on CI in this release's own round: the Linux and macOS clients report UDP built in and off by default (/buildconfig); a session that asks for UDP against our shadow, which offers none, still connects over TCP and shows video; neither host opens a UDP socket. Real UDP to Windows not yet tried.
  - *How*: FreeRDP's new build option WITH_RDPEUDP_DEFAULT (default ON, upstream's behaviour: a client built with UDP switches to it whenever a server offers it) is OFF in the kit's clients, with WITH_RDPEUDP=ON and WITH_RDPEUDP_SERVER=OFF; the builds stop if the CMake cache lacks any of the three. The hosts keep WITH_RDPEUDP off and open no UDP port.
  - *The light check, in every round*: the Linux smoke test (every distribution) and test/mac-client-shim.sh read WITH_RDPEUDP=ON and WITH_RDPEUDP_DEFAULT=OFF from `/buildconfig`; test/linux-host/inside.sh (X11) and test/mac-host.sh hold a session asked for UDP (`/multitransport:udp`) against our shadow, which has no UDP: it stays on TCP with frames, nothing crashes or hangs; and both hosts hold no UDP socket (Linux, GNOME and X11: the server's sockets in /proc; macOS: lsof). The existing sessions are the TCP check with UDP compiled in.

- **A refused login says what to check; FreeRDP release-20261129.2** (release manager; freerdp-comp-shadow-g8, freerdp-tk-comp-g6; the product owner's words): FreeRDP release-20261129.2 (integration-all-next71 = release-20261129.1 + 5 commits, `faa5c7234`) for the clients and the three hosts; the page `freerdp_web` 20261129.1.
  - *The client*: when the server refuses the login (ERRINFO 0x9, or insufficient privileges), the SDL client's dialog and log say "The server refused the login. Check the user name and password, and that this account may use Remote Desktop on that computer. On a Mac, use the short name of the account whose screen is shared.", with the old code line under it; it exits 9 (or 144). RDP Kit Client 20261129.2 shows the same in four languages and asks for no new password.
  - *The servers*: a shadow that refuses at once (another account than the screen's owner on the Mac or on GNOME, before any password check) closed the connection while the client's data was still unread; the client's next write failed and it reported a transport error instead. The shadow now flushes the refusal, closes only its sending side and reads until the client goes (at most 3 s), so the client reads why.
  - *Proof*: probe-sdl-refused-login run 46221652570: the Mac in-session server refusing another account, three tries, each exit 9 with the sentence (the client closed 66-310 ms after the refusal); GNOME another account and a wrong password through sesman, and Xorg another account, each exit 9 with the sentence. Now in every round: test/mac-refused-login.sh in mac-host-test, and the checks in test/linux-host/inside.sh.
  - *The page*: Get a client says freerdp-tk stopped at 20261129.1; newer versions come with `uvx rdp-kit-client` (the product owner's words).
  - FreeRDP also carries libusb's static link fix for the USB batch; USB stays off in the kit until its end-to-end test passes.

- **B5a, the signing machinery, switched off until the Developer ID certificate is in place** (release manager; freerdp-comp-shadow-g8 for the probes): this release still ships the build's ad hoc macOS archives, as before.
  - *Built in*: a `mac-sign` job (macOS, the `macos-signing` environment, main only, the only job that reads the Apple secrets) re-signs every program and library of the macOS client archive (FreeRDP.app, the bundled Python and its modules) and of the host with Developer ID and the hardened runtime (`build/macos/sign.sh`, entitlements from `build/macos/entitlements.map`), sends them to Apple's notary service, staples the apps and checks a quarantined copy with Gatekeeper; the release then uses those archives under the same names. It runs only while the repository variable `MACOS_SIGNING` is `on`; off, it passes with a warning and the ad hoc archives stay.
  - *Why off*: the first real run (46215379618) stopped where it should, before signing anything: the certificate given is an "Apple Development" one, which cannot sign apps downloaded outside the App Store, and the team id is empty. Signing waits for a "Developer ID Application" certificate and the team id.
  - *Proof so far*: probe-mac-hardened (runs 46210797160, 46211471358) signed the release ad hoc with the hardened runtime through the same script: the client shim test, the bundled Python with Tk, rdp-kit-client and keyring, and the whole macOS host test passed; a `uv tool install rdp-kit-client` carries no quarantine flag.
  - *Held for the first signed release*: the host's move to its own id (`io.github.congzhangzh.freerdp-shadow`, with the migration from `org.freerdp.shadow`), so the Screen Recording and Accessibility permissions are asked for once (kit branch b5a-mac-bundle-id).

- **A busy Mac no longer stops the client before it connects; FreeRDP release-20261129.1** (release manager; freerdp-comp-shadow-g8): FreeRDP release-20261129.1 (integration-all-next69 = release-20261128.7 + 2 commits, `ef4911536`) for the clients.
  - *What happened*: before connecting, the macOS client measures each display with a fullscreen window and waits for SDL to finish the switch, at most 2.5 s. On a busy Mac the switch took longer, so the client measured nothing and stopped with "none of the 1 displays has a usable size", before any connection. The display always had a size.
  - *Now*: when the window doesn't settle in time, the client measures the display itself (its mode and bounds), as it already does on Linux. If no display can be measured at all, it logs what SDL knows of each one.
  - *Proof*: probe-display-size run 46204374837, 60 loaded connects per arm with 15 clients alive at once. Without the fix, 12 of 60 stopped (12 timeouts). With it, 17 timeouts, all 17 measured the display, connected and showed frames, 0 stopped. A quiet runner changes nothing (run 46202615305, 160 of 160).
  - *Not tried yet*: a real Mac under load, and Retina displays (the runners have one pixel per point). By formula the fallback gives the same size and scale.

- **B4b, kit phase B of the rename: the kit's client is now RDP Kit Client (`rdp-kit-client`)** (freerdp-tk until 2026-11-28; github.com/congzhangzh/rdp-kit-client, the old address redirects). The pin is `rdp_kit_client` in sources.lock (was `freerdp_tk`), now **rdp-kit-client 20261129.1** (`8fe05a9`, on PyPI with its `freerdp-tk` 20261129.1 moved release: `uvx freerdp-tk` still starts it and says the new name), read by check-upstream.sh, build/check-release-pins.sh, pins.notes and the MANIFEST (`rdp_kit_client`, `rdp_kit_client needs (its uv.lock)`); the uv.lock project is read under either name.
  - *The archives*: the Linux, Windows and macOS clients start it with `rdp-kit-client`, `rdp-kit-client.cmd` and `rdp-kit-client.command` (its package in `lib/rdp-kit-client/`, its licences in `licenses/rdp_kit_client/`). Thin `freerdp-tk`, `freerdp-tk.cmd` and `freerdp-tk.command` stay beside them: each prints "freerdp-tk is now rdp-kit-client. This command still works; next time, run rdp-kit-client." and starts `rdp-kit-client` with `RDP_KIT_CLIENT_STARTED_AS=freerdp-tk`, so the window logs the notice once per user, as the PyPI alias does; they go later, with that alias. README.txt says both. `test/smoke.sh` checks on every distribution that the thin `freerdp-tk` prints the line and starts `rdp-kit-client` with its arguments.
  - *Demos*: the ids stay (`freerdp-tk-release`, `freerdp-tk-uvx`, `freerdp-tk-windows.mp4`); only the shown titles and captions say RDP Kit Client, in all four languages (build/demo-i18n.json, keys changed with the titles; the uvx entry's title and caption now match the AV1 video it has shown since it carries the kit's client). The release demo starts `./rdp-kit-client`, the uvx one `uvx rdp-kit-client`, the Windows one `rdp-kit-client.cmd`.
  - *The page*: `freerdp_web` 20261128.3 (`69176b4`): Get a client shows RDP Kit Client (`uvx rdp-kit-client`); an old `#freerdp-tk` link lands on the new section (freerdp-comp-camera-g2, the product owner's words).
  - The release's own notes, the four READMEs, docs/RELEASE.md and the macOS client's camera line name rdp-kit-client; a green Latest tells `repos/congzhangzh/rdp-kit-client` (the secret keeps its name, DOWNSTREAM_FREERDP_TK_DISPATCH_TOKEN).

## 2026-11-28

- **B4c: a Disconnect during a slow start ends the client; FreeRDP release-20261128.7** (release manager; freerdp-comp-camera-g2): FreeRDP release-20261128.7 (integration-all-next68 = release-20261128.6 + 3 commits, `4eeb8dbb7`) for the clients and the three hosts.
  - *An early Disconnect now ends the client*: B3c kept the termination signal, but the stop could still be lost two ways. On macOS the client measures each display with a hidden window and then emptied the whole SDL event queue, the quit with it; it now drops only window and display events (Windows takes the same path). And on every OS the TCP connect cleared the last error once the server's name resolved, the user's stop (CONNECT_CANCELLED) included, so the aborted connect ended as a failed connection, with an error dialog that kept the process waiting for a click. The connect now keeps a stop, and a stop the user asked for (Disconnect, a quit, the disconnect hotkey, a closed window) never shows an error dialog.
  - *Proof*: probe-shim-debug run 46171963461 on macOS, a SIGTERM swept from 0.2 to 1.5 s after start: 0 of 11 runs stuck, 10 of them stopped before the connect began (one before the client had even set up its handlers); before the fix 2 of 11 were stuck (run 46170606490, whose debug log named the two resets). Unit tests: TestSDLProbeEvents, TestTcpKeepsCancel. Linux and Windows share the TCP and stop code; the sweep ran on macOS only.
  - *Not fixed yet*: the RD Gateway connect clears the error the same way (backlog).

- **B4a: rdp-kit-server, and downloads named after the release** (release manager; freerdp-comp-installer-g1, freerdp-comp-camera-g2, freerdp-tk-comp-g6; Boss Cong's words): 
  - **rdp-kit-server 20261128.1 is on PyPI**: this kit's shadow server (release 20261128.4, FreeRDP 20261128.6) bundled for Windows, Linux and macOS, with `install`, `doctor` and `uninstall` (`uvx rdp-kit-server install`); tested on CI on all five platforms (install, doctor, a login with the kit's client, update, uninstall, nothing left behind). The page `freerdp_web` 20261128.2 shows it first in each system's panel of "Get a server" ("The easy way"), the steps by hand under it, and fixes a link to a section of "Get a client" (`client.html#…` opened at the top).
  - **Every download carries the release's own number** ("the release name and package name mismatch"): the release job renames the clients, the hosts and the web client to the kit release number (`sdl3-freerdp-<release>-…`, `freerdp-host-<release>-…`, `freerdp-web-<release>.zip`) and makes SHA256SUMS again; FreeRDP's own version stays inside (MANIFEST, About, /buildconfig). freerdp-tk's client-bump tells the same client by its FreeRDP version since 3336d6f, rdp-kit-server's pin takes either name, the site finds them by pattern. A line under each README's host table says so.
  - The clients' connection window `freerdp_tk` 20261128.2 → 20261128.4 (the "HEVC:i420,AV1" choice: H.265 first, AV1 behind it).

- **B3c: two connect fixes; FreeRDP 20261128.6** (release manager; freerdp-comp-camera-g2, freerdp-comp-shadow-g7): release-20261128.6 (integration-all-next67 = release-20261128.5 + 3 commits, `42cc49a52`) for the clients and the three hosts, shipped with B3b in one round.
  - *An early Disconnect is no longer lost*: a termination signal that came before the connect had set up its abort (SIGTERM, what freerdp-tk's Disconnect sends on Linux and macOS) was caught and then forgotten, so a Disconnect in the first half second of a slow start let the client connect anyway. FreeRDP now remembers it and runs a cleanup handler added later at once (libfreerdp/utils/signal.c); removing a cleanup handler no longer drops the last one. Proof: the kit's macOS shim test, which caught it three times, and two unit tests that fail without the fix.
  - *The shadow server holds channel data (sound first) while it resizes a client*, which should end the rare 'unexpected MCS channel id' disconnects; CI has not reproduced the race yet (0 in 40 connects without the fix, 0 in 80 with it).

- **B3b: H.265 first, then AV1, then AV2; FreeRDP 20261128.5** (release manager; freerdp-comp-shadow-g7; Boss Cong's decision: "AV2 not default, hardware first, but AV2 keep, and trigger by client"; "265 first, then av1, then av2"): FreeRDP release-20261128.5 (integration-all-next66 = release-20261128.4 + 2 commits, `8b329d935`) for the clients and the three hosts.
  - *Clients*: a client that names no codec (no option, a bare `/gfx`, `/network:auto`, an .rdp file's autodetect) now asks for H.265 first, then AV1, then AV2, then the older codecs, and offers H.265 only where it can decode it. AV2 stays in every build and on in every server; a client gets it when it asks for it first (`/gfx:AV2`, freerdp-tk's AV2 choices).
  - *`/gfx:` names the order*: `/gfx:HEVC:i420,AV1,AVC420` = H.265, then AV1, then H.264. A `/gfx:` list offers only the codecs it names, H.265 included (`/gfx:HEVC:i420` offers H.265 alone, as `/gfx:AV1` offers AV1 alone). The client's `/gfx-codec-order` is gone (one name: use `/gfx:`); the shadow server's own `/gfx-codec-order` stays.
  - *macOS host*: its plists (the app and the daemon) turn H.265 4:2:0 on (`/gfx-hevc:i420`, VideoToolbox's hardware encoder), so a client that names no codec gets H.265 from a Mac; AV2 kept. Linux and Windows hosts have no H.265 encoder and send AV1.
  - *Tests*: the AV2 sessions ask for AV2 by name (mac-host.sh, linux-host), the daemon test for AV1; `test/mac-hevc-first.sh` for B3b (25 checks: a default client and freerdp-tk's H.265 order get H.265 4:2:0 from the shipped Mac host; AV1 from a host without H.265; AV2 only with an AV2-first order). Proof: probe-b3b run 46162624611 (green); TestClient* 8/8 and mutation runs (freerdp-comp-shadow-g7).

- **B3: the server follows the client's codec order; FreeRDP 20261128.4** (release manager; freerdp-comp-shadow-g7; Boss Cong's decision): FreeRDP release-20261128.4 (integration-all-next65 = release-20261128.3 + 1 commit, `e18902ea9`) for the clients and the three hosts. The shadow server now confirms the last GFX capability set in the client's own order that it can serve, so the codec a client asks for first is the one it gets; a set whose codec the server does not send to this client (AV2 off, AV1 off, HEVC off) is tried only after the others, so a client asking for HEVC gets AV1, not H.264, from a server without HEVC. A client with no order of its own gets what it got before. `+gfx-client-order` (`FREERDP_SHADOW_GFX_CLIENT_ORDER`) is on by default; off, the server's `/gfx-codec-order` list decides as before. Proof: Mac probe run 46158360429 (21 of 21: clients with no order get FRDP_1/FRDP_2 with AV1 frames; freerdp-tk's HEVC order gets AV1 from the shipped Mac host and HEVC 4:2:0 from one with `/gfx-hevc`), the Windows host built on both arches, a Linux session on each server kind; the new `test/mac-hevc-first.sh` runs in every round's mac-host-test. The kit also accepts freerdp-tk's coming name, rdp-kit-client, beside the old one (the demo driver, the launcher's checks, the smoke test; nothing a user sees changes).

- **B2, the camera round: FreeRDP 20261128.3, FreeRDP Web 20261128.1, freerdp-tk 20261128.2** (release manager; freerdp-comp-camera-g2, freerdp-comp-shadow-g7, freerdp-tk-comp-g5; the product owner's words): FreeRDP release-20261128.3 (integration-all-next64 = release-20261128.2 + 8 commits, `f486702b9`) for the clients and the three hosts; the page `freerdp_web` 20261128.1; the clients' connection window `freerdp_tk` 20261123.3 → 20261128.2 (its Camera option, so the README's "tick Camera in freerdp-tk" holds for the kit's own downloads too).
  - **FreeRDP Web shares this browser's camera** (tick Camera in the options; the browser asks once, then the camera runs only while an app on the remote side reads it). Sent as H.264 by the browser's own encoder (WebCodecs), at the size and rate the server asks for (640x480 to 1280x720, about 1 to 3 Mbit/s), with a key frame only when streaming starts; only on the secure page (https or localhost). Chrome tested end to end (into the kit's Linux server and Windows 11's own Remote Desktop); Safari reports support; Edge (Chromium, like Chrome) not tried yet. A browser that can't encode H.264 shows why the option is off. Build: `build/build-wasm-client.sh` turns on CHANNEL_RDPECAM and CHANNEL_RDPECAM_CLIENT and checks the CMake cache and the linked JavaScript (`_cam_web_start`). Proof: kit probe-camera-web run 46141693254, twice (Linux shadow: 4 on-demand streams, each from its own key frame; Windows 11: an app in the session read 95 distinct frames). It also fixed a start race found by the probe (the page waited for a wake the capture thread never sent, so a stream could send nothing; FreeRDP `b4f178a86`).
  - **Camera statistics on the server side.** With `/stats-ipc` on, each client in the shadow's `freerdp-shadow-stats` lines gets a `camera` object (schema still v1): the host's virtual camera (`sink`, and `readers`: the apps reading it) and, per client camera, its state (the owner marked; a refused one with its reason), the media type chosen, and `CAMERA_*` counters: samples, kbit/s, frames, dropped, sample errors, decode time (average and max), the longest gap between samples, and requests outstanding (plain = this period, `_TOTAL` = since the client joined, `_NOW` = at the period's end). With the socket on, a period is now sent on a still desktop too. `client/SDL/SDL3/tools/sdl-stats-ipc.py --server --camera` prints one row per camera.
  - *macOS host*: a build without the server camera (today's, signed ad hoc) says so once at start: "camera: macOS needs the signed build for the server camera (a Developer ID system extension); this build has none" (probe-camera-mac-line run 46138598964).
  - *Not tried (improve after the sketch)*: a full Safari camera session on CI; Edge; Firefox's H.264 encoder on Windows and macOS.

- **The camera needs a new client** (release manager; found by freerdp-tk-comp-g4, the product owner's line): The camera (/dvc:rdpecam) needs a client from release 20261128.2 or newer: an older client refuses to connect when given it. (The 20261127.3 client logs "Failed to load channel rdpecam" and ends with ERRCONNECT_POST_CONNECT_FAILED; freerdp-tk therefore offers the camera only to a client whose /buildconfig shows CHANNEL_RDPECAM_CLIENT=ON.)

- **R2: camera redirection; FreeRDP 20261128.2** (release manager; freerdp-comp-camera-g1's lanes, the product owner's words): FreeRDP release-20261128.2 (integration-all-next63 = release-20261128.1 + 1 commit; release-20261128.1 = integration-all-next62 = release-20261127.3 + 27 camera commits) for the clients and the three hosts. The +1 makes `/buildconfig` list the channels (`CHANNEL_*`), so freerdp-tk can see `CHANNEL_RDPECAM_CLIENT=ON`. What each platform gets:
  - *Linux client*: the rdpecam channel with its V4L2 backend (no libusb, movie or GStreamer backend), its CMake cache and binary checked. Tested on CI against FreeRDP's own camera receiver; with Windows' Remote Desktop not yet tried.
  - *Linux host*: the shadow server's virtual camera, a v4l2loopback device labelled "FreeRDP Camera" (`WITH_SHADOW_CAMERA`), run only while an app reads it on v4l2loopback 0.13 or newer, always on while connected on older ones (its own line says so), with a decoder-only static LGPL FFmpeg of its own (h264 and mjpeg decoders, the h264 parser, no encoder; `build/check-no-ffmpeg.sh` stays green: nothing GPL ships), its licence and MANIFEST lines; host-README's camera section as the product owner approved it, and the READMEs' Linux camera cell in four languages (r2-camera-texts.v1.md). New tests in every round: `linux-camera` (the runner kernel's v4l2loopback 0.15: no module, the README's modprobe line, on demand, MJPG, H.264 from a CI-only GStreamer client, a client camera named "FreeRDP Camera" refused) and `linux-camera-dkms` (Ubuntu 24.04's stock v4l2loopback-dkms 0.12.7: the fallback). Evidence: probe-camera-linux runs 46071318124 (stock 0.12.7) and 46072530374 (all green).
  - *Windows client*: the rdpecam channel with its Media Foundation backend (loaded at run time: `check-windows.sh` unchanged). New test `windows-camera`: Windows 11 on ARM's own Remote Desktop opens the camera, an app in the session reads the client's camera; Windows Server's Remote Desktop did not redirect the camera on the hosted runners (INFO there). On Windows 11 the client signs in as runneradmin with a masked password of the run, taking the console session over (the probe's option A). Evidence: probe-camera-win run 46064767938 (105/105 distinct frames).
  - *Windows host*: the virtual camera "FreeRDP Camera" (Windows build 22000 or later; Server 2022 logs why it has none and runs on), its media source `freerdp-shadow-camera-source.dll` in the zip. New job in windows-host.yml, `camera`: registered by the SYSTEM service, read through Frame Server, on demand with this round's client. The README's camera cell (the product owner's v3, four languages) says it. Evidence: probe-camera-winshadow 7ff8628 (green on windows-2025, windows-11-arm and windows-2022).
  - *macOS client*: the client is now `FreeRDP.app` (bundle id `io.github.congzhangzh.freerdp`) with the camera channel (AVFoundation, H.264 from VideoToolbox), NSCameraUsageDescription and NSMicrophoneUsageDescription in four languages and the README's camera paragraph, byte for byte from the product owner's drafts (`build/macos/make-strings.py`, compared at build), the camera and audio-input entitlements; still signed ad hoc. `bin/sdl-freerdp` is a shell shim that execs it, so old command lines work (`test/mac-client-shim.sh` in the macos job). Not yet tried with a real camera. Evidence: probe-camera-mac (f921172; runs 46032560521, 46040034363).
  - *Held*: the **macOS server camera** (a CoreMediaIO system extension activates only when Developer ID signed and notarized): the extension is built and unit-tested (ctest) but not shipped, the server is built without it (`WITH_SHADOW_CAMERA_MAC=OFF`), and the READMEs say so in the product owner's words (four languages). **Signing**: undecided, so this release stays ad hoc signed; the Developer ID job, the move of the bundle ids to our own prefix with the migration from `org.freerdp.shadow`, the signing README text and the quarantine-step removal wait for it (probe-camera-mac keeps them).

- **H.265: one way to ask for it** (release manager; found by freerdp-tk-comp-g4): the notes said H.265 is asked for with `/gfx-codec-order:HEVC,AVC420` *or* `/gfx:HEVC:i420`. The second only turns HEVC on and still offers AV1, and a server that prefers AV1 (ours on macOS) then never sends H.265. pins.notes, the README table, this file and build-macos-client.sh now name only `/gfx-codec-order:HEVC,AVC420` (it offers HEVC and H.264, no AV1). The published notes of 20261127.3 keep the old words.

- **A test that ran no check fails, and says why** (release manager; the product owner, 2026-11-27): round 46064212420's screens (xrdp-xorg) ended "screens-span: 0 of 0 checks failed", and the reason ("WASM did not become ready within the test connection deadline", the span run's page never connected) was only in the artifact. test/wasm-session.sh now fails a test that made no PASS/FAIL line whatever its exit code (a clean exit with no check used to pass) and prints its last three lines; test/mac-host.sh's FreeRDP Web checks (AV1 4:2:0, HEVC) likewise.

- **FreeRDP 20261127.3** (release manager, round 46064212420): release-20261127.2 + 1 commit. The clients' LGPL FFmpeg has decoders only, and FreeRDP's codec check creates an H.264 encoder at start only to learn what the build supports, so every client session logged ERROR "Failed to initialize H264 encoder"; the Windows host's two-monitor test counted it. It is INFO now ("libavcodec has no h264 encoder"); an encoder that exists but fails still reports its own error.

- **FreeRDP 20261127.2; round 46059859502's two findings** (release manager): FreeRDP release-20261127.2 (integration-all-next60 = release-20261127.1 + 1 commit): on a Windows without Microsoft's HEVC Video Extensions Media Foundation finds no HEVC decoder and libavcodec decodes, but mf_init closed with an ERROR "mf_init failure" for every surface, which the Windows host's two-monitor test rightly counted as a decoder error; that case is INFO now, real failures stay ERROR. And kit.yml's demo-media job, the second copy of the demo-media step, fetches the CI-only FFmpeg before a cache miss needs it too (the first fix, b81a054, covered only windows-host.yml's copy).

- **Two fixes from the first round of 20261127.1** (release manager, kit run 46038359786): the release check opened an .rpm after changing into its scratch folder with the archive's relative path (`rpm2cpio: upload/mutter-….rpm: No such file`), so xrdp-release stopped; it now takes the absolute path, and creates its temporary folder's parent when it is missing. The Windows host's demo-media step cut the clip with ffmpeg on a cache miss, which the runner lacks (`ffmpeg: command not found`): it fetches the CI-only FFmpeg first (build/ci-ffmpeg.sh), as demo.yml does.

- **H.265 decode in every native client; FreeRDP 20261127.1** (release manager; Boss Cong's word 2026-11-27, freerdp-comp-hevc-g1): FreeRDP release-20261127.1 (integration-all-next59 = release-20261126.1 + 7 commits) for the clients and every host. The macOS client decodes H.265 4:2:0 with VideoToolbox (built with WITH_GFX_AZURE); the Linux and Windows clients link a static LGPL FFmpeg 8.1.3 (decoders h264 and hevc only, its SIMD assembly on, no programs), and on Windows Media Foundation goes first where Windows has an HEVC decoder. H.265 is asked for with /gfx-codec-order:HEVC,AVC420; AV1 stays the default. WITH_GFX_H264_DEFAULT=OFF in the Linux and Windows clients keeps H.264 off when no codec is asked for, as before (FFmpeg and Media Foundation would otherwise turn on AVC444 toward Windows' own Remote Desktop). Windows: H.265 tested on CI through Media Foundation on Windows 11 on ARM (its image has Microsoft's HEVC decoder; Windows doesn't report whether it ran in hardware) and through FFmpeg on Windows Server 2025, which has no HEVC decoder. Where Media Foundation can't decode a stream (no decoder, or 4:4:4), FFmpeg takes over. Linux: software decode, tested against a CI-only HEVC sender (GPL FFmpeg + x265, never shipped). Windows: Media Foundation is now loaded only from the Windows system folder. Before, an mfplat.dll placed next to the program could have been loaded instead (the host too, since FreeRDP#13970; a planted-DLL test failed before the fix and passes after). Sizes: Linux tarball +0.7 MB, Windows zip +1.29 MB (x86_64) / +1.12 MB (ARM64). Probes: 46022190865 (Mac), 46027547685 and 46028025455 (Linux), 46029095346, 46034972670 and 46036629024 (Windows).

- **libavm's source ships too, trimmed to 5 MB** (release manager; the product owner's decision on libavm, 2026-11-27): libavm, the AV2 encoder, is linked statically into xrdp beside x264, so it is part of the corresponding source. Its whole archive is 174 MB in xz, nearly all of it TensorFlow Lite bundles (unpacked by its CMakeLists.txt only with `CONFIG_TENSORFLOW_LITE`) and two analysis kits (Python, CSV, spreadsheets) that the kit's build never reads. `gpl-source-libavm-<commit>.tar.xz` is the git archive of the pinned commit without them (`build/tar-without.py`, which keeps the archive's commit id, checked with `git get-tar-commit-id`): 5.4 MB, and `build/gpl-sources.sh` fails above the product owner's 30 MB. The trimmed tree builds with the kit's options (no tests, examples, docs or tools, both ML experiments off, encoder only): configure 8 s, build 102 s at -j4, a static `libavm.a`. `gpl_source_names`, `NOTICE.x264` (for packages with AV2), `build/gpl-allow.txt`'s `sources=` and docs/GPL-SOURCES.md (the libavm commit and fork branch of each past release range) name it.

- **xrdp keeps x264, and the kit complies with the GPL** (release manager; the product owner's decision, 2026-11-27): xrdp links x264 (GPL-2.0-or-later, commit `b35605a`, unchanged since the first packages) statically, which the release check found this morning. Every xrdp package, .deb and .rpm on every distribution, now carries `/usr/share/doc/xrdp/LICENSE.x264` (x264's COPYING) and `NOTICE.x264`, which names the x264 commit and the three release assets with the corresponding source. `build/gpl-sources.sh` makes them (`build-xrdp.sh` runs it after the builds, into `dist/xrdp/gpl-source/`; two runs give the same bytes: xz single-threaded, fixed tar metadata): `gpl-source-x264-<commit>.tar.xz` (x264's archive exactly as fetched), `gpl-source-xrdp-<version>.<commit8>.tar.xz` (xrdp, librfxcodec, libpainter, xorgxrdp and Opus as fetched, with `SOURCES.txt`; libavm, 174 MB, is named there by its commit) and `gpl-source-kit-build-<kit commit12>.tar.xz` (the kit at the building commit). They travel in the xrdp jobs' artifacts with the packages, so the rolling release, the `xrdp-…` pre-releases and the `web-…` handoff all carry them. `build/gpl-allow.txt`'s xrdp line now states its conditions (`sources=`, `licence=`), and `build/check-no-ffmpeg.sh`, which now also runs on the `xrdp-…` pre-release and the `web-…` handoff, fails an upload whose allowed x264 code lacks its licence or any of the three assets. The releases already out: [docs/GPL-SOURCES.md](docs/GPL-SOURCES.md), which xrdp and x264 each of them used and where their source is.

- **Demo 1.1's lasting address on the site: `#windows-shadow-native-client`** (release manager): the first site run for 20261127.2 (site.yml 45940476621) stopped at "the video windows-native has no address in build/site-anchors.json", as 1.2's did; the live site stayed on 20261127.1. Round 45937246567 was the first whose 1.1 recording passed its bar (16.6/s on an AMD EPYC 9V74, written 25.6/s).

- **Demo 1.1 stays on the site between passing rounds, for at most 14 days** (release manager; the product owner's three conditions): whether a round's recording passes the bar depends on the Windows runner GitHub assigns (kit run 45930141668: 11.2/s on an AMD EPYC 7763; the passing ones 16.7 to 22/s on EPYC 9V74/9V45). When a round's clip misses, the release reuses the newest earlier release's clip, checked against that release's SHA256SUMS, if it was recorded at most 14 days ago; otherwise 1.1 is left out until a round passes. Every clip carries its own facts: a second label line on the picture ("recorded <day> · kit run <id>"), and `windows-native.json` (recording time, run, kit commit, the rates, the label, and `reused_from` when reused), which the demo.json entry carries as `recorded`. A newer passing recording always wins. Only demo 1.1 does this.

- **The demo pre-release no longer depends on which demo's file is read first** (release manager): demo.yml's publish step took the `recorded` block of the first demo.json it read, in file-system order. Demo 1.2's (shadow-multimon) names only the kit, so when it came first the step failed on the missing `web` (kit run 45930141668, twice: `KeyError: 'web'`), and the round released nothing. It now merges every file's block. Earlier rounds passed by the order alone.

- **Demo 1.1: the native Windows client to the Windows shadow server, AV1 4:2:0** (release manager; Boss Cong's go, 2026-11-27, after the product owner's frame check; the product owner's words in four languages): windows-host.yml's new `native-demo` job (`test/demo-win-native.ps1`, x86_64, Windows Server 2025) records the kit's `sdl-freerdp` to `freerdp-shadow-cli` on 127.0.0.1:3388 with `/gfx:AV2:off,AV1:i420`, web video playing. Nothing mirrors itself: the pinned IddCx driver of the two-monitor job adds a second, virtual monitor (1920x1080) for the client's window, and the server shares only the first (`/monitors:0`, 1600x900), where Edge plays the media page in app mode (Firefox raised Windows' "pin to taskbar" dialog over the video; Windows' toasts and Edge's first-run screens are off by policy on the CI machine). The label quotes the session's own words: the client's decoder line and the server encoder's mean rate. It joins demo.json at the end of the order only when that round's recording passes the demo's bar: the server's mean at least 15/s, the recorder's written rate at least the session's, no decode/AV1/GFX failure, the shared monitor at 1600x900. Otherwise the round releases without it. Proven on the probe branch probe-win-native-rec: run 45929390271 (16.7/s server mean, 25.4/s written, 0 failures, decoder dav1d in software: the runner has no GPU), 45778612035 (one monitor, 21.8/s), 45928963487 (rejected: the shared monitor fell back to 1024x768 and the client stretched it).

## 2026-11-26

- **FreeRDP Web `20261126.2`: /smart-sizing in Extra options, a refused option said once, the browser's hardware answer labelled** (release manager; the product owner's review of the wording): **`freerdp_web` `20261126.2`** (`5c082cd60`). The page always passed /dynamic-resolution, which FreeRDP refuses together with /smart-sizing ("mutually exclusive"), so /smart-sizing ended every session at connect; now Extra options that name /smart-sizing or their own [/+-]dynamic-resolution replace it. That matters for the shadow servers (Windows, Mac), which can't follow the window's size: /smart-sizing scales their desktop into the window instead of a 1:1 corner. A command line FreeRDP refuses ends the session once, naming the option and FreeRDP's reason, with no retry. Info's "hardware" next to a decoder came only from the browser's `isConfigSupported` answer, which can say yes and still decode in software (the GitHub macOS runner: VideoToolbox -12906, dav1d); it now reads "hardware, as the browser reports" (four languages), and FreeRDP's own decoder counters keep "hardware". Page CI 45929245781 green (chrome, browsers, safari).
- **The xrdp demos are AV1 4:2:0, as their titles say; three fixes from the product owner's review of the live demos** (release manager; the product owner's calls, frames checked on the private run 45758045515 on `demo-ci`): the page offers AV2 first and our xrdp took it, so the demos named "AV1" showed AV2 4:4:4 sessions (run 45756857554: Info "Video codecs: AV2 4:4:4"). A demo of our xrdp (GNOME, KDE, All screens) now asks for AV1 with 4:2:0 in Extra options (`/gfx:AV2:off,AV1:i420`), as the Windows and Mac demos do, and fails unless xrdp starts an AV1 session and the page's Info names AV1 (the plain login test keeps the page's order and its AV2 check). Item 3b: the All screens label sits at the bottom right above the caption box (at the top it covered the toolbar's Log and Reconnect). Item 4: xrdp + GNOME plays the web video alone (`webdemo video-only`): with no GPU, Firefox drew the WebGL Aquarium in software at about 2 fps on the CPUs GNOME and the encoder use. Item 5: the title line names the decoder (an AV2 session, should one be recorded, from Info's Video codecs row; the page has no AV2 decoder row). All three demos: AV1 4:2:0, 0 failed.
- **The site's Get a server: the session manager first on Linux, 3388 everywhere, the Mac's root server** (release manager; the product owner's text in four languages; the owner's word "others go on"): **`freerdp_web` `20261126.1`** (`27af84ac8`): the page's own sentences still said 3389 for the Linux user unit, the Windows service and the Mac app, 3391 and "optional" for the session manager, "not the login window" for the Mac and "FreeRDP Shadow" for its permission, since the port round (20261125.4) and the Mac daemon mode changed only the commands the kit sends. Now Linux shows the session manager first (as root, `/opt/freerdp-host`, 127.0.0.1:3388), a command per processor, then the user unit without root and "install one or the other"; Windows on 3388; the Mac's root LaunchDaemon with its agent, the permissions for `freerdp-shadow-agent`. `install.json` gains `sesman`: `{platforms: [{platform, file, url, command}], unit, headless, ssh, log, remove}`, one command per architecture (no top-level `command`, so an older page shows nothing). The release notes' Linux host row starts with the session manager too.
- **README: one window per monitor in the SDL client** (release manager; the product owner's text): the "What it doesn't do" monitors bullet, in four languages, says that the SDL client with `/multimon` shows each of the server's monitors in its own window (letterboxed with black bands if the sizes differ); without `/multimon`, and in FreeRDP Web and freerdp-tk, they sit side by side in one window.
- **FreeRDP `20261126.1`: one client window per server monitor** (release manager; freerdp-comp-sdl-g3, phase 2 of all monitors): with `/multimon`, against a server whose monitor list differs from the layout the client sent (our shadow server sharing several monitors), the SDL client shows each server monitor in its own window, on its own screen, letterboxed where the sizes differ, with input and the pointer mapped back. A server that echoes the client's layout keeps today's windows: checked against xrdp (Xorg, GNOME, KDE), GNOME Remote Desktop and Windows ("no follow (same as sent)"). The Windows host test's two-monitor job adds the client following the shadow's two monitors (each window shows its monitor, 0 failed pictures). The four FreeRDP pins move to `release-20261126.1` (`19d87eca3`).
- **The README and the release notes name HEVC on the Mac again** (release manager; the product owner's rule): kit 20261126.2's HEVC web test passed (round 45734103854: Safari 55 HEVC 4:2:0 pictures decoded, 0 failed, the Mac's hardware VideoToolbox encoder; Chrome, a record, 24 and 0). HEVC: the Mac host with `/gfx-hevc:i420`, FreeRDP Web with `/gfx-codec-order:HEVC,AVC420` in its Extra options; AV1 stays the default.
- **FreeRDP `20261125.6`** (release manager; freerdp-comp-hevc-g1): the client's decoder stats read the last decode for AV1, AV2 and AVC only, so FreeRDP Web counted 0 HEVC pictures (kit round 45727774210: 125 HEVC commands decoded and acked, 0 pictures counted). `release-20261125.6` (`2f6214935`) counts HEVC too, so the web HEVC test sees what the page decodes. The four FreeRDP pins move to it.

## 2026-11-25

- **FreeRDP `20261125.5`: all monitors on Windows; HEVC with AVC on; no more stalled sessions after unchanged H.264 frames** (release manager; freerdp-comp-shadow-g5/g6, freerdp-comp-hevc-g1): the Windows shadow server shares every monitor (one GFX surface per monitor, one DXGI duplication per output, the pointer over the whole virtual desktop; a monitor added, removed or moved during the session reaches the client). The new Windows host test `two-monitors` proves it on windows-2025 with a virtual display: both monitors' pictures read back from the client, the pointer exact on each, a same-size move, Ctrl+Alt+Del and the lock screen (3 green in a row). The server sends HEVC to a client that confirmed it on caps 11.2 or later with AVC still allowed as the fallback (the shadow had wanted AVC_DISABLED, which means no AVC at all). A round whose AVC420, AVC444 or HEVC encoder found no changed pixels had taken a frame id and sent nothing; after 8 of them the server held every frame for good: such an id is now given back. The web HEVC test checks the right flags and that frames keep flowing. The four FreeRDP pins move to `release-20261125.5` (`59fdb53d9`).
- **FreeRDP `20261125.4`** (release manager; freerdp-comp-hevc-g1's root cause): FreeRDP Web never offered HEVC because rdpgfx offers the 11.x capability sets (the only ones that carry HEVC) only when the client can scale images, and the web build cannot (kit round 45689686995: the server confirmed 10.7). `release-20261125.4` (`dec754bc9`) offers 11.x without scaling, with `SCALEDMAP_DISABLE` as 10.7 does, only when HEVC is asked for; a client that does not ask advertises exactly what it did. The four FreeRDP pins move to it. The README names HEVC again once this round's HEVC web test is green.
- **The README and the release notes no longer name HEVC on the Mac** (release manager; the product owner's call): kit 20261125.7 published with HEVC built in, but its HEVC web test failed in Safari and Chrome (the server confirmed GFX caps 10.7: no HEVC was negotiated, kit round 45689686995). The docs never claim what CI has not shown: the line comes back in the round where that test is green. The HEVC builds stay on; nothing changes for a client that does not ask for HEVC.
- **FreeRDP `20261125.3`** (release manager): `release-20261125.2`'s new HEVC capability decision used HEVC constants that exist only with `WITH_GFX_AZURE`, so the Linux host, built without HEVC, did not compile (kit round 45686792227, cancelled at its first failure). `release-20261125.3` (`7a0c4a9e5`) builds that decision only with `WITH_GFX_AZURE` (freerdp-comp-hevc-g1, proven with HEVC on and off); the four FreeRDP pins move to it.
- **FreeRDP `20261125.2` everywhere; HEVC on the macOS host** (release manager; the owner's word "go on basic test and release first", via the product owner): `freerdp`, `freerdp_host`, `freerdp_mac_host` and `freerdp_linux_host` move from `release-20261123.11` to `release-20261125.2` (`dcaa37c3f`, fork `integration-all-next58`): `release-20261125.1` (`0b3af466f`) is `.11` plus a server that keeps its own system type in its capabilities (the client's Info showed "Unix / native SDL" for a Windows server after a resize; freerdp-comp-shadow-g5, proven in kit run 45651790738), and `.2` adds HEVC on the Mac (freerdp-comp-hevc-g1): VideoToolbox encodes HEVC 4:2:0 in hardware, HEVC 4:2:0 frames get 4:2:0 chroma and the matching profile (both were 4:4:4 before), and a server confirms HEVC only to a client that offered it. The macOS host and FreeRDP Web are built with `WITH_GFX_AZURE=ON`; AV1 stays the default: HEVC needs `/gfx-hevc:i420` on the server and `/gfx-codec-order:HEVC,AVC420` in FreeRDP Web's Extra options. The macOS host test adds an HEVC session in Safari (Chrome as a record). The macOS daemon installer starts the agents before it waits for the port (5566d1e).
- **The macOS host carries the daemon mode: from the login window through the login to the desktop** (release manager; the owner's product decision, via the product owner): `freerdp-host-<version>-macos-arm64.zip` now also holds FreeRDP's `freerdp-shadow-agent` (from the same freerdp_mac_host build, beside `freerdp-shadow-cli` in `FreeRDP-Shadow.app/Contents/MacOS/`, signed ad hoc first as `org.freerdp.shadow.agent`, then the app's seal over both), a root LaunchDaemon `org.freerdp.shadow.daemon.plist` (the server on 127.0.0.1:3388, /sec:tls, the app's codec flags; `FREERDP_SHADOW_MAC_AGENT_SERVICE` and the Mach service `org.freerdp.shadow`; `HOME=/var/root`, without which a daemon's ContextNew fails and an assert ends it, as the hand install v6 of 2026-11-01 found), a LaunchAgent `org.freerdp.shadow.agent.plist` for the LoginWindow and Aqua sessions, and `install-daemon.sh` / `uninstall-daemon.sh` (sudo). No wrapper scripts: launchd's own keys give the environment and the logs, one appending file per job in `/var/log/freerdp-shadow/` (`daemon.log`, `agent.log`) with ThrottleInterval 10 s, since the v6 wrappers' file per start left 83,000 files in /var/tmp when a binary vanished. The installer refuses while the no-root LaunchAgent `org.freerdp.shadow` is on the same port (both default to 3388: install one or the other). `mac-host-test` gets a step, `test/mac-daemon.sh`: the install refused next to the app's LaunchAgent, install twice, the daemon and the agent loaded, 3388 listening, the agent's hello, AV1 frames through the daemon, then uninstall twice and nothing of ours loaded, listening or running 15 s later. The runner grants Screen Recording to /bin/bash only, so the session with launchd's own agent is INFO; the frames are checked with the same agent started by the test. README.txt gains "The daemon mode".
- **Windows host test: x86_64's Ctrl+Alt+Del focus is a record for now** (release manager; the product owner's call): on windows-2025 the desktop ('Program Manager') kept the front in 3 of 4 attempts of kit run 45599655633 whatever the test tried, which blocked releases on a harness step, so on x86_64 a failed focus prints "INFO  x86_64 Ctrl+Alt+Del: not checked (focus; …)" instead of failing; ARM64 still gates (it passes 5/5). The real fix, a check that doesn't depend on the foreground window, is scheduled; then x86_64 gates again.
- **The Windows host's demo: AV1 4:2:0, the video alone, an honest caption** (release manager; the product owner's review of the live 20261125.1 demos, item 1): its poster showed 0.0 pictures/s and a 3,139 ms round trip. Not a hang: the shadow encoded AV1 1600x900 4:4:4 in software (libaom; the runner has no GPU, and 4:4:4 never goes to Media Foundation) at 0.7-4 fps, encodes up to 1.85 s, beside Firefox's WebGL Aquarium on the same CPUs (kit run 45549545203). Now the shadow demos (Windows, Mac) ask for AV1 4:2:0 as a user would (the page's extra options `/gfx:AV2:off,AV1:i420`, as the item C test), the Windows webdemo opens the media page with `?video-only` (no Aquarium iframe at all), and a caption says "Encoded in software (libaom) on a GitHub runner without a GPU." The media page's credits move above the video and the scene: Firefox's "Waiting for 127.0.0.1…" box covered the start of the Big Buck Bunny credit.
## 2026-11-24

- **The demo videos say which decoder and which kit** (release manager; the product owner's demo audit, item (a)): `test/wasm-demo.mjs` (every web-client demo but the two screens') now opens the page's Info for a moment ("Info: which decoder draws the picture, frames and bandwidth") and keeps a title line at the top left for the rest of the visit (off the page's own credit line): the kit when the caller names it (DEMO_KIT), the page's FreeRDP release from its MANIFEST ("FreeRDP release-20261123.11", never a commit), and Info's AV2 or AV1 decoder rows that name a decoder (WebCodecs or dav1d, hardware or software; a codec the session doesn't use, "–", is left out). `test/wasm-demo-screens.mjs` gets the same line, from the same brief Info read. The corner labels lose the old "preview" ("xrdp + GNOME 51 Wayland, AV1"). Demo 1.2's text no longer names our plan's "phase 2": "It doesn't resize: resizing, see the xrdp demo." and "Real multi-monitor and resizing: see the xrdp demo."
- **Demo 1.2 is published with the other demo videos** (release manager; Boss Cong's go, 2026-11-24): the `shadow-multimon` job writes its demo.json entry (title "FreeRDP shadow server + Linux, two screens, AV1", the product owner's caption word for word) and uploads as `demo-shadow-multimon`, so the publish job takes it into the demo pre-release, at the end of the order after the splash's own; the publish job now waits for it. A failed recording still leaves the others published without it. Its lasting address on the site is `#linux-shadow-two-screens` (build/site-anchors.json; the first site run for 20261124.6 stopped without it: "the video shadow-multimon has no address").
- **Windows host test: Windows' shell pop-ups are dismissed before Ctrl+Alt+Del's focus** (release manager): on x86_64 the restored window took the front and all of Ctrl+Alt+Del passed (kit run 45346945943); on the ARM64 runner, with the account prompt gone, Windows' Search flyout held the front. `Focus` now dismisses what the shell puts in front, up to four times (the account prompt by WM_CLOSE; Search, Start and the other shell hosts by Escape), and the failure names the front window's process by its thread's owner (shell windows are no process's main window, so it said "( 0)").
- **FreeRDP 20261123.11: /multimon on Wayland keeps each window on its own screen** (freerdp-sdl-comp-g2): release-20261123.11 (54a8449cf) is 20261123.10 plus one commit (client/SDL3). The cause of demo 1.2's black second screen (5 of 9 sessions before): SDL 3.4.18 on Wayland minimized the client's own second window. Weston reported a window's surface on the other output for about 0.1 ms; SDL's MOVED for it, never requested, cleared the window's pending display, the fullscreen update took the other output's, and SDL's "hide any other fullscreen window on this display" called `set_minimized` on the second window, which Wayland cannot undo (protocol trace and gdb stack in the member's notes). With /multimon on Wayland the client now pins each fullscreen window to its own display's desktop mode when SDL reports it elsewhere (an event watch, before SDL's handling; DEBUG "kept on display N"); the other platforms are unchanged. 0 of 6 sessions black after. An SDL bug report is in the upstream ledger for Boss Cong.
- **FreeRDP 20261123.10: a release names itself in the overlay, on every platform** (freerdp-sdl-comp-g2; the product owner: a public demo shows what the client shows, so no painted-over overlay): release-20261123.10 (644432f19) is 20261123.9 plus one commit (client/SDL only): the SDL overlay's FreeRDP row shows the build's revision alone when it names a release (release-YYYYMMDD.N), instead of the development version a release is built from (3.33.2-dev0). The kit now writes that revision: `unpack` (build/lib.sh) puts `release-<version>` into FreeRDP's own `.source_version` for freerdp, freerdp_host, freerdp_mac_host and freerdp_linux_host, so every client and host build (Linux, Windows, macOS, web) reports it, e.g. `/version`: "This is FreeRDP version 3.33.2-dev0 (release-20261123.10)", the overlay "release-20261123.10". A local override (`SRC_freerdp`) keeps its own git revision. Proof: TestSDLOverlayModel (8 cases), native ctest 210/210; a build with that file logs "Git Revision release-20261123.9" and /version names it.
- **Demo 1.2: a lower third, and one background over both screens** (freerdp-sdl-comp-g2; the product owner's polish before it is published): the encode draws a lower third across both screens (the kit and FreeRDP release, the caption's first sentence, and "A server with two monitors shares only one (/monitors:N)"; `KIT_VERSION` names the kit, default `KIT_TAG`, else the kit commit from the client's MANIFEST), and the server's 2560x720 X screen gets one gradient across both halves, each labelled, so one desktop spread over two screens shows at a glance (a borderless feh window: `feh --bg-fill` draws nothing on an X server without a window manager). A new check: the titles are in the frames. The client's own overlay is recorded as it is, never painted over.
- **Windows host test: the client's window is restored first, and Windows' account prompt closed** (release manager): the named FAIL from the step before showed why the focus failed on both runners (kit run 45340396136): on x86_64 the desktop held the front ('Program Manager'), since the test minimizes every window before this step and a minimized window can neither take the front nor have its title bar clicked; on ARM64 Windows' own "Microsoft account" prompt held it. `Focus` now restores a minimized client window first and closes that prompt (WM_CLOSE), then tries as before.
- **Windows host test: Ctrl+Alt+Del reaches the client's window on ARM64, or fails by name** (release manager; the product owner: "a skip that always happens is lost coverage, not a pass"): on the windows-11-arm runner `Focus` never got the client's window to the front (an Alt press, joining the front window's input queue, SetForegroundWindow, five times), so Ctrl+Alt+Del was a SKIP in every round looked at. `Focus` now ends with a click on the window's title bar (real input, which the foreground lock lets through, and nothing sent to the session), and a focus that still fails is a FAIL, "Ctrl+Alt+Del: the test brings the client's window to the front", naming the window that held the front.
- **Demo 1.2: the FreeRDP shadow on Linux, seen with /multimon on two screens** (freerdp-sdl-comp-g2; the product owner's demo plan v2, variant A): `test/demo-shadow-multimon.sh` runs this round's released-to-be Linux host (stock `freerdp-shadow-cli /subsystem:x11`, a 2560x720 X screen with a clock on each half) and Linux client (`/multimon` on weston's two 1280x720 outputs, since SDL3 counts RandR outputs and no X-only rig gives it two), each in a container on a private network, and records the client's display (30 s, 2560x720, with the overlay): AV1 4:2:0, libaom and dav1d in software, about 10 fps and 130 kbit/s for two clocks. Caption, the product owner's words: "The shadow shares one X screen as one desktop, and the client spreads it over its two screens. A server with two monitors shares only one (/monitors:N). The shadow doesn't resize. Real multi-monitor and resizing: phase 2 (xrdp)." Its job in demo.yml records only (artifact `record-shadow-multimon`, not `demo-*`): it is published with Boss Cong's go. 🔎 In 1 of 6 local runs the client's second window stayed black; the script checks both halves and records once more.
- **Demos: the recorder from GitHub's servers, and loud when it is missing** (release manager; demo plan phase 1, step 1, the product owner): `build/ci-ffmpeg.sh` gets a static FFmpeg 8.1 (BtbN/FFmpeg-Builds, checked against its release's checksums.sha256) for the Linux demo jobs instead of apt, whose packages trickled from an AWS runner's mirror (us-east-2.ec2.archive.ubuntu.com) past the Tools step's 15 minutes in three attempts running (kit run 45308427234); the Windows host test takes the same build (win64 or winarm64) instead of choco, which had none for ARM64 (45196232844: "the term 'ffmpeg' is not recognized"), and records "demo: the recorder (ffmpeg) is there" as a check. A GPL build and a CI tool only: `build/check-no-ffmpeg.sh` fails the release if any uploaded archive holds an ffmpeg or ffprobe. (Its first round, 45319837589, failed every Windows demo by name: the test read checksums.sha256 through Invoke-WebRequest's `.Content`, which is `Byte[]` for that octet-stream reply, so no checksum matched; it now saves the file and reads it as text.)
## 2026-11-23

- **FreeRDP 20261123.9: the web client's overlay works, and an overlay failure never ends a session** (freerdp-sdl-comp-g2; Boss Cong: "the wasm client's native layer by options-alt-i will hang"): release-20261123.9 (8e629d271) is 20261123.8 plus one commit (client/SDL only). It was no hang: FreeRDP's timers are not built for the browser (`FREERDP_TIMER_SUPPORTED` only off Emscripten), so the overlay's timer failed, the hotkey's handler threw, and the browser build, with no C++ exceptions, aborted (`RuntimeError: Aborted(undefined)` under `___cxa_throw`) while the page stayed up; `+sdl-info` failed every web connection the same way. In the browser the overlay now ticks from an SDL timer that sets an event the session loop waits on, so the readings are still taken on the session thread; anywhere, an overlay that cannot start logs a WARN and the session goes on. Proof: headless against a container xrdp, before the fix both the JSPI and the Asyncify builds abort at the hotkey; after it 6/6 checks each, the overlay shows live readings; native Linux ctest 210/210.
- **The host READMEs say the shadow servers share the screen at its own size** (release manager; the product owner's call on Boss Cong's open items): a new "The size of the picture" in the Windows, macOS and Linux host README.txt. The shadow shares the console as it is (on Linux X11; Mutter takes the client's size): no Display Control, so `/dynamic-resolution`, a `/multimon` layout and HiDPI scale factors change nothing there, and the client logs no `HiDPI:` line; for HiDPI and live scale changes use xrdp, the Linux session manager (GNOME) or Windows' own Remote Desktop. No code change.
- **Windows host test: the ARM64 flakes were the test, not the product** (release manager; Boss Cong: "try fix the open items?"): two failures on the windows-11-arm runner, each passing on its rerun. (1) Ctrl+Alt+Del (kit run 45182560896 attempt 1): the test slept a fixed 8 s after the keys and read the server's log once; on the slower ARM64 runner the server's "asked freerdp-shadow-service" line came later. It now waits for the line itself (`Until`, up to 30 s), and for the service's and Winlogon's lines before checking them. (2) "keys: none still held" (45196232844 attempt 1) failed with an empty `held:`: the freerdp-tk demo had stopped ("the term 'ffmpeg' is not recognized") before it let go of the keys, so nothing was measured. With no `held:` line it is now a demo result (a record on ARM64, like the demo), not a held-key failure; a measured held key still fails.
- **FreeRDP 20261123.8: the web client keeps multi-screen sessions with AV2 again; the screens jobs are green** (release manager; Boss Cong: "try fix the open items?"): release-20261123.8 (522ddf12a) is 20261123.7 with ce0a5ef0b reverted (FreeRDP 20261119.1's AV2 decoder threads in the browser). The cause, from the screens jobs red since kit 5aa23cf (11-20) and green before at 65313b1: in the JSPI browser build a resize resets the graphics and recreates the AV2 decoder, a libavm worker on the page's pthread pool then throws "Uncaught SuspendError: trying to suspend JS frames", the session drops, and after the reconnect a two-screen page sends 0 layouts of 2 and loses the second screen's keys. Debian's xrdp (no AV2) never showed it. Proof: TEST ONLY round 45299019173 with only that revert: screens xrdp-xorg, xrdp-gnome, xrdp-kde and xrdp-original-xorg all green. The browser decodes AV2 on one thread again; the threads come back once the workers survive a reset.
- **freerdp-tk 20261123.3 in the clients: the monitor list reads the pixel density** (freerdp-tk-comp-g4): freerdp-tk 20261123.2 needed `/list:monitor` to end after the scale, so FreeRDP 20261123.7's new `\t<D>x` field would have hidden every monitor in its *List…*; 20261123.3 reads every field after the position as optional and shows the density beside the scale ("100 %, 2x" on a Retina). Pinned in the same commit round as FreeRDP 20261123.7, so no kit release pairs that client with freerdp-tk 20261123.2.
- **FreeRDP 20261123.7: `/list:monitor` names each display's pixel density** (freerdp-sdl-comp-g2): release-20261123.7 (51d01ba26) is 20261123.6 plus one commit: each line ends `\t<N>%\t<D>x`, the OS scale and the pixel density (SDL_GetCurrentDisplayMode's pixel_density, as in the `HiDPI:` line). On a Mac a Retina display's 2x is a density, not a content scale (its scale says 100 %), so freerdp-tk now shows "2x" there. Linux ctest 210/210.
- **freerdp-tk 20261123.2 in the clients: HiDPI, monitor by monitor** (freerdp-tk-comp-g4; Boss Cong: "go tk hidpi and release"): the kit's clients ship freerdp-tk 20261123.2 (e7e254c) instead of 20261123.1. *Display* has *HiDPI*: *Follow the OS (per monitor)* (the default, nothing sent), *Pixels* or *Scale* N % (50 to 400); *Monitors → List…* ticks monitors (`/monitors`) and gives any one a setting of its own (`/sdl-hidpi:<default>,<id>:<setting>`), with each monitor's OS scale from `/list:monitor` (FreeRDP 20261123.5 and newer; on Windows also from the system); *Running* shows each monitor's mode from the client's HiDPI line (FreeRDP 20261123.6). On Windows freerdp-tk declares per-monitor DPI awareness before Tk starts, so its own window is sharp at 150 %. An older client gets none of it, and the log says so. Proven with the kit 20261123.5 client: the dialog's scale, the argument on the client's command line; the Running mode line only by its tests and the client's live rig (the test server opens no Display Control).
- **FreeRDP 20261123.6: HiDPI release 2, a display's new scale reaches the server under `/multimon`** (freerdp-sdl-comp-g2): release-20261123.6 (ce8e7a61b) is 20261123.5 plus three commits. With `/multimon` and `/dynamic-resolution`, a display event (an OS scale change, a moved display, a mode change) re-measures that display without a probe window, places every display again, rebuilds the monitor list and sends the new layout with each monitor's desktop and device factors; a failed refresh keeps the last layout. **The display layout is now sent from the event thread only**: before, the SDL timer and channel threads could read the monitor list while the event thread replaced it, a use-after-free (seen live: 2 of 4 layouts went from another thread, 0 of 4 after). Each sent layout logs one INFO line per monitor, `HiDPI: <id> <points|pixels|scale:N> (display <density>x, <W>x<H> -> desktop <desktop>/<device>)`, which freerdp-tk reads. Linux ctest 210/210 (TestSDLMonitorRefresh); a live mixed-DPI change only on his Windows and Mac.
- **FreeRDP 20261123.5: each monitor's device scale factor, and its OS scale in `/list:monitor`** (freerdp-sdl-comp-g2): release-20261123.5 (5a03c58d2) is 20261123.4 plus one commit. Each monitor's deviceScaleFactor goes with its desktop scale (below 140 → 100, 140–179 → 140, 180 and up → 180; [MS-RDPBCGR] 2.2.1.3.10.1 allows only those three) in MONITOR_EX at connect, in the core data and in every display-control layout (`/scale-device` still wins); `/list:monitor` ends each line with the display's OS scale (`\t150%`, from SDL_GetDisplayContentScale), which freerdp-tk shows; the `/sdl-hidpi` help names `/list:monitor`. Linux ctest 209/209 (TestSDLHiDpi covers the steps and the per-display cases). Not yet: an OS scale change under `/multimon` still keeps the factors from connect (release 2 of HiDPI).
- **FreeRDP 20261123.4: /sdl-hidpi, the SDL client on high pixel density displays** (freerdp-sdl-comp-g2; Boss Cong: "release all, I will test later"): release-20261123.4 (5e819bfdc) is 20261123.3 plus the six /sdl-hidpi commits (client only, 12 files under client/SDL). By default a window on a Retina or 2x display asks for the session in points at the display's own scale (each monitor by its own, also with /multimon), drawn sharp by the system; `/sdl-hidpi:pixels` asks for every pixel as before; `/sdl-hidpi:scale:N` (50 to 400) asks for points x N/100 at scale 100 and draws it to fit; `,<id>:<setting>` gives one monitor (its /list:monitor id) a setting of its own; the mouse follows in the session's pixels. Each monitor sends its own desktopScaleFactor; deviceScaleFactor is still 100 (the next pick). Built and ctest 209/209 on Linux (TestSDLHiDpi); **not yet checked on his Mac or a high density Windows display** on this base.
- **freerdp-tk 20261123.1 in the clients** (freerdp-tk-comp-g4, release manager; Boss Cong: "tag freerdp-tk b"): the kit's clients ship freerdp-tk 20261123.1 (42d29f2) instead of 20261112.1. Display's *Video decoding* (hardware or software first) and *GPU* (D3D11VA on Windows, VA-API on Linux, VideoToolbox named on a Mac), the Running list naming each session's decoder while it runs (it needs FreeRDP 20261123.3's flushed log), UTF-8 for everything it reads from the client. Its Intel Mac wheel is gone (freerdp-tk 20261122.3 was the last); the kit builds no Intel Mac since 2026-11-23.
- **FreeRDP 20261123.3: WinPR's console log reaches a pipe line by line** (freerdp-sdl-comp-g2; found by freerdp-tk-comp-g4): release-20261123.3 (fbe6ef56b) is 20261123.2 plus an fflush after each message in WinPR's ConsoleAppender. stdout into a pipe is fully buffered (the MS CRT treats _IOLBF as full too), so freerdp-tk, which reads the client's log through a pipe, got "AV1 decoder: …" only when the client exited, and its Running list never showed the decoder (since freerdp-tk 20261122.3). Measured: a line written at 0.9 s arrived at 8.2 s (the exit); with the flush, at once. TestWLogConsoleFlush checks it; cost about 2.7 µs per line into a file or pipe.
- **FreeRDP 20261123.2: AV1 4:2:0 encoded on the GPU in the Linux shadow through VA-API** (shadow-comp-g4; Boss Cong: "client first then server"): release-20261123.2 (324eadc92) is 20261123.1 plus `av1_vaapi_enc.c` under the same `WITH_AV1_VAAPI` (now on in the Linux host too; it builds the decoder where dav1d is and the encoder where libaom is, with the libva loader shared in `av1_vaapi_lib.c`): profile 0 with EncSlice or EncSliceLP, NV12 upload, our own sequence and frame headers as packed headers, low delay (one key frame, each frame refers to the one before), CQ/Q as CQP at libaom's qindex for the cq-level (16 → 64), CBR/VBR following the real fps as on Windows; 4:4:4, `/codec-first:software` and any refusal or error go to libaom (mid-stream: a key frame in libaom). `/codec-first` and `/codec-list` on the shadow list the encode render nodes. **The hardware path is not yet proven on a real GPU**: the fallback and the headers are tested with a mock driver (23 cases, every unit parsed by dav1d); the GPU proof needs WSL2 on TX (Mesa's d3d12 driver), since NVIDIA's VA-API driver decodes only.
- **FreeRDP 20261123.1: AV1 4:2:0 decoded on the GPU on Linux through VA-API, and `/codec-list` names VideoToolbox on a Mac** (shadow-comp-g4; road step 4, Boss Cong: "release all of them, I do test in the loop"): release-20261123.1 (9762a3ba4) is 20261122.4 plus `av1_vaapi.c` (`WITH_AV1_VAAPI`, now on in the Linux client; libva is loaded at run time, so the image needs only `libva-devel`'s headers and a machine without libva decodes with dav1d): profile 0 into NV12 on any render node with VAProfileAV1Profile0, copied back for the GDI surface; 4:4:4, 10 bit, film grain and any refusal or error fall back to dav1d for the stream; `/codec-first:hardware[:<ids>]` and `/codec-list` list the render nodes. **The hardware path is not yet proven on a real GPU**: the dav1d fallback is tested (no device, no libva, init, surface and mid-stream failures with a mock libva); the GPU proof comes with Boss Cong's Linux test (WSL2 first). The second commit makes `/codec-list` on macOS name VideoToolbox (it said "no hardware video decoder"; found by freerdp-sdl-comp-g2), first compiled here on the Mac jobs.
- **Intel Macs are no longer built** (release manager; Boss Cong: "disable mac intel complete, as no new hardware any more"): the macOS client and the macOS host build on Apple Silicon only (the `macos` and `mac-host` jobs lose `macos-15-intel`), the release notes and `install.json` list no Intel files, `sources.lock` drops `python_macos_x86_64`, and `build-macos.sh` builds arm64 only. Kit 20261122.6 is the last release with Intel files; older releases keep theirs. freerdp-tk drops its Intel wheel in its next release (20261122.3 is its last with one).
- **Windows host README: the GPU encoder**: the host's README.txt no longer says graphics-card encoders are untested; it says AV1 4:2:0 is encoded with Media Foundation's hardware encoder when the PC has one, libaom otherwise (4:4:4 always), and how `/codec-first` and `/codec-list` choose.
- **Rounds survive a slow Ubuntu archive and a Savannah outage** (release manager; round 45164408535 failed on both): `build/lib.sh`'s new `download` retries a failed download.savannah.gnu.org file from the csclub.uwaterloo.ca nongnu mirror (the SHA-256 in sources.lock and any signature are still checked; freetype 2.15.0 came back 504/502 from Savannah and matched from the mirror), and `test/smoke.sh` points the Debian-family containers' apt at GitHub's Azure Ubuntu mirror (archive.ubuntu.com ~180 KB/s, security.ubuntu.com ~54 KB/s that day; Ubuntu 22.04's install took 11 s from Azure) with 3 retries and a 30 s timeout.

## 2026-11-22

- **FreeRDP 20261122.4: the Windows shadow's default AV1 quality on the GPU** (shadow-comp-g4; Boss Cong: "raise to 90"): release-20261122.4 (a92a3cd88) is 20261122.2 plus the Media Foundation encoder's settings set before its media types. NVIDIA's AV1 MFT accepted them after but ignored them; set first, it keeps one key frame at the start (before: one every 30 frames, -2.35 dB at the same bit rate) and honours its quality mode, so the shadow's default CQ now runs on the GPU as well, with no default changed: quality = 100 - cq-level x 5 / 8, the default cq-level 16 is quality 90 (the log names it). On an RTX 5070 Laptop at 1080p the default gives 3423 kbit/s, Y 51.59 dB, 15.1 ms per frame; `/codec-first:software` (libaom) 3154 kbit/s, 54.55 dB, 26.8 ms. release-20261122.3 (quality 75) was picked and never pinned.
- **FreeRDP 20261122.2: AV1 4:2:0 encoded on the GPU in the Windows shadow, and /codec-first, /codec-list** (shadow-comp-g4; road step 3): release-20261122.2 (1fd23ed01) is 20261122.1 plus a Media Foundation AV1 encoder (`WITH_AV1_MF`, on in the Windows builds): the system's hardware AV1 encoder MFT takes 4:2:0 in the bit-rate modes (`/codec:av1:rate-control:cbr|vbr`), libaom takes over a stream it refuses or fails, 4:4:4 and the shadow's default CQ stay on libaom (NVIDIA's MFT ignores the quality mode, so no default changes). Its bit budget follows the real frame rate (NVIDIA's MFT budgets for 30 fps and ignores sample durations: 1402 of 3000 kbit/s at 15 fps before, 2803 after). On a Windows 11 PC with an RTX 5070 Laptop, the shadow encoding with MF and the client decoding with D3D11VA ran at about 60 fps and 2907 kbit/s for a 3000 target, 3108 pictures with 0 failed. New on both sides: `/codec-first:hardware[:<id>,...]|software` (default hardware; ids are tried in order, then software) and `/codec-list` (the hardware codecs of this machine with their ids); the env vars of 20261122.1's test hook are gone. GitHub's runners have no GPU, so the kit's tests take libaom and dav1d.
- **FreeRDP 20261122.1: AV1 4:2:0 decoded on the GPU on Windows, any vendor** (shadow-comp-g4; road step 2): release-20261122.1 (4dc3f4fa6) is 20261121.5 plus D3D11VA AV1 decoding (`WITH_AV1_D3D11VA`, on in the Windows builds): profile 0 into NV12 on the GPU, copied back for the GDI surface, dav1d taking over a stream the GPU refuses or fails; the overlay's `AV1 decoder` row says `D3D11VA, hardware`. Proven by hand on a Windows 11 PC with an NVIDIA RTX 5070 Laptop and an AMD Radeon 610M: 560 of 560 frames on each GPU, 8 streams from 360p to 1440p, bit-exact with dav1d. GitHub's Windows runners have no GPU, so the kit's Windows tests take the dav1d path; the kit round checks that it still builds on x86_64 and aarch64 and that nothing else changed. NVIDIA's D3D11 driver failed fast on the 25th frame when frames asked for status reports (D3D11 has no call to read them); the decoder asks for none.
- **The web client proves AV1 4:2:0 in Chrome, Firefox and Safari** (web-comp-g3; backlog item C): the macOS host test (macos-15 arm64) runs `test/web-av1-i420.mjs` after its web demo, one session per browser through the browser's own WebDriver (safaridriver for Safari itself, chromedriver and geckodriver headless; no packages), the client asking for 4:2:0 (`/gfx:AV2:off,AV1:i420`). Each session's slice of the server log must show 4:4:4 off and I420 (never I444); the page must decode AV1 pictures with RDPGFX_CODECID_AV1_CHROMA 420 under FRDP_1, and names its decoder. Branch run 44987050527: Chrome 158 and Firefox 160 decode in WebCodecs, Safari 27.2 in dav1d after "WebCodecs AV1 decode failed (-2)" although `isConfigSupported` says yes (cause not known yet; Safari's console is not captured).

## 2026-11-21

- **The Windows host on ARM64** (release manager; Boss Cong's ask through the product owner, backlog item A): `windows-host.yml` builds the host for x86_64 and aarch64 (`build-windows.sh <arch>` with HOST=1, the same llvm-mingw toolchain as the ARM64 client) and runs `test/windows-host.ps1` on each architecture's own runner (Windows Server 2025, Windows 11 on ARM) with the Windows client of that architecture; the release carries `freerdp-host-<version>-windows-aarch64.zip` and a "Windows host ARM64" row. The x86_64 artifacts keep their names; the ARM64 test's are `windows-host-test-aarch64` and `windows-host-demo-aarch64` (not used by the demos). The site's Windows host entry stays x86_64. A `windows-host-<topic>` branch now also runs the workflow alone, like `windows-host`. The Windows host test installs websockify with `--no-deps` (and numpy on its own): its dependencies serve only token plugins, and `cryptography` has no wheel for Windows on ARM's Python, so pip built nothing there and every web check failed (branch run 44976734348). On that runner the Start menu kept the front for the freerdp-tk demo ("in front: 'Start'", run 44980394687): wininput.py presses Escape when the Start menu is in front, as it does for a toast. On ARM64 the demo videos are a record, not a check (`DemoCheck`): nothing uses them, and that runner's desktop failed a different demo step in each of three branch runs; every host check stays a check on both architectures. The 4:2:0 test on Windows also checks the server's own choice (`selected GFX caps … AV1_I444_DISABLED`, which the encoder's I420 follows); the encoder's I420 numbers stay a check on x86_64 and are a record on ARM64, whose runner captured only a burst of 11 frames in 20 s (run 44982663301).
- **Every host test proves AV1 4:2:0** (release manager; Boss Cong's ask through the product owner, backlog item B): the Linux (GNOME and X11, x86_64 and aarch64), macOS and Windows host tests run one more AV1 session with the client asking for 4:2:0 (`/gfx:AV2:off,AV1:i420`) and check three things: AV1 frames arrive, the client's log shows the server confirming 4:4:4 off (`RecvCapsConfirmPdu … FRDP_1 … AV1_I444_DISABLED`), and the server's encoder names I420 in its own numbers (`AV1 WxH I420: N frames in …`; every other session is 4:4:4 or AV2, so only this one can write it). The Linux host logs at INFO, so its tests raise only `com.freerdp.codec.av1` to DEBUG (`WLOG_FILTER`; for the GNOME unit through `systemctl --user set-environment`); the Windows one runs its own server on port 4495 with a console clock changing the screen. Before this, nothing in the kit ran 4:2:0: both sides default to 4:4:4.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261121.5`** (`bfcfcba90`, freerdp-shadow-comp-g4): 20261121.4 plus **the capture of the next frame while the clients encode**: on X11 the grab and compare run during the encode (no surface lock), 1440p with the owner's AV1 settings 32.0 → 47.3 fps (dummy client, 3 interleaved rounds), two clients 11.0 → 13.3 fps each, the final picture after motion the same as before (5 of 5 runs); on Mutter the damage is copied into a staging buffer during the encode and into the surface after it (+14.7 MB at 1440p): no gain on the software GNOME test bed (its capture takes 2-4 ms), the final picture the same as the release. **The process's CPU and the host's load per period** (sidecar GFX_PROCESS_CPU_MS, GFX_HOST_LOAD_X100; channel ids 22, 23; the client's SERVER_GFX_PROCESS_CPU_MS, _HOST_LOAD_X100). **The server sidecar on Windows is a named pipe**, \\.\pipe\freerdp-shadow-<pid>.stats, as the client's (tested on Windows 11 ARM64; the whole Windows host builds on x86_64 and aarch64). 20261121.4 (`1ecd71b89`) was picked but never released: its round was cancelled for this one, which holds all of it. Known, older than this release: on the GNOME 50 bed the client sometimes keeps the last frame of a full-screen animated window after it closes (with and without this release's overlap); whether Mutter's last frame reaches the shadow is not known yet (freerdp-dbg-g2 is on it).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261121.4`** (`1ecd71b89`, freerdp-sdl-comp-g2): 20261121.3 plus **the server's own measurements on the SDL overlay**: three rows at the end of the server panel, "Server frames (<period> s)" (captured, sent, held, merged per second), "Server times" (capture, encode, round) and "Server acks" (the ack delay, frames in flight of the limit), from the SERVER_GFX_* numbers the FreeRDP::Advanced::Stats channel brings (`/astats`); shown only when the server sends them, capture and round left out where the server does not measure them (the Windows and macOS hosts); the same rows are in every /sdl-stats-ipc line. The tools README says the socket path limit (107 bytes on Linux, 103 on macOS). The capture/encode overlap is not in it yet.
- **Windows test: a toast that keeps the front**: in rounds 44877608626 and 44883216006 a "New notification" toast kept the front through every focus try, so what the freerdp-tk demo typed missed PowerShell. wininput.py now tries for 30 s instead of 2.5 s, presses Escape on a toast in front (33e7a1d; that alone was not enough), and for a toast that stays names its owner in run.log and ends it when that is ShellExperienceHost.exe, which Windows starts again (af2a817).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261121.3`** (`df337c1a9`, freerdp-shadow-comp-g4, freerdp-sdl-comp-g2): 20261121.2 plus **the FreeRDP::Advanced::Stats channel**: with `/astats` on the client (off by default) the shadow sends its per-period GFX numbers, the connection id first, as (id, value) pairs; the client keeps them as SERVER_GFX_* (and the string SERVER_CONNECTION_ID) in its stats, so they are in every /sdl-stats-ipc line (its shape posted on FreeRDP discussion #14051); the shadow counts capture and round times (X11, Mutter); `sdl-stats-ipc.py --join` shows them beside the client; on Windows the client's stats come over a named pipe, \\.\pipe\sdl-freerdp-<pid>.stats (Boss Cong's choice; tested on Windows 11 ARM64), which the kit's Windows test reads too; and the Windows build of the server sidecar (MIN() was undeclared with llvm-mingw: 20261121.2's round failed windows-host / build twice, so .2 was never released; the whole Windows host now builds on x86_64 and aarch64).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261121.2`** (`41bf06b91`, freerdp-shadow-comp-g4, freerdp-sdl-comp-g2; the owner's plan 1 for the server numbers, coordinated by freerdp-po-g3): **the server's stats on a local socket too**: `/stats-ipc[:<path>|on|off]` = FREERDP_SHADOW_STATS_IPC (off by default) gives one JSON line (`freerdp-shadow-stats` v1) per period with every client's newest GFX counters, its random connection_id, the frame ids sent (FIRST/LAST) and acknowledged, fps and times; the same socket rules as the client's. **The client's lines join them without a clock**: /sdl-stats-ipc lines now carry the GFX frame ids received and acknowledged (RDPGFX_FRAME_ID_LAST, _ACKED_LAST, FRAMES_ACKED), plus time_ms and started_at for people; `sdl-stats-ipc.py --join` lines the client up beside the shadow's sidecar by frame id (the machines' clocks may differ). The FreeRDP::Advanced::Stats channel (the same numbers on the client's overlay) comes next; its shape is posted on FreeRDP discussion #14051. 20261121.1's Windows round proved the client IPC on Windows (one JSON reading over AF_UNIX).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261121.1`** (`69a08ad84`, freerdp-sdl-comp-g2, freerdp-shadow-comp-g4): **the client's stats on a local socket**: `/sdl-stats-ipc[:<path>]` (off by default) makes sdl-freerdp answer its overlay's numbers as JSON lines, one per second, on a per-user AF_UNIX socket (every OS; Windows 10 1803+ Winsock), read-only, the local user only (peer credentials, mode 0600), even with the overlay hidden; schema `freerdp-sdl-stats` v1 (raw client_stats counters + the overlay's rows); reader `client/SDL/SDL3/tools/sdl-stats-ipc.py` (`--once`, `--follow`, `--get`, `--rate`). An agent changes one thing and measures the real client, no screenshots. **Frames in flight sized to the link**, once a second from 8 to 32: grow by 2 while the ack delay stays within 5/4 of the lowest and the window was reached; drop to the acked rate × the base delay + 2 when the delay passes 3/2 (a queue). RTT 300 ms: 15 → 30-37 fps; a 1500 kbit/s link stays at 8 (no bloat). FREERDP_SHADOW_GFX_FRAMES_IN_FLIGHT still fixes it (0 = off).
- **Windows test: the stats IPC's first runtime check**: the AV2 session runs with /sdl-stats-ipc, and the test reads one JSON line from the client's socket with .NET's UnixDomainSocketEndPoint (Wine has no AF_UNIX, so this round is the only Windows check).

## 2026-11-20

- **Windows test: a focus loss is a failure, not a skip**: the freerdp-tk demo's "could not bring PowerShell to the front" SKIP hid for three rounds that the demo never ran (44632298183, 44652675950, 44678408172), the PowerShell 7.6.10 Expand-Archive break among them; it is now a FAIL, so the round's rerun retries it and it never passes silently. wininput.py also hides and closes every "New notification" window before each focus attempt (two kept the front in 44652675950), not only the one in front.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261120.4`** (`e79d05972`, freerdp-shadow-comp-g4, freerdp-audio-comp-g1): **AV1 on 4 tile columns by default** (`/codec av1:tile-columns:<log2>`, 0 keeps one): at 2560x1440 with cq 26 / 4000 / 8 threads the encode thread's time per frame went 21.6-23.7 → 16.8-17.4 ms (libaom's serial part −30 %), a ceiling of about 58 fps instead of 44; no seams at the tile edges, the same bit rate; 8 columns are slower again. **Sound delay:** the macOS client drops sound that piles up more than 200 ms beyond its latency (its AVAudioPlayerNode queue had no bound, the likely cause of the owner's delay of over a second); the shadow logs each client's sound delay (`sound delay: capture to the client and back … ms, the client plays a wave … ms after it arrives`, every FREERDP_SHADOW_SOUND_DELAY_LOG seconds, default 30) and takes the wave length as FREERDP_SHADOW_SOUND_PACKET_MS (10-200, default 50); FREERDP_SHADOW_ENV_<NAME> sets <NAME> in the shadow's environment for the libraries it uses (e.g. FREERDP_SHADOW_ENV_PIPEWIRE_LATENCY=512/48000). The GNOME capture copy (lever 2) is not in it: it made a windowed case slower in the GNOME test bed, unexplained, so it waits.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261120.3`** (`20285bca7`, freerdp-rev-g3, freerdp-shadow-comp-g4): our FreeRDP rebuilt on master 86afecc0a (+89). Master merged our #13925 (AV2), #14220 (AV1 with VideoToolbox), #14222 (AV2 decoder threads), #14228 and #14229 (the stats series' B and C) and more, so those are no longer picks; the overlay follows upstream's E (#14262) with its meters. Master's d6001374e took the graphics pipeline out of the server defaults; the shadow now turns it on in its own settings (/gfx and -gfx still decide), else sesman's sessions would have fallen back to planar bitmaps (no AV1, AV2 or H.264). **One encoder setting:** `/codec:<codec>:<key>:<value>,…` = `FREERDP_SHADOW_CODEC` (same syntax, also a shadow.conf key; file → environment → command line, key by key) with new keys av1 cq-level, threads, cpu-used and av2 qp, threads, cpu-used, tile-columns, dpb-size; the 15 old FREERDP_SHADOW_H264_*/AV1_*/AV2_* variables are no longer read (the owner's one-name rule, no warning: we are the only users; a host's settings move to the one variable). release-20261120.2 (`4e1514830`) was the same with such a warning: picked, then withdrawn, but the release manager's retry watcher reran its cancelled round, so it was published as kit 20261121.1 for a few hours (the same code plus that one warning; no host was installed from it), until 20261121.2. gfx stats are always counted and written on request: `/gfx-stats-period:<s>` = `FREERDP_SHADOW_GFX_STATS_PERIOD`, or every 5 s at DEBUG/TRACE on com.freerdp.server.shadow.gfx. Checks: ctest AV1+AV2 on 243/243 and off 241/241 on the rebuild; the three commits' tests 8/8 on and off; e2e: an AV1 client gets FRDP_1 with the v6 settings. The macOS and Windows hosts are first built in this round.
- **test/client-demo/windows.ps1: the freerdp-tk demo unpacks with `tar -xf`**: on the Windows runner image 20261116 (PowerShell 7.6.10, .NET 11), PowerShell's Expand-Archive throws "Cannot find an overload for ExtractToDirectory ... argument count: 3" and unpacks nothing, so 20261120.1's first round failed windows-host / test 3 of 3 ("unpacked: -1 files"). shadow-comp-g4 found it in the run's own recording. The two rounds before had not reached that step: a notification toast held the front, and the harness counts that as a skip. Windows' own bsdtar unpacks the zip.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261120.1`** (`e97509fd7`, shadow-comp-g4, freerdp-rev-g3): the shadow's frame rate, one release (the owner's choice). AV1 and AV2 rate control is told the real time between frames: libaom and libavm took every frame as 1/30 s (g_timebase was never set), so a frame got target/30 whatever the real rate; CBR 1000 at 15 fps content now 994 kbit/s (was 493), at 46 fps 983 (was 1536), AV2 982-1013; CQ 26 capped at 4000 at 41 fps: 3351 kbit/s (was 4698, over its cap). OpenH264's rate control runs at the real rate of its calls (VBR 1000, AVC420 at 15/30/54 fps: 1163/1163/1270 kbit/s, was 583/1159/1903). The X11 and Windows capture slows only for a client that is behind (acks on, RTT 0/40/80 ms: 53/54/52 fps, was 43/26/20). One /framerate option for capture and the encoders (default 60, as before), also FREERDP_SHADOW_FRAMERATE (the command line wins; a bad value is logged with its origin and ignored). Counters every 5 s (capture, sends, acks, encode time) at DEBUG; a WinPR logger cache puts them under com.freerdp.api, so WLOG_FILTER=com.freerdp.api:DEBUG shows them. Checks: TestShadowFrameRate, TestShadowGfxStats, TestFreeRDPCodecH264 9/9, AV on and off, llvm-mingw 10/10; the macOS host is first built in this round.
- **`avm` `20261119.6`** (`060f61204`, avm-rel): three bit-exact decoder parse speed-ups (20261119.5) and the realtime key frame's CfL alpha search without repeats (encoder only, byte-identical; key-frame instructions -10 to -19 % at QP 130-150). Realtime output is the same as 20261119.4's.

## 2026-11-19

- **build-wasm-client.sh: the web client's FreeRDP is built with wasm SIMD** (Boss Cong's choice "A": one SIMD build): `-DWITH_SIMD=ON -DWITH_AVX2=OFF` and `-msimd128` for FreeRDP only (SDL, dav1d, opus and the rest keep their flags), so FreeRDP's SSE primitives run as wasm SIMD (WinPR reports SSE to SSE4.1 under `__wasm_simd128__`). rdp-comp-g1 measured it in headless Chrome on 1440p AV2: bit-exact in all 18 runs; the 16→8 narrowing 7.0-7.5 → 2.2-2.5 ms and YUV→RGB 12.9-13.9 → 7.1-7.9 ms per frame, about 10.7 ms less; whole frames: typing 29-39 → 18-26 ms, motion 41-45 → 30-38 ms. The page now needs a browser with wasm SIMD: Safari 16.4 / iOS 16.4 (it needed Safari 14.1 / iOS 14.5 for threads), Chrome 91, Firefox 89; an older browser cannot compile the module.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261119.1`** (`ce0a5ef0b`, rdp-comp-g1): the web client decodes AV2 on up to four libavm threads where the page has threads (`emscripten_has_threading_support()`; `min(4, emscripten_num_logical_cores())`), and with none, as before, where it has not. Headless Chrome, 1440p: the same pictures; libavm takes its workers from the page's pool and still completes when the pool is exhausted; without isolation nothing changes. About 10 % faster on motion, nothing on static content: the page's own costs dominate (see the notes on the web build's SIMD).
- **build.sh: the Linux builds' MANIFEST names the kit commit too**: like build-windows.sh and build-wasm.sh on 11-17, the container now gets GITHUB_SHA (in CI) or the kit's HEAD, so the Linux host's MANIFEST no longer says `kit: rdp-release-kit unknown` (seen on the host installed from 20261119.1).
- **`avm` `20261119.4`** (`01defdb0e`, avm-rel, comp-avm-g1; replaces 20261118.2, whose round failed only on a GitHub API timeout): everything since 20261118.2. The typing fix: a static block keeps its two copy modes (reference 0's NEARMV and GLOBALMV) searchable, when a neighbour's motion had made the mode-skip mask drop them and the block fell back to one intra DC block. On a 1440p desktop session at QP 100: -11 % bytes, +1.1 dB; its typing part -58 % bytes, no frame under 55 dB. Cheaper realtime key frames at speed 10 and up (smooth/Paeth off, a reduced transform set, SDP off). Reduced TMVP for screen content, decoder parse speed-ups, a parallel intraBC hash build for key frames, a CDEF-context race fix across tiles, and Arm CRC32C. Realtime encoder output changes; the decoders and the API do not.

## 2026-11-18

- **`avm` `20261118.2`** (`567a8dcff`, rel-avm): NEON dual horizontal deblocking, bit-exact (M5 decode +2.4-4.5 %); avmdec gains --row-mt (a tool flag, off by default). No API change.
- **`avm` `20261118.1`** (`d4fda5dad`, rel-avm) and **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261118.3`** (`f39c03996`, freerdp-4e, rev-freerdp-g3): libavm decodes AV2 faster with ten bit-exact decoder speed-ups (on the M5, single thread: +23-28 % on screen content, +7 % on camera video; same API as 5bebfad2e; its arm64 NEON gates are green on Linux and macOS). FreeRDP narrows the decoded AV2 samples with restrict pointers (bit-exact; it matters for -O2 builds, -O3 already vectorized the loop), and takes the review fixes of the upstream PRs #14220 (VideoToolbox: a dependent build option, checked integer casts) and #14222 (the browser case inside the decoder-threads helper), so our code matches them.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261118.2`** (`ad09611bf`, freerdp-4e; the owner approved the three AV2 settings): the native clients decode AV2 with up to four threads and row multithreading (bit-exact; 1440p motion 33-36 → 26-31 ms per frame), and the shadow encodes AV2 with reduced reference-frame motion vectors (set through avm_codec_set_option, since the config field is read only from a config file; at q 140 the bytes, time and PSNR stay within noise, scrolling text -1.8 % bytes). The web page's decoder is untouched (both changes are native only). The third setting, two tile columns, was already the shadow's default.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261118.1`** (`5380d8fea`, freerdp-4e): the Mac client decodes AV1 with Apple's VideoToolbox, in hardware on M3/A17 Pro and later; dav1d stays the decoder where VideoToolbox cannot (M1/M2, Intel Macs, 4:4:4, streams under 64 pixels high). Measured on an M5 at 1080p: 0.07 ms of CPU per frame against dav1d's ~3 ms, bit-exact with the reference decoder for 4:2:0. The kit's Mac build already turns on AV1 and dav1d, and WITH_AV1_VIDEOTOOLBOX is on by default, so no build change. One YUV-to-RGB conversion now serves both decoders. The kit's macOS runners likely have no AV1 hardware, so the round tests the software path.

## 2026-11-17

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261117.7`** (`cf806d1a4`, comp-shadow-g4): the shadow asks for up to 60 frames per second, not 32 (X11, Windows) or 30 (macOS's ScreenCaptureKit interval). The pacing is the same: it starts at 16, adds 2 per frame acknowledged in time, and drops while frames wait for the client, now to 20 rather than 10 with two waiting. The Mutter (GNOME) shadow had no cap. The study behind it: at 1440p the AV1 encode thread, not the client's decode, was the ceiling (~30 ms per frame, ~28 fps); an X11 test at 720p went from at most 31 to 36 fps on a loaded host. The real rate is the lower of 60 and what the encoder keeps up with.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261117.6`** (`92f6fc648`, comp-shadow-g4): the shadow keeps its own list of GFX codecs and takes the first one the client offers, the usual negotiation. The default is the order in the code, the same as before. `/gfx-codec-order:av1,avc444,…` on the command line, `FREERDP_SHADOW_GFX_CODEC_ORDER` in the environment, or the same key in `<config>/shadow/shadow.conf` (`/config-file` names another) change it; the layers go default → file → environment → command line, and a wrong name is logged with where it came from. Codecs not on the list come after the listed ones. Nothing follows the client's order. Also the graphics-pipeline publish fix (`3c26d4d91`: the overlay's connect abort) that 20261117.4 missed. The owner's word: "the server has its own prefer list … first wins, very simple and common, no trick".
- **Correction for `freerdp` 20261117.4** (`4712d0434`): it is the 4:4:4-offer commit on top of 20261117.3 only (+79 over master, not +82). It does not carry the shadow's codec order, the shadow's config file or the graphics-pipeline publish fix that its entry below names. release-20261117.5 (`fbc38137f`), which carried them with a rule for honouring a client's own order, was pinned and then withdrawn before its round ran: a reviewer's probe showed that the rule misreads a list sent as 8.0, 8.1, then 10.7…10.0. The owner chose the plain way instead: the server keeps its own preference list (code, config, environment, command line), and the first codec the client offers wins. That comes in a later release; the shadow keeps master's choice (the highest set wins) until then.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261117.4`** (`4712d0434`, comp-sdl-g1, comp-shadow-g4; folds in 20261117.3, whose round was cancelled before it ran; release-20261117.2 was the dropped N5 server order, never pinned). Four more: our shadow follows the order of the client's GFX capability sets (N5 step 2: the last supported set wins, so every ascending client gets exactly today's choice; switch +/-gfx-client-order, also FREERDP_SHADOW_GFX_CLIENT_ORDER), a configuration file for every FREERDP_SHADOW_* setting (/config-file or <config>/shadow/shadow.conf; default, file, env, command line, the later wins), the graphics pipeline is published only when ready (an overlay connect could abort: SIGABRT in WaitForCriticalSection, 1 in ~19), and /gfx:AV1:i420 or AV2:i420 no longer offers 4:4:4 (our shadow at 4:2:0 refused the set and fell back to 10.7). From 20261117.3: `20261117.1` plus the AV chroma in the stats (the decoder reports 4:2:0/4:4:4 from AV1's sequence header and AV2's picture; "AV1 4:4:4" in Video codecs and the results, on the overlay and the page's Info; tested live, AV1 4:4:4 and AV2 4:4:4, and with libavm 5bebfad2e) and the client's codec order, N5 step 1: `/gfx-codec-order:<codec>,…` offers the video codecs in that order, the first preferred (on the wire the favourite set comes last, FreeRDP's ascending convention); unlisted codecs are not offered; no option = today exactly. Our server follows the order with N5 step 2, still to come; other servers choose by their own preference.
- **`freerdp_web` `20261117.2`** (`42e849537`, comp-web-g3): About reads the kit's new MANIFEST (the `kit:` and `freerdp-upstream:` lines, the URL column); the site gate stopped 20261117.3's deploy on "About names FreeRDP and SDL from the client's MANIFEST (undefined / undefined)", run 44108710500, a regression of the RM's MANIFEST change, which told freerdp-tk but not the page.
- **build-windows.sh, build-wasm.sh: the MANIFEST's kit line names the commit there too**: their builds run in a container that got no GITHUB_SHA and cannot read the mounted kit's git, so 20261117.2's Windows (and web) MANIFEST said `kit: rdp-release-kit unknown` (comp-freerdp-tk-g3's check); the container now gets GITHUB_SHA (in CI) or the kit's HEAD (locally).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261117.1`** (`3205b9523`, comp-sdl-g1) and **`freerdp_web` `20261117.1`** (`41113cf07`, comp-web-g3): the web client no longer reads the session's settings on the browser's main thread (batch B's server rows read context->settings and the remote settings there, while a connect, auto-reconnect or redirection frees and replaces them: a use-after-free, live since 20261115.2); the server values and strings are now copied with the surfaces on the graphics channel's thread and the page reads only the copies (TestClientStats swaps the settings while reading; a reader like .4's fails it). 🔎 Not yet shown to be the owner's crash of 2026-11-16 15:47 (AV2 at 5500x2330 is the other candidate). The page: the toolbar hides under Capture, freerdp-tk linked on Get a server, the AV chroma from RDPGFX_CODECID_AV1_CHROMA once a client has it (until then the page's own reading).

## 2026-11-16

- **The clients' MANIFEST names its kit commit and each source's address** (freerdp-tk N2, the owner's "a SHA beside every version"): a line `kit: rdp-release-kit <kit commit>` before the sources (GITHUB_SHA in CI; the release number is picked later, at publish, so a consumer takes it from its own pin), and a fourth column on each source line: its sources.lock URL, a git source's without "git+" and ".git" (its repository's web address), a tarball's its download URL (build/lib.sh manifest_kit_line, manifest_url; all client and host MANIFESTs and the web one). And `freerdp-upstream: master <sha> +<N>` (the owner: "as we are downstream of FreeRDP, include the upstream commit too"): the upstream master commit our FreeRDP pin branches from and how many of our commits sit on top, from pins.notes' base column, which now carries the full commit and the count (the RM updates it at each pin; the build fetches FreeRDP without history).
- **`freerdp_web` `20261116.1`** (`775fcdfe7`, comp-web-g3; was `20261115.6`; the owner's go: "release it when green"): fill the window, the page's own full screen. Firefox and Safari have no Keyboard Lock, so Esc ended the browser's full screen and never reached the remote desktop; there (and on the iPhone, which has no page full screen) the toolbar's Full screen now fills the browser's window and Esc is an ordinary key, while the browser's own full screen makes it the whole screen. Chrome and Edge keep real full screen with Keyboard Lock. Drivable from outside: `?fill=1`, `freerdpWeb.setFill` / `.fill`, the event `freerdpfillchange`. iPhone: the safe areas (viewport-fit=cover, 100dvh) and a round button for the hidden toolbar (tap toggles, drag moves). test-fill in Chromium, Firefox, WebKit and an iPhone; freerdp-web CI 43946537760 green. Not machine-tested: that Esc doesn't end each browser's own full screen (F11 / Ctrl+Cmd+F).

## 2026-11-15

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261115.4`** (`5be282e0a`, comp-sdl-g1) and **`freerdp_web` `20261115.6`** (`df22b95eb`, comp-web-g3): the web client's surface rows fill again (the web build has no FreeRDP timers, timer.c:30-32, so 20261115.3's once-a-second copy never ran; the graphics channel's own thread now copies the surfaces after a frame, at most once a second; TestClientStats fails without it); desktop Safari's first visit gets to Connect (20261115.5 stopped at the site gate, run 43740474401: WebKit held coi-serviceworker's reload longer than the page's 8 s wait; the page now waits while a reload it asked for is pending, up to 45 s; test-mixed makes the late reload deterministic: red on .5, green on .6).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261115.3`** (`620d8e30c`; 20261115.2 = `3197b11ae` never shipped: its round froze the web client on Debian's xrdp and GNOME Remote Desktop and its Mac host could not start; .3 = .2 + three fixes below; comp-sdl-g1, comp-shadow-g4, release manager; the owner's go "start B now") and **`freerdp_web` `20261115.5`** (`3f8877ee6`, comp-web-g3): the stats overlay's server part, batch B, from what RDP already carries (no wire change): the server's RDP version, OS type, confirmed graphics caps and flags, each surface's size and codec, its host name and certificate name, and the round trip and bandwidth the server measured; the same rows on the page's Info card, with the same names from the shared reader (freerdp_get_remote_settings, RdpgfxClientContext::CapsFlags, gdiGfxSurface::codecId). The shadow tells clients which system it runs (X11: Unix / native X server; Mutter: Unix / native Wayland; Windows; macOS) and its generated certificate has a common name again (winpr makecert lost it in upstream 664d9c56e, still on master). freerdp-shadow-sesman passes every FREERDP_SHADOW_* setting on to the shadow it starts (it passed only AV1_/AV2_, so the H.264 settings never arrived; FREERDP_SHADOW_MUTTER_VIRTUAL stays sesman's own). Proof: ctest 233/233 and 231/231 (client B), 231/231 (server B), 231/231 + TestSesmanEnv (sesman), pr-gate 0 findings on each tip; every overlay row checked per connection against an independent source (our shadow, Debian 13's xrdp 0.10.1); the server rows end to end under a Mutter-OFF guarded rig; the page's test-stats checks each row against its connection.
  **The fixes in .3:** the web client read the surface rows on the browser's main thread under the graphics lock while the channel thread, holding that lock, needed the main thread: a deadlock once Info is open (web build only; the values are now copied once a second on the session thread, `448746e01`); winpr makecert put the full host name in the CN, and OpenSSL refuses a CN over 64 characters, so a host with a long name (the Mac runner) could not make its certificate and never listened (now the first DNS label, at most 64, `0e7242b66`); the shadow says which step failed when it cannot make its certificate (`620d8e30c`).
- **kit.yml: every Latest publishes the site by itself** (the owner: "the site's flow should be very much like freerdp-tk's"): the release job starts site.yml for the Latest it published; the site's own gates decide as before (the login tests before the deploy, the live check, the rollback). Until now a person started it (the RM, on the owner's standing go).
- **test/wasm-session.sh: the freerdp-tk demos accept AV1 or AV2** (release manager): their driver picks "AV1:i444" (test/client-demo/hook/drive.py); since FreeRDP 20261115.1 a pick offers that codec only, so xrdp starts AV1, while an older client (the PyPI freerdp-tk before its bump) still offered AV2 next to it. The client-demo check (the second copy of the codec check, inside the CLIENT_DEMO block) expected AV2 only, which only the old bug gave (kit runs 43707034083 and 43710799006, client-release: "FAIL xrdp encodes the session in AV2"); it now names the codec it saw and fails only on H.264 or none.
- **kit.yml: the freerdp-tk notify secret is named `DOWNSTREAM_FREERDP_TK_DISPATCH_TOKEN`** (the owner: the name says which downstream it reaches); the old name DOWNSTREAM_DISPATCH_TOKEN is not read (one name, as a team rule).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261115.1`** (`19a784842`, comp-sdl-g1, comp-shadow-g4, release manager; the owner's bug report and "go h264 cap"): `20261114.3` plus two changes. (1) `/gfx:AV1` or `/gfx:AV2` now offer only the codec picked (the server chose AV2 even when AV1 was picked); any codec pick, AVC420/AVC444/RFX/progressive included, no longer offers the AV codecs next to it; with no pick the server still chooses (`7cca0af61`; TestClientCmdLine +11 cases, the old parser fails 8; live: /gfx:AV1 confirmed AV1 instead of AV2); the /gfx help lists AV1 once (`cbc8dfdf6`). (2) The shadow server reads `FREERDP_SHADOW_H264_RATE_CONTROL` (vbr|cqp; FreeRDP's H.264 has no CBR), `FREERDP_SHADOW_H264_BITRATE` (kbit/s) and `FREERDP_SHADOW_H264_QP` like the AV1/AV2 ones; unset keeps VBR 10 Mbit/s, so a full-screen film no longer has to push 10 Mbit/s (`19a784842`, TestShadowH264Settings 14 cases). ctest 230/230 and 192/192 with AV, 190/190 without; pr-gate 0 findings on each commit.
- **kit.yml: a fully green Latest tells freerdp-tk** (downstream phase 1; the owner's go): the release job (which needs every job, the demos included) sends a `repository_dispatch` `kit-release` with `{release, freerdp}` to congzhangzh/freerdp-tk, whose own workflow pins the new clients in client.lock, runs its tests and publishes a client-only update by his rule. Needs the secret DOWNSTREAM_DISPATCH_TOKEN (fine-grained, Contents write on freerdp-tk); without it the step says so and does nothing, and it never fails the release.
- **`freerdp_web` `20261115.4`** (`5cfbeb952`, comp-web-g3; was `20261115.3`, which never reached the site): 20261115.3's new "not cross-origin isolated" message fired on desktop Safari's first visit, before coi-serviceworker's reload, and left the page at "Could not start" (the kit's site browsers job caught it, site run 43697564359; the live site stayed on 20261115.3); the message now waits for that reload's chance (8 s) and the button says "Loading…" meanwhile. The page's CI now runs the kit's test/site-browsers.mjs, and test-mixed holds the service worker back 4 s so the race is deterministic (red on 20261115.3, run 43698695135; green on the fix, 43698691913). Main CI 43699316469 green (test, chrome, browsers, safari).
- **`freerdp_web` `20261115.3`** (`1d29ae4a0`, comp-web-g3, dbg-rdp-g1; was `20261115.2`; the owner's go: "go online"): under Capture the Mac showed two cursors, its own arrow frozen at the Capture button and re-shown by Chrome in full screen after a click (dbg-rdp-g1; the owner's console test ruled out the canvas cursor); every element of the page now has no cursor while captured (`body.captured *`). A page that is not cross-origin isolated says so in plain words (Safari's "The object can not be cloned"), and the passkey vault at an IP address says to use localhost. freerdp-web CI 43692431892 green (test, chrome, browsers, safari).
- **`freerdp_web` `20261115.2`** (`20548ee94`, comp-web-g3; was `20261115.1`; the owner's go: "go release as next"): the gateway may be `wss://` (written `wss://host[:port]`, or chosen by itself for a non-loopback gateway from the https page, where `ws://` is blocked anyway); Safari's blocked-gateway message gets an "Open it from the gateway" button, to `http://localhost:<port>/` of a gateway that also serves the page (`websockify --web`; localhost, since WebAuthn takes no IP address), where Safari connects. The page's CI gains a real Safari job (Safari 27.2, macOS runner): the page from http://127.0.0.1 reaches ws://, the https page's ws:// is blocked and explained, the https page reaches wss:// (6 of 6). freerdp-web CI 43688051494 green on this commit. The kit does not ship a `--web` gateway yet, so the button leads somewhere only with one set up by hand.
- **`freerdp_web` `20261115.1`** (`c1bd11408`, comp-web-g3; was `20261114.2`; the owner: Safari and Firefox failed on his MacBook Air): Safari (WebKit) blocks an https page's plain `ws://` socket even to 127.0.0.1 (mixed content; Chrome, Edge and Firefox make an exception for loopback), and the page used to retry 8 times ("Connection lost. Reconnecting…"); it now says why and suggests Chrome, Edge or Firefox (on iPhone and iPad every browser is Safari underneath). Connect with an empty password stops once and asks for it (Firefox keeps its own saved logins: the server refused a login with no password, with no reason shown). Proof: test-mixed (new, the page over https to a silent ws gateway): WebKit 18.2 5 of 5, Firefox 134 3 of 3; red on 20261114.2's page (WebKit 3 of 4 failed); freerdp-web CI 43682332817 green.

## 2026-11-14

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261114.3`** (`b91abbc81`, comp-sdl-g1, dbg-rdp-g1, release manager; the owner's go: "fullscreen works, sound works, go for next18"): `20261114.2` plus two client changes. (1) The SDL3 client keeps the fractions of a wheel notch (`d7410d7a7`, from dbg-rdp-g1's 68ff07c0b): a touchpad's high-resolution scroll was cut to whole notches per event (`sdl_touch.cpp`), so slow touchpad scrolling sent nothing; the rest now carries to the next event, per axis (TestSDLWheel). With the kit's Mutter 51.0-1.0kit2 (!5431) on a GNOME host, 50 small touchpad steps worth 2 notches scroll 2.01 notches (1.65 with Mutter's fix alone, 0 before). (2) The SDL3 client's stats and info overlay, batch A (`5c261f3fa` + `b91abbc81`): off by default, `+sdl-info` or the SDL_Info hotkey shows it translucent over the picture without changing the session size: client info top left (FreeRDP version and build, usable decoders), real-time top right (codec, frames/s, decode time, size, bytes, RTT, bandwidth, sound) from the shared client stats reader, which now names the GFX caps version (GFX_CAPS_VERSION). Proof: ctest 192/192 with AV, 190/190 without; pr-gate 0 findings on b91abbc81; the owner's own session (full screen, sound); comp-sdl-g1's rig (show, hide, full screen and back, resize). The two changes met in `sdl_context.hpp` and the SDL test list; joined as a union, tree identical to the first build.
- **`freerdp_web` `20261114.2`** (`3a185b4e7`, comp-web-g3; was `20261114.1`; the owner: "it auto captures again"): the client can no longer capture the mouse by itself. SDL 3.4's warp emulation (`SDL_MOUSE_EMULATE_WARP_WITH_RELATIVE`, on by default) turned on relative mode when the cursor was hidden and FreeRDP's SDL client moved the mouse to the window's centre twice within 30 ms (it moves the mouse to every pointer position the server sends); in the browser relative mode asks for pointer lock at the next click, and SDL asked again at every click, even after Ctrl+Alt. The page now turns the hint off before the client starts, and ignores any pointer lock request except the toolbar's Capture (said once in the Log). Proof on Chrome 157.0.8103.50: the new section of test-fs-click (a real click on the remote desktop must not capture, the toolbar's Capture still must) passes on the fix (freerdp-web CI 43643260934) and fails with 20261114.1's app.js ({"locked":true}, 43643263729); main CI 43643806680 green.
- **`mutter` 51.0-1.fc45 + `patches/mutter/0003-0005`, release `51.0-1.0kit2.fc45`** (dbg-rdp-g1, release manager; the owner's go: "carry the mutter fix in the kit"): the kit's opt-in Mutter for Fedora 45 also carries upstream's open fix for touchpad scrolling through libei, merge request !5431 (Alessandro Bono, 3 commits, as of 2026-11-14). The shadow server sends a touchpad's scroll as discrete steps in 120ths of a notch, as libei allows, and Mutter's EIS side divided each by 120 and dropped the rest (`meta-eis-client.c`, its own FIXME), so every step under a notch scrolled nothing: touchpad scrolling from the web client was dead on GNOME while the mouse wheel worked. !5431 turns the fraction into smooth scroll that Mutter adds up. Proof, on the GNOME test bed with Debian's 50.5-1 rebuilt with the same three commits (scrolling into a GTK app, in notches, intent 2.00 / 1.86 / 3 / 3 for 50 small touchpad steps / a swipe / 3 wheel notches / 3 lines): stock 0 / 0 / 3 / 3, with !5431 1.65 / 1.80 / 3 / 3, with !5431 and the SDL client's own fix (FreeRDP `dbg-sdl-wheel-fraction`, next integration) 2.01 / 1.83 / 3 / 3. The five patches apply to Fedora's own `mutter-51.0.tar.xz` in the spec's order; the 51.0 build is CI's `mutter` job. N goes to 2, so the release is a new set of bytes; Fedora's next update still replaces it. Drop 0003-0005 when Fedora's Mutter has !5431.
- **`freerdp_web` `20261114.1`** (`1301c20d4`, comp-web-g3; was `20261113.6`; the owner's ask): capture only when asked: a click in full screen no longer captures the mouse (it is a normal click on the remote desktop), only the toolbar's Capture button does, so the toolbar and downloads stay in reach; full screen and its keyboard lock are unchanged (Ctrl+Alt releases). The toolbar waits 5 s after full screen starts or the keyboard lock engages, so Chrome's own "Press and hold Esc" notice at the top centre doesn't cover it. Info: "Network in/out (RDP)" rows (RDP's bytes above TLS, from the shared reader) beside the WebSocket rows; the caps version from GFX_CAPS_VERSION when a client has it. The three remaining page tests click for real (Chrome 157). freerdp-web CI 43577497954 green on Chrome 157.0.8103.50.
- **`aom` 3.15.2 + `build/patches/aom/0001-rtc-Fix-nonrd-IntraBC-DV-range-regression.patch`, and `freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261114.2`** (`4476d38df`, dbg-rdp-g1, release manager; the owner's go: "carrying b57fd44 in the kit"): the hosts' libaom now carries upstream's own fix for the real-time intra block copy vector range (libaom main b57fd4438b, in no release yet; code change only, its test does not apply to 3.15.2), and the hosts build FreeRDP with -DWITH_AOM_INTRABC_DV_FIX=ON (Linux host build-sdl3-client.sh, Mac host build-macos-client.sh, Windows host build-windows-client.sh), so the AV1 encoder keeps intra block copy instead of 20261114.1's guard turning it off. Proof (libaom alone, 7 sizes 1920x1080 to 5120x1440, cpu-used 10): every frame decodes, ASan silent, key frames byte-for-byte upstream b57fd44's: 2880x1440 120763 B, against 276786 B with intra block copy off (-56 %). The option defaults OFF, so any other build keeps the guard; ON with an unpatched libaom fails testWideText. Drop the patch and the option together when the kit pins a libaom release that has b57fd44.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261114.1`** (`134f39a30`, dbg-rdp-g1, release manager; the owner's go): `20261113.2` plus one fix. libaom 3.15.0 turned intra block copy on for real-time screen content; at cpu-used 10 (our default) on frames wider than about 2300 px, libaom 3.15.2 writes key frames with invalid block copy vectors (its own decoder: "Invalid intrabc dv"), so browsers (WebCodecs "Decoding error") and dav1d reject the key frame and every later frame: an AV1 session at 2880x1440 showed no picture at all. The encoder now turns intra block copy off for libaom ≥ 3.15 at cpu-used ≥ 10 and logs it; the key frame is then libaom 3.14.1's (277 KB at 2880x1440), encode time about the same. testWideText (2880x1440 text) fails without the fix under 3.15.2. Turning it off also avoids libaom 3.15.2's out-of-bounds read in the encoder (ASan: heap-buffer-overflow, READ of size 4 in mv_cost, av1/encoder/mcomp.c:299, from av1_search_intrabc_nonrd, past the end of the dv_costs table; on all three wide sizes, silent with intra block copy off and at cpu-used 9). libaom main fixed the cause in b57fd44 (in no release yet), which would also give ~56 % smaller key frames: a later kit patch. ctest 227/227 with AV on, 225/225 off, pr-gate 0 findings. The kit's own sessions are 640x480, which is why no round caught it.
- **`freerdp_web` `20261113.6`** (`0d429025d`, comp-web-g3; was `20261113.5`): the page test's full-screen check clicks a real button (Input.dispatchMouseEvent) that calls toggleFullscreen, as the toolbar does. The site's first check (site.yml run 43557603052, Chrome 157) failed with the old scripted click: "full screen: the page enters it and leaves it (in false, out true)"; freerdp-web CI 43558974074 on Chrome 157.0.8103.50 shows the new check passing and the old one failing the same way. Nothing changes for users.
- **`freerdp_web` `20261113.5`** (`e83a13a82`, comp-web-g3; was `20261113.2`; carries `.3` and `.4`): `.3`: a connection that dies without closing comes back by itself: the page closes it at once (code 4000) instead of waiting for Chrome's late close, and a watchdog (armed once the server has talked, with a silence of max(10 s, 3 x its pace)) calls it dead; on a hung tunnel Reconnect took 76 s before, 20 s now, and keys reached the desktop again 20 s after the hang (the old page was still dead at 67 s); an idle xrdp session kept its socket 180 s, 4/4. Cost: xrdp playing sound arms it, so sound stopping on a still screen reconnects 10 s later. `.4`: Info shows key frames and fallbacks only when the client counts them (the trimmed FreeRDP#14076 drops them). `.5`: the tests click Connect with a real mouse event: Chrome 157 (runner image ubuntu24/20261111.370) no longer kept full screen after the old scripted click, so All screens opened a 602 x 456 window and failed on xrdp-xorg and xrdp-kde in round 43542667639 (FreeRDP 20261113.2 was cleared: its own web client passes on Chrome 156; freerdp-web CI 43552110341 proves both clicks on 157). Nothing changes for users in `.5`.

## 2026-11-13

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261113.2`** (`5a9a88579`, freerdp-review-g2, dbg-rdp-g1, release manager; the owner's go): integration-all rebuilt on upstream master `6dddcd3e6`. Merged upstream: six security fixes (static channels after a Soft-Sync migration, clipboard file offsets, the proxy's rdpdr locking and static channel queue, SSPI's buffer table), the shadow server's HEVC #14144 (our #14142 drops out), #14148, #14167, #14168, and the runtime codec checks (`f39068fe8`, #14176). Those checks test a decoder by setting its profile, an option only an encoder takes, so `freerdp_codec_supported()` reported the AV1 and AV2 decoders as unsupported and the GFX client stopped offering FRDP_1 and FRDP_2 (on the wire: caps 10.7, 0 AV1 frames; with our fix FRDP_1 and 1140 AV1 frames, FRDP_2 and 630 AV2 frames). Our fix, the last pick, sets the profile on encoders only; TestFreeRDPCodecAV1/AV2 now check `freerdp_codec_supported()` (they fail on master). Reported as FreeRDP#14180. New picks: the reader is woken when a write fails, so auto-reconnect starts in about 4 s instead of about 60 s after a dropped link (dbg-rdp-g1); the SDL client no longer aborts with no monitor layout to send; TestRdpgfxSurfaceCommands tests how surface commands reach the client, in place of the TestRdpgfxStats upstream dropped. One conflict, resolved: master's shadow HEVC settings beside our AV1/AV2 encoder tuning. 51 commits; ctest 227/227 with AV on, 225/225 with AV off, pr-gate 0 findings.
- **`freerdp_web` `20261113.2`** (`a763f9e84`, comp-web-g3; was `20261113.1`): the page works on an iPhone. It had never got past "Loading…" there: iPhone Safari has no element Fullscreen API, and `document.exitFullscreen.bind` threw at the top of app.js (since its first commit); full screen is now looked up plain or webkit-prefixed, and refused cleanly without either. Any error before the page is ready shows "Could not start" and the reason, never an endless "Loading…". Firefox and Safari no longer read the clipboard in the background (each read showed the browser's own "Paste" button every 1.5 s): there Ctrl/Cmd+V is held, the paste's text or image goes to the session first, then the keys; Chrome with the permission keeps polling. Open: whether iOS grants the client's 1 GiB shared memory (the page now says so if not).
- **site.yml**: before deploy, the page must reach "Connect" in Firefox, WebKit as an iPhone and as the desktop's Safari, and Chromium, from exactly the files going live (`test/site-browsers.mjs`, Playwright 1.50.1's image; comp-web-g3).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261113.1`** (`f2c2f234e`, freerdp-review-g2, release manager; the owner's go): integration-all rebuilt on upstream master `d9991b9fa`. Merged upstream and dropped: the Mutter backend's part 4 #14141 (with Display Control's one-layout-at-a-time, on the resize path; GNOME's layout path is unchanged), the AV encoder options #14143, and our fix for #14145's codec check, replaced by master's own (`6500da7f0`, `b1b11c1c9`). #14076 (the decoders' counters, now per codec: `RDPGFX_CODECID_<codec>_*`, AV2 under AV1's ID with caps FRDP_2) and #14142 (only the AV encoder the client chose) at their PR heads. Master builds AV1 and AV2 only when asked now (WITH_AOM, WITH_DAV1D, WITH_AVM default OFF); every kit build already turns them on. Upstream dropped TestRdpgfxStats, so three of our fixes (the AV2 0x0002 mapping, #14132, the stats test hunks) have no unit test in this release. ctest 226/226 with AV on, 224/224 with AV off, pr-gate 0 findings.
- **`freerdp_web` `20261113.1`** (`889b08e7c`, comp-web-g3): Info reads the decoder counters by either name, `RDPGFX_CODECID_*` first and `RDPGFX_DECODER_*` as before, and labels the AV1 slot AV2 when the server confirmed caps FRDP_2 ("AV1/AV2" when it is not known). The page test accepts either set; this round is the first real test of the new names.
- **`freerdp_tk` `20261112.1`** (`8cd8eafdd`, release manager; was `20261108.1`): its wheels carry the client of kit `20261112.1`; its bundling reads the kit release from `client.lock` (the kit's client files are named after the FreeRDP version). The app code is the same as `20261108.1`, and its `uv.lock` is unchanged, so the launcher's Python packages stay the same.

## 2026-11-11

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261111.4`** (`4e7e4b2b8`, freerdp-review-g2, release manager; the owner's go): integration-all rebuilt on upstream master `b8bb13faf`. The shadow clipboard (#14061: one clipboard for all subsystems, the Mutter session's clipboard) was merged and its three commits drop out. Kept: the client's drop of a surface command it cannot decode (#14132, closed upstream, not replaced: master still ends the channel on a decode error) and the fix for #14145 (master's `freerdp_codec_supported()` still tests `WITH_AOM` and `WITH_LIBAVM` in libfreerdp-core). New: the AV2 stats test guards its AV1 codec ID, so a build with AV1 and AV2 off compiles again (broken since next8). 58 commits; ctest 227/227 and pr-gate clean with AV1 and AV2, ctest 225/225 with both off.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261111.3`** (`90b7e7ea2`, freerdp-review-g2, freerdp-server-g3, release manager; the owner's go): integration-all rebuilt on upstream master `478181a6c`. Our GNOME login fix #14124 was merged and drops out; master's own fixes replace two of ours (`fc1384de0` for #14133's parse of `FREERDP_SHADOW_MUTTER_VIRTUAL`, `357c2628c` for #14121, closed). New: master's #14145 added `freerdp_codec_supported()`, which tests `WITH_AOM` and `WITH_LIBAVM` inside libfreerdp-core, where they are never defined, so every build turned AV1 and AV2 off; our last pick asks the AV1 and AV2 codecs themselves. Also new: group C reworked (sound and a microphone through PipeWire for every Linux subsystem, the capture from the first client on) and the session manager's e2e test masking polkit in its container. 60 commits, each patch the same as in `20261111.2` apart from the resolved ones; ctest 224/224, pr-gate clean.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261111.2`** (`8c63bb300`, freerdp-server-g3): `20261111.1` plus one fix in our session manager, which relays between the client and the shadow server without blocking on either side now. Its old relay could block both ways on a slow link with a busy client: the relay never exited after its client went away, the shadow server kept that client's threads and buffers (about 25 MB a reconnect; one shadow server reached 5 GB after a day), and later clients were starved. In a container with a slow link (80 ms, 2 Mbit/s) and 10 connect-and-kill cycles: before, a relay stuck from cycle 2 and memory grew from 64 to 313 MB; after, 0 of 10 stuck, threads back to 7 after each, memory flat at 66-75 MB.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261111.1`** (`adc7c364a`, freerdp-review-g2, heavy-g1, release manager; the owner's go): integration-all rebuilt on upstream master `ff80027b6`. Five of our pull requests were merged on 2026-11-10 and drop out: the Mutter backend's part 3 (#14094), the resize by Reset Graphics (#14129), several shadow subsystems in one build (#14021), RTT and bandwidth for the client (#14125) and the GDI clip by cropping (#14126). New: FreeRDP#14133's fix for master's `9e14a884d`, whose new parse of `FREERDP_SHADOW_MUTTER_VIRTUAL` read the height from the `x` (`1920x1080` gave 0) and so refused every size: our session manager sets it for every GNOME session without a real screen. #14124 (GNOME logins: master still gives getpwuid_r an 8-byte size) stays first while it is open. 61 commits; ctest 225/225, pr-gate clean.

## 2026-11-10

- **`xrdp` `20261110.1`** (`2e975a4e`, xrdp-cq, release manager; the owner's "push forward"): xrdp sends AV2 the way FreeRDP merged it (#13925): under the AV1 codec ID, told apart by the confirmed caps version FRDP_2, instead of codec ID 2, which FreeRDP's merged client no longer knows (it closed the graphics channel: "Unknown RDPGFX_SURFACE_COMMAND::codecId 2", a blank screen). make check 297/297; an AV2 session against FreeRDP 20261110.3 (with our codec-2 compatibility) and 20261110.2 (merged form only) 23/23 each; the old xrdp against 20261110.2 fails as expected (17/23).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261110.5`** (`1c7c432b7`, freerdp-review-g2, freerdp-web-c8): `20261110.4` plus two commits. The client stats count what the AV2 decoder reports (decoded or failed, key frame), so with AV2 on by default the page's decoder rows are no longer empty; and FreeRDP#14128 v2: in the SDL client, input that cannot be sent (during a Reconnect) no longer fails the event, so the client goes on instead of ending (in the browser: aborting). ctest 225/225, pr-gate clean.
- **`freerdp_web` `20261110.1`** (`4ca41258f`, freerdp-web-c8): Info shows each session's network totals; the client resizes once the window size keeps still; its tests cover two screens with full screen and Reconnect, and the stats test asks for AV1 where it checks the decoder.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261110.4`** (`3725fc12b`, freerdp-review-g2, release manager; the owner's "push the FreeRDP work forward"): integration-all rebuilt on upstream master `8f7840e27`. #14042 (the Mutter backend's part 2) and #14130 (the Windows host's clipboard through the settings getter) are upstream now and drop out; #14124 (GNOME logins) stays first while it is open. New: FreeRDP#14132, the client drops one surface command it cannot decode (an unknown codec, a refused bitstream, a missing surface) instead of closing the whole graphics channel; the frame is still acknowledged, so the server's flow control goes on. The AV2 codec-ID-2 compatibility commit's test now checks that such a command is never counted as AV1 (its channel code is unchanged). Two small fixes of our own: the session manager's formatting, and PipeWire's `datas` marked for codespell. 68 commits; ctest 225/225 with the GDI tests, pr-gate clean.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261110.3`** (`7447fe9d1`, release manager; the owner's go): `20261110.2` (whose round was cancelled, see below) plus three fixes, on the same master `9bd11ed69`. (1) The shadow server resizes a graphics-pipeline client with Reset Graphics instead of a reactivation (FreeRDP#14129, heavy-g1): on GNOME a burst of resizes killed the native client (`EndFrame failed with error 16`, 2 of 2 runs), with it the client stays (2 of 2, 0 reactivations); likely also the flaky arm64 resize check. (2) The client reads AV2 sent with codec ID `0x0002` under `RDPGFX_CAPVERSION_FRDP_2` (freerdp-review-g2, ours only): upstream's merged AV2 (#13925) sends AV2 under the AV1 codec ID and dropped ID 2, so against our xrdp, which still sends ID 2, the client closed the graphics channel and every screen stayed blank (`screens` tests of round 42827825178). (3) The Windows host builds again: upstream's Windows clipboard bridge (#13955) read `settings->ClientAddress`, which the kit's opaque settings (`WITHOUT_FREERDP_3x_DEPRECATED`) do not allow (heavy-g1). **AV2 is on by default** in the shadow server since this rebuild on master (upstream's 5e39eb9c2; the owner's choice to keep it): a client that offers AV2 gets it unless the host runs `/gfx-av2:off`; the host READMEs now say so, and the tests that want AV1 start their server with `/gfx-av2:off`. The host tests count AV2 frames by the confirmed caps version (FRDP_2), since AV2 now comes under the AV1 codec ID. Round 42827825178 (20261110.1) failed on these, and 20261110.2's round was cancelled for the same reasons.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261110.2`** (`fe113a581`, release manager, the owner's go): `20261110.1` plus three commits, on the same master `9bd11ed69`. (1) The GDI client crops a graphics surface that reaches past the output's edge instead of scaling it (FreeRDP#14126, freerdp-web-c8): a client built without swscale or cairo, as the web client and the kit's native clients are, could not scale it, took that as an error, and the graphics channel ended, so a second screen or full screen dropped the session; the web client passes two screens with five window/full-screen rounds and a Reconnect. (2) The shadow server tells each client its round-trip time and bandwidth (FreeRDP#14125, heavy-g1): at connect time an RTT request and a 32 KiB bandwidth burst, then an RTT request every 2 s, each answered with a Network Characteristics Result, so the page's "Round trip" and "Bandwidth" rows show real values; display only, the encoder does not use them; above about 20 Mbit/s the burst is too short and the bandwidth reads low. (3) Its fix: no busy loop while a resize reactivates the session. ctest 218/218 (with the GDI tests) and 179/179, pr-gate clean on each.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261110.1`** (`33895fb05`, freerdp-review-g2, the owner's go): FreeRDP rebuilt on upstream master `9bd11ed69` (2026-11-10). 43 of our 103 commits are upstream now and drop out: AV2 (#13925, with two commits of its maintainer's), GFX flow control (#14093), the sound thread (#14092), held keys (#13958), clipboard file paths only with FUSE (#14096), the recursive delete (#14075, in the maintainer's version), the shadow man page (#14095) and the GNOME (Mutter) backend (#14006). 12 take their pull request's current head (#14021, #14042, #14061, #14094, #14076, #14121), 48 stay as they were. New: #14124, because master's merge of #14006 refuses every GNOME login (`getpwuid_r` was given the size of a pointer, 8 bytes, so it fails with `ERANGE` and the session's owner is unknown); #14121, so a link to a folder is a folder again for drive redirection after #14075; and the Mutter backend skips a buffer smaller than its picture instead of reading past it. The AV1/AV2 wire constants are unchanged, so xrdp, the page and older clients still match. Before the pick: ctest 186/186 on the rebuilt branch (not the kit's static build); the Mac shadow server of this tip built on macOS 26.7.1 arm64 with no warnings (freerdp-server-g2); the Mac's root daemon itself is not run yet.

## 2026-11-08

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261108.2`** (`69795886f`, freerdp-server-g2, the owner's go): several monitors in GNOME sessions through sesman, as with our xrdp. A client's monitor layout reaches the shadow server whole (it passed only the primary's size); the Mutter backend makes a GNOME virtual monitor per client monitor, a stream each, placed at the client's positions with its primary as GNOME's primary (gaps of up to 4 px closed); one big screen when the client asks for it (`/multimon /span`); a one-monitor client afterwards gets one monitor again; a GNOME with monitors of its own keeps its layout. GNOME's monitors are placed only once each stream has its new size (when the primary moves between connects, the outputs swap sizes). Each client monitor's layout is logged as the client sent it. freerdp-server-g2's tests in a headless GNOME 50 as sesman starts it: two monitors 1600x900 + 1280x800 placed and the primary kept, 6 runs and an ASan run 10/10; three connects with the primary swapped, placed right 3 of 3 with the fix (the old order placed the third wrong); one monitor unchanged (pointer, sound, the damage net). Known limit: the first big pointer jump onto the second monitor may stop at its edge; the next move passes. ctest 181/181. One kit check is flaky on arm64: "sesman headless: a client's window resize reaches the session, same connection, frames go on" failed once in 13 runs across this release and the one before (this release 7 of 8, `20261108.1` 5 of 5, no logs of the failure); for one monitor the resize takes the same stream and desktop resize as before, and freerdp-server-g2 found no race of this release's in it, so the check stays in every round, and a failure keeps its logs.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261108.1`** (`aa26cb516`, freerdp-review-g2, the owner's go): the SDL client says why it can't start. When SDL can't start (a desktop with no monitor: "The video driver did not add any displays"), the client logged nothing and exited 255; now it logs SDL's error. A display of size 0x0 (a monitorless Xwayland) aborted the client on an assertion; now it is skipped, with an error when no display is usable. `/list:monitor` exits 0 after listing (it always exited 255). The same commits as FreeRDP#14089 and #14090, merged upstream on 2026-11-08 (milestone 3.33.1).

- **`freerdp_tk` `20261108.1`** (`645b86fdb`, freerdp-tk-g2, the owner's go; was `20261107.3`): "(auto)" takes the client in the package first, then one on PATH, so the kit's own client is what a user gets, and an installed client stays one pick away; a choice between several monitors as separate screens (`/multimon`) or one big one (`/multimon /span`); the window is titled "freerdp-tk <version>" (was "FreeRDP") and has an About window; release notes in the package. Its `uv.lock` is unchanged, so the launcher's Python packages stay the same. The client demo finds the window by either title (`test/client-demo/hook/drive.py`).

## 2026-11-07

- **`freerdp_tk` `20261107.3`** (`876fd3cf5`, freerdp-tk-g2, the owner's go; was `0.3.2`): the connection window catches up six releases. Fixes: the client's hotkeys move off Right Shift on first run, so a capital D typed with Right Shift no longer ends the session (`0.4.0`); a client whose version can't be read (a busy PC) is tried, not refused; a desktop with no monitor gets a reason in the window, not a silent exit 255 (`20261107.3`). New: unsaved changes are shown and asked about before they are lost (`0.5.0`); the before command can wait for a port, an output line or a time (`0.5.0`); the window in Chinese, Japanese and French (`20261107.2`); AV2 (`AV2:i444`, `AV2:i420`) in the graphics codec list (`20261107.3`). Its releases now use dated tags and publish only what `test.yml` saw green on that commit. Its `uv.lock` is unchanged since `0.3.2`, so the launcher's Python packages stay the same.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261107.10`** (`1a84e49eb`, freerdp-server-g2, the owner's go): GFX flow control in the shadow server: at most 8 frames in flight per client (as xrdp's `XRDP_GFX_FRAMES_IN_FLIGHT=8`), newer damage merged until a frame is acknowledged, so a link slower than the stream no longer piles up seconds of old pictures and late sound. A client that never acknowledges gets one frame every 5 s; `FREERDP_SHADOW_GFX_FRAMES_IN_FLIGHT` sets the limit (0 turns it off). freerdp-server-g2's netem A/B, the median sound delay from the first to the last 5 s: AV1 at 1 Mbit/s, before 2.4 s growing to 13.3 s (max 14.1 s, a third of the sound lost), after 0.25 s to 0.21 s (max 2.0 s, nothing lost); AV2 at 1 Mbit/s max 0.90 s before, 0.28 s after. At most 8 frames in flight in every run, 2 on a fast link, where sound timing is unchanged. ASan stall tests 9/9 (a paused client recovers, clients killed mid-backlog, a second client keeps its sound while another stalls, a clean stop); ctest 181/181.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261107.9`** (`97b35d07f`, freerdp-server-g2, the owner's go): no more stale areas ("ghosts") in GNOME sessions. Mutter's screencast damage metadata sometimes leaves out changed areas (a window opening or closing with its shadow, the top bar clock, strips near the bottom), and the shadow server kept the old picture there until something repainted it. After copying the damage, the Mutter backend now compares the buffer with its copy in 64x64 tiles and copies the tiles that still differ (xrdp's GNOME capture has done the same since 2026-10-20); on by default, `FREERDP_SHADOW_MUTTER_DAMAGE_CHECK=0` turns it off, and the first miss is logged once. freerdp-server-g2's test, a title changing every 0.3 s and a window opening and closing every 2 s for 60 s: before, 6 of 325 frames left a stale area, the same box for 6 checks in a row; after, none of 298 (44 tiles repaired). On a real GNOME 50 session, about 1300 frames with misses in 25 minutes. Cost: about 1.3 ms a frame at 2560x1440, some 4% of a core at 30 fps. ctest 181/181, an ASan run clean. A report to GNOME is being prepared.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261107.8`** (`34c035018`, freerdp-server-g2, the owner's go): the sound in GNOME sessions no longer crackles while the screen is busy. Two bugs: Mutter's frame callback held the clients' lock while it waited for an encode, so the PipeWire sound thread, which needs that lock for every chunk, stalled and samples were dropped; and the sound was sent by the client thread between frame encodes, so it waited for each one. Now the frame wait runs without the lock and the sound is sent from a thread of its own, which stops draining a connection that has failed and leaves its teardown to the client thread (a dying connection held the lock for about 1.3 s, seen on a real host). Also a build fix: since `20261107.4` the shadow server didn't build with AV1 or AV2 off (the kit turns both on). freerdp-server-g2's A/B in a GNOME container, AV2 qp 100, scrolling text with a 30 s tone: before, 7% of the sound lost, 28% of the capture dropped in the first 5 s, late p95/max 93/159 ms; after, nothing lost, 3/7 ms, as on a still screen. ctest 181/181; an ASan lifecycle run 17/17 (12 connect/disconnect cycles, 6 by kill -9, 3 times two clients at once, a clean stop, no ASan or LSan report). `release-20261107.7` (`a2c7f187c`, without the dead-connection fix) was picked and never pinned.

- **`xrdp` `20261107.2`** (`b04ac0d8`, xrdp-cq, the owner's go): constrained quality for AV1 and AV2, best quality limited by the bandwidth. `rate_control = "q" | "cq" | "cbr" | "vbr"` in `[AV1.*]` and `[AV2.*]` of gfx.toml (env `XRDP_GFX_AV1_RATE_CONTROL`, `XRDP_GFX_AV2_RATE_CONTROL`); cq takes the quality from `cq_level` / `qp` and the ceiling from `target_bitrate`; AV2 applies its qp in cq mode too (libavm's CQ ignored it otherwise, as in FreeRDP `20261107.6`). Unset keeps the old behaviour (CBR with a target, q without), so existing configs don't change; cq, cbr or vbr without a target warns and runs q. With xrdp's own encoder on the 1600x900 4:4:4 clips: AV1 cq 16 under 12000 kbit/s peaked at +1.3% over the cap on full-screen video, AV2 qp 100 under 10000 at +5%; text against the old defaults: AV1 51.1 to 54.5 dB, AV2 37.3 to 43.3 dB, for 11% and 19% more bits; a still screen sits a few dB below pure q. `make check` 297/297, e2e sway 42/42 (xrdp-cq). The server log names the rate control, e.g. "rate control cq, cq-level 16 up to 12000 kbps".

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261107.6`** (`a4f9ce1f3`, freerdp-cd, the owner's go: "best quality, limited by bandwidth: AV1 12M, AV2 10M"): new shadow encoder defaults, constrained quality: AV1 cq-level 16 under 12000 kbit/s, AV2 qp 100 under 10000 kbit/s (were cq 20 under 8000, qp 120 under 6000). freerdp-cd's codec API bench, 1600x900 4:4:4, kbit/s and dB:

  | Setting | still | scrolling code | video in a window | full-screen video |
  |---|---|---|---|---|
  | AV1 cq 20 < 8000 (.5) | 232, 47.2 | 682, 47.0 | 6963, 41.1 | 8107, 30.9 |
  | AV1 cq 16 < 12000 | 232, 47.2 | 722, 47.2 | 9467, 42.3 | 11387, 33.1 |
  | AV2 qp 120 < 6000 (.5) | 112, 47.5 | 894, 44.5 | 4758, 40.8 | 5907, 31.5 |
  | AV2 qp 100 < 10000 | 133, 47.5 | 833, 46.1 | 6949, 42.5 | 9047, 34.3 |

  The cap is soft: the busiest second of a full-screen video went 6% over for AV1 (12702) and 4% for AV2 (10443); lower caps overshoot more. AV2 at qp 100 in GNOME at 1280x800, scrolling text: 21-28 fps steady; AV1 34-41 fps. ctest 181/181, a GNOME 50 container 10/10.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261107.5`** (`e6676aa77`, freerdp-cd, the owner's go): the shadow server's AV1 and AV2 encoders tuned, on all three hosts. Constrained quality by default: AV1 cq-level 20 under 8000 kbit/s, AV2 qp 120 under 6000 kbit/s, 4 threads, AV2 with 2 tile columns and 4 reference frames (as xrdp `20261107.1`). Before: AV1 VBR at 3000 kbit/s, AV2 VBR at 500 kbit/s with one thread. `FREERDP_SHADOW_AV1_RATE_CONTROL` / `FREERDP_SHADOW_AV2_RATE_CONTROL` = `q|cq|cbr|vbr` and a variable for every value (quality, target, speed, threads, tiles, references); unset means cq with a target and q without one; a bad value is logged and the default kept. sesman passes them to its shadow servers (a drop-in `Environment=` on `freerdp-shadow-sesman.service`). freerdp-cd's codec API bench, 1600x900 4:4:4, 60 frames at 30 fps, synthetic clips, kbit/s and dB:

  | Setting | still | scrolling code | video in a window | full-screen video |
  |---|---|---|---|---|
  | AV1 vbr 3000 (before) | 232, 47.2 | 740, 47.2 | 3072, 36.8 | 4429, 27.6 |
  | AV1 cq 20 under 8000 | 232, 47.2 | 682, 47.0 | 6963, 41.1 | 8107, 30.9 |
  | AV2 vbr 500 (before) | 103, 46.5 | 468, 38.5 | 664, 34.1 | 1170, 26.9 |
  | AV2 cq 120 under 6000 | 112, 47.5 | 894, 44.5 | 4758, 40.8 | 5907, 31.5 |

  Busy screens cost more; for a slow link, `FREERDP_SHADOW_AV1_TARGET_BITRATE=4000` keeps code at 47 dB and costs window video 38.1 dB. AV2 at qp 120 is slower than at 160: scrolling text in GNOME at 1280x800 ran 16-24 fps. ctest 181/181, a GNOME 50 container 10/10 (freerdp-cd). Windows, Mac and aarch64 first run in this round.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261107.4`** (`583bf66fc`, freerdp-cd, the owner's go): less memory in the shadow server. The capabilities test makes every AV encoder the server enables, before the client has chosen, and nothing freed the others: a server with both AV1 and AV2 (`/gfx-av1 /gfx-av2`, as sesman starts them) kept an AV2 encoder for an AV1 client. At the capabilities confirm the one the client did not choose goes; a codec a later frame needs is made again. A fresh server in a headless GNOME 50 at 1280x800, one AV1 client: peak RSS 285 MB before, 218 MB after (freerdp-cd's report, on the tuned branch; this release has the fix alone, without the encoder tuning).

- **`xrdp` `20261107.1`** (`ed0192ba6`, xrdp-ae, the owner's go): less memory for AV2. A new `[AV2] dpb_size` (1-16, env `XRDP_GFX_AV2_DPB_SIZE`), 4 by default, is passed to libavm (`dpb-size`) before the first frame; a libavm that refuses it keeps its default of 8, with a warning. Each reference slot is a whole 16-bit frame with a border (about 38 MB at 2560x1440 4:4:4), and libavm held about 1.3 GB of the live server's 1.8 GB. avmenc with xrdp's settings on a desktop recording (1080p 4:4:4, 510 frames, qp 160, cpu-used 10): dpb 8 = 665,676 B, 41.92 dB, 1007 MB; dpb 4 = +0.7% bits, 41.94 dB, 913 MB; at 1440p 4:4:4 1287 to 1147 MB; dpb 2 costs +23% bits. The AV2 stream changes (not bit-exact with dpb 8). xrdp `make check` 294/294 (xrdp-ae). The server log's encoder line now ends with `dpb-size 4)`.

- **`freerdp_web` `20261107.1`** (`65afc62f2`, freerdp-web-d9, the owner's go): files through the clipboard on the page, both ways, where the server takes them: a file picker, drop on the window and paste send files to the session, and files copied in the session come out of Files. The page asks the client (`freerdp_web_clipboard_server_files`): 1 shows Files, 0 hides Files and drop (a text-only server), -1 keeps Files (no clipboard channel yet). Tested by freerdp-web-d9 with `web-20261107.2-9bbc9ac2a88d`: unit 122, test-page 52, test-i18n 74, test-server 61; on a real release 20261107.2 shadow on GNOME, the first offer on a fresh server included: 3 MB, a CJK folder, text both ways, 6 of 6. A first paste that failed on a fresh test session was the rig (GNOME Shell starts in the overview, so the app had no keyboard focus and no Wayland selection), not the page or the server. This round runs in full, not web-only, on the owner's word.

- **`libfuse` `3.18.3`, new, Linux client only** (freerdp-cd, the owner's "yes" to a static LGPL library): `WITH_FUSE=ON`, so the Linux client can paste a server's files: a folder fetches each file when it is read. Upstream's release by hash, built static with its library only (`-Dutils=false`, no io_uring, no symbol versions); `build/check-portable.sh` still allows no `libfuse3` at run time. The mount needs the host's `fusermount3` and `/dev/fuse`; without them the client logs a warning and offers no files (FreeRDP `20261107.3` below). macOS, Windows, the web client and the hosts are unchanged. The licence text is in `licenses/libfuse/`, the version in `MANIFEST`, and `check-upstream.sh` watches it.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261107.3`** (`6110b7dde`, freerdp-cd, the owner's go): the Linux client's FUSE mount, for `libfuse` above. `c057d48ab`: a failed mount was ignored, so the client offered the server's files and handed out paths to an empty mount point; now it logs a warning, offers no files and drops the paths, and files still go from the computer to the server. `6110b7dde`: the mount starts at the clipboard channel's first connect, not when the client starts, so `/version`, `/buildconfig` or `-clipboard` run no `fusermount3` and make no folder, and a reconnect keeps the one mount. Builds without FUSE (Windows, macOS, the web client, the hosts) do the same as before. freerdp-cd's tests: ctest 183/183; a reduced file copy suite in GNOME containers, 41/41 with FUSE and 40/41 without it (the one expected failure: no mount, no paste), on both commits; a real mount, the static SDL client and xfreerdp: 20 MB through the mount with the same sha256, the server killed and back, the same mount, a paste again, an exit with the mount live and nothing left behind; the same with the static SDL client as a normal user through the setuid `fusermount3`, 11/11.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261107.2`** (`d3fc398b6`, freerdp-34, picked by freerdp-cd, the owner's go): file copy through the clipboard on the shadow server and the web client, both ways. The web client also tells the page whether the server takes files. The kit's page does not use it yet: that is page `20261106.6` or the next free number, tested on this release's `web-*` client. Native Linux clients stay without FUSE, so they can send files but not paste a server's; the mount fixes wait for the static `libfuse` round. On a real GNOME session through sesman, files went both ways and arrived intact (freerdp-34's report, local build). freerdp-cd's dry run: clean picks, ctest 182/182 on the base, 183/183 with these and the FUSE fix, one new test; no end-to-end file copy test in ctest. The new web functions are `EMSCRIPTEN_KEEPALIVE`; this round's build is their first in the kit.

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261107.1`** (`df8cc012b`, freerdp-34, the owner's go): a pointer for every client on the Linux GNOME host. Mutter sends a pointer shape only when it changes, so a client that connected later had none until something changed it. The shape is now kept and sent to each new client, with an arrow until Mutter has sent one. Reading the real client's pointer through XFixes: the kit's binary before, the second and third clients got the plain X pointer; with the fix, every client got it in 4 runs (freerdp-34's report). The kit has no pointer check of its own yet.

## 2026-11-06

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.13`** (`9a22b9740`, freerdp-34, the owner's go): sound on the Linux host. The capture stream was connected inactive and activated with the first client; if the sink already played by then, its links stayed in `init` and the client got silence while everything looked alive. The stream is now made with the first client and destroyed with the last. On a real session, an app playing first: capture stuck in `init` with peak 0 before, `active` with peak about 1700 after; connecting first still works. Thincast not run. `test/linux-host/inside.sh` gains a check with a tone already playing when the first client connects; it has not been run against the old code.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.12`** (`d0353582c`, freerdp-34, the owner's go): a crash in the shadow server. After a dropped round a late barrier waiter set the done event for the next round, and `WaitForSubscribers` aborted; it hit a real session. The client leaving the barrier now tells the server only when no round is under way. In a harness on the real file, with the wait cut to 2 ms, the old code aborted 15 of 15 times and the fix ran clean 15 of 15. Not run on a real server. Also a pull request to FreeRDP.
- **`freerdp_web` `20261106.5`** (`a54e70f68`, freerdp-web-61, the owner's go): Info drops the page's own AV1 rows when the client has FreeRDP's counters, and reads "pictures: 1". Its `test-stats.mjs` takes `EXTRA`, so the kit no longer patches a copy.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.11`** (`9a098b024`, freerdp-34, the owner's go), two sesman changes in one round. **GNOME Software:** `.10` closed only the autostart, so this entry corrects its claim: GNOME's `gnome-session-services.target` also wants `gnome-software.service`, so it still started at login. The unit is now masked at runtime for those sessions, before gnome-session starts, so it does not open from the menu or show up in an Activities search; from a terminal it still runs and asks like any other program. freerdp-34's walk with the real program: without the fix 3 of 6 checks failed, with it 6 of 6 passed. `test/linux-host/inside.sh` gains a check with a stand-in unit (`LoadState` masked, no mark left); it tests the mask, not the real program. **Login unlock:** a login with the right password unlocks a locked session sesman started, which has no real screen; a GNOME on a real screen stays locked. freerdp-34's walk with GDM passed 13 of 13; the kit's test bed has no GDM, so this round does not exercise it. Neither is verified on a real host yet.
- **`freerdp_web` `20261106.4`** (`3cbc20d72`, freerdp-web-61, the owner's go), with `.3` inside it: Info shows FreeRDP's counters (decoder results, audio received, round trip and bandwidth, where a server measures them), and Get a client and Get a server are rebuilt: Get a server in tabs by system and distribution, the Linux host on the page for the first time, and AV2 in a Notes tab, with the wrong sentence about AV2 being off corrected. The session manager's section appears only when `install.json` has a `sesman` field; the kit does not write one yet. `test/wasm-session.sh` now runs the page's `test-stats.mjs` on Xorg, in AV1, since AV2 has no decoder counters.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.10`** (`47aab97a3`, freerdp-f7, the owner's go): GNOME Software stays out of the sessions the session manager starts. The polkit rule of `.9` was not enough: with the catalogue refresh allowed, GNOME Software went on to the firmware remotes, another administrator dialog, and tried to update the system's flatpaks. So sesman now writes a hidden autostart entry of that name under `/run/freerdp-sesman` and puts it first in `XDG_CONFIG_DIRS`, for those sessions only; other entries run as before and it still opens by hand. No system file any more: `freerdp-shadow-sesman.rules` leaves the package, the README's install step goes, and a host that ran it should delete `/etc/polkit-1/rules.d/49-freerdp-shadow-sesman.rules`. A running session keeps what it started with until it ends. Limit: this covers autostart only; the Activities search can still start GNOME Software by D-Bus. `test/linux-host/inside.sh` gains a check with stand-in entries: 39/39 with the fix, 38/39 without, failing only that check. Not yet verified on a real host.
- **`freerdp_web` `20261106.2`** (`0b8350a0a`, freerdp-web-61, the owner's go): the story of how we got here, in four languages, linked from the page.
- `.github/workflows/mac-host.yml` removed: it never ran, and `kit.yml`'s `mac-host` job does the same work.
- **`avm` `20261106.1`** (`5bebfad2e`, freerdp-34, the owner's go): the AV2 black sessions. At speed 8 and up the encoder's non-RD partition skipped the pseudo-coded marks for blocks outside the frame, so it read 0 where the decoder reads 2, accepted a block vector next to the right or bottom edge, and wrote a key frame the decoder rejects with "Invalid intrabc dv"; with key frames off the session stayed black. Encoder only: the Windows, Mac and Linux hosts and xrdp pick it up, clients need no change. freerdp-34's evidence: 328 runs on windows of 4 captured screens at 50 sizes, 117 rejected before, 0 after; live on the default page, 4 black of 10 connects before, 0 of 14 after, with AV2 confirmed on 3 of the 14. The same gap in `av2_rd_use_partition` is untouched and untested, and we don't use it at these speeds. Our tests counted frames, so they passed through this: `test/wasm-session.sh` and `test/windows-host.ps1` now also fail if the browser decoder rejects a frame (`Corrupt frame` in the page log). Gated by avm-release-kit 20261106.1.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.9`** (`faa46a3f5`, freerdp-f7, the owner's go): no administrator dialog a minute after a sesman login. A session sesman starts has no seat, so polkit takes it for a remote one, and GNOME Software's background catalogue refresh asked for an administrator's password and took the keyboard. The package now carries a polkit rule, `freerdp-shadow-sesman.rules`, which the session manager's opt-in install copies to `/etc/polkit-1/rules.d/` (polkit reads no rule under `/opt`). It allows only `org.freedesktop.Flatpak.appstream-update` and `org.freedesktop.packagekit.system-sources-refresh`, only for an active session in the group `freerdp-headless`; installing a package or changing a repository still asks. Tested by freerdp-f7 in a container with polkitd, 9/9: without the rule both refreshes ask, with it both pass, four other actions still ask, and so does a user outside the group. The kit's test bed has no polkitd, so its check shows only that the rule installs and names the unit's group. Not tested on a real host. The page in this release is `freerdp_web` `20261106.1`.
- **`freerdp_web` `20261106.1`** (tag abb4806 → `dedb46061`, freerdp-34, the owner's go): a login refused by a shadow server is a refused login: no retry, no Log popup, the password forgotten, and a message that says so. A Reconnecting bar shows while FreeRDP reconnects by itself. Clipboard text from the server gets LF outside Windows. Tested in a real browser against a headless GNOME through sesman: a wrong password made one connection, the right one worked after it, and network drops of 8 and 41 s recovered. Not tried: the page on Windows. A wrong password while a server start takes over 60 s gets one retry, by design.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.8`** (`cdd9b8b41`, freerdp-f7, the owner's go): a new client no longer gets a black picture from a blanked, locked GNOME. Since `20261106.6` a headless session has `gsd-power`, which blanks and locks after 5 minutes idle, and a reconnect then stayed black until the first key or mouse move. After the login the server moves the pointer to where it already is, which counts as activity; not for a client that may not interact. Tested by freerdp-f7 in a container with GDM 51.1 added: lock, wrong password, unlock, idle lock, new client, 12/12, and an A/B by the picture (mean brightness 0.00014 before, 0.205 after). The kit's test bed has no GDM, so GNOME builds no lock screen there: this round shows nothing else broke, not the fix itself. Not tested: a real seat, a physical host, a server started on a desktop that is already locked (no wake there).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.7`** (`70bbc2aba`, freerdp-f7, the owner's go): an update reaches a running session. Before, a new release took effect only after the user logged out. At each connection sesman now asks whether the program behind the socket is gone from disk and restarts it. The desktop stays; a client still on the old server is dropped and has to reconnect. It notices a `freerdp-shadow-cli` that was replaced by a new file, which the README's install does; the kit's host links everything statically, so no release changes libraries alone. `test/linux-host.sh`: a new file renamed over the running server gives the next connection a new server, in the same GNOME. On the static package GNOME 38/38, Xorg 9/9; on a package without this commit that check fails. Tested by freerdp-f7 in a container: update test 8/8, walk 11/11. Not tested on a real host.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.6`** (`6efab1b88`, freerdp-f7, the owner's go): a headless user gets a whole GNOME session. sesman starts `/usr/bin/gnome-session` where it exists, instead of `gnome-shell --headless`: settings daemons (keyboard layouts, shortcuts, power), autostart programs, logout from the desktop. A host with only the shell keeps the old path. sesman's start limit goes from 60 to 120 s, because a slow start dropped the client. The test bed gets `gnome-session`, so the round takes the new path, with a check that settings daemons run; on the static package GNOME 37/37, Xorg 9/9, 16 `gsd-*` running, and on a package without this commit that check finds 0 and fails. Tested by freerdp-f7 through sesman: walk 11/11, including logout and a GNOME crash. Not tested on a real host: the start time (78 to 99 s in a container, against about 2 s for the shell alone on a host), `gcr-ssh-agent`, and `gnome-keyring`, which is expected to stay locked as the session starts before any password is given.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.5`** (`23f200371`, freerdp-f7, the owner's go): a client that resizes its window while connected gets the desktop at that size, on the same connection (Display Control, a headless GNOME through sesman only). The newest connection decides the size, and only it can resize; this changes `20261106.3`, where two live connections kept the first one's size. So a closed laptop, or a reload racing its old socket, no longer leaves the other device at the wrong size. sesman sets keep-alive and the ack timeout on the client's TCP socket, as the shadow server behind it has only a unix socket. `test/linux-host.sh`: a window resize through sesman reaches the session, on the same connection, frames going on. On the static package GNOME 36/36, Xorg 9/9; on a package without these commits that check fails. Tested by freerdp-f7 through sesman: usability walk 7/7, live resize 22/22 with `/gfx`; by freerdp-34 in a browser with AV1, on the first two commits: grow, shrink, a burst of sizes, reload. Not tested: H.264, mstsc, a client refusing the channel, ASan, AV1 end to end on the last two commits. Keep-alive was seen as a timer on the socket, not ending a dead peer: a frozen process still acknowledges.
- **`demo.yml`'s `Tools` step no longer dies on a slow mirror**: what looked like a hang was Azure's Ubuntu mirror trickling at about 38 kB/s (`libavcodec60`, 5.8 MB in 155 s, round 42180721164). Bytes keep arriving, so `apt-get`'s network timeouts never fired, and `ffmpeg`'s packages outlast the step. Now `--no-install-recommends`, three minutes on Azure's mirror, then Ubuntu's own, and 15 minutes for the step. Each stage prints a time.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.4`** (`a9c541692`, freerdp-18 and freerdp-f7, the owner's go): runtime statistics in FreeRDP's libraries, so every client reads them the same way (discussion #14051; part 1 is #14058, the rest local). Graphics: bytes and frames per codec. Decoders: each decoder keeps its last result, one callback passes it on. Network, from `freerdp_get_stats` and autodetect. Audio, at channel level in rdpsnd. One reader in `freerdp-client`, and a thin WebAssembly export: `Module._freerdp_web_stats_count()`, `Module._freerdp_web_stats_value(i)`, `freerdp_web_stats_name` through `ccall`. The page does not use them yet. Find a statistic by its name, never by its index: indices differ between versions. The shape is not agreed upstream and may change or be rejected. AV2 has its codec counters but no decoder rows. Tested by freerdp-18 and freerdp-f7 on FreeRDP's own builds: unit tests with mutations, full ctest per configuration, no measurable cost in five timing modes on the final commits; the WebAssembly client links on the final stack and the export returned planted values under node. Not tested: any browser or live session, so no real value has passed through the export; WebCodecs and hardware decoders; Windows, macOS and Android at run time. `h264_videotoolbox.c`'s new lines get their first compile in this round. Limits: hardware yes means on a device now; no picture depends on the backend; a corrupt frame that decodes counts as a picture; key frames are IDR only; decode time includes colour conversion; video and rdpecam channels and non-gdi renderers report nothing; network packet counters are slow path only; audin is not counted, underruns and device latency are unknown, and the audio counters rely on disconnect closing the channels.
- **A hung `Tools` step fails in 10 minutes** (`.github/workflows/demo.yml`): it hung for 42 minutes in round 42046690181 and 39 in 42154543542, against about 25 s normally.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.3`** (`2911e694a`, freerdp-f7, the owner's go): a headless GNOME started through sesman takes the size of its first client. The size goes to the virtual monitor before activation; a reconnect at a new size gets that size, a second client beside the first leaves it, and sizes are rounded down to even, between 320x200 and 8192x8192 (1001x701 becomes 1000x700). Headless sessions only. Tested by freerdp-f7 on its build through sesman, 9/9 on 3 runs, and with freerdp-34's clipboard and sound test 15/15 in 3 fresh sessions; on the kit's static package locally GNOME 35/35, Xorg 9/9. Not covered: a resize while connected (no Display Control, so changing the window later does nothing), real desktop sessions, mstsc, ASan.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.2`** (`65c6db4af`, freerdp-f7, the owner's go): a wrong password now ends the connection. The shadow server closed the connection without a word, so a client with auto-reconnect took it for a network failure and tried the same password again, for as long as it was left. `397d0e323` sends the disconnect sequence first. FreeRDP clients show a generic disconnect reason, not a password error: they do not announce `RNS_UD_CS_SUPPORT_ERRINFO_PDU`, so they see the ultimatum and read it as `ERRINFO_RPC_INITIATED_DISCONNECT`. `test/linux-host.sh` covers it through sesman with `/auto-reconnect` (the kit's client has it off by default, and then ends either way). On the static package through sesman: without the fix 15 tries, 14 failures at the server and the client still running at 40 s; with it 1 try and the client ends. mstsc untested.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261106.1`** (`514d05c56`, freerdp-34, the owner's go): the Linux host shares the session's clipboard and takes a client's microphone. A clipboard core for all subsystems (`server/shadow/shadow_cliprdr.c`) with its Mutter hooks: text, HTML and images both ways. A new PipeWire unit (`server/shadow/PipeWire`) moves the Mutter sound code out and serves both subsystems: what the default sink plays goes to the client, a client's microphone appears as a source of the session, no sound card needed. FreeRDP's sound log tag moved from `shadow.mutter` to `shadow.pipewire`; the kit's check reads the text. Tested by freerdp-34 on its shared Debug build: clipboard 23/23 under ASan, sound and microphone 9/9 on Mutter and X11; through sesman on a headless GNOME 15/15 in 3 fresh sessions, the first copy included, once the test's window had the focus (Mutter ignores a selection set without focus; the first copy failed 4 of 6 before the test waited for it). `d37678502` installs the new unit with the static subsystems: the kit's host, fully static, did not generate without it. Limits: no file copy; mstsc untested; a selection made before the server starts shows up with the next copy; clipboard on Mutter only, other subsystems need their hooks; the X11 client fails at 1 MiB client to server (about 800 KB works) and shows a clipboard held before it connected only with the next copy; the clipboard's data through sesman was tested on the shared build, not on this static package.
- **Linux host: PNG in the clipboard** (`build/build-sdl3-client.sh`, `sources.lock`, `libpng` `1.6.59`, new): `-DWINPR_UTILS_IMAGE_PNG=ON` with libpng built static, as `build/check-portable.sh` allows no libpng from the system, and the build stops if FreeRDP finds another. `-DWITH_SHADOW_PIPEWIRE=ON` gives X11 desktops sound and a microphone. `test/linux-host.sh`: the clipboard channel opens, directly and through sesman (Monitor Ready reaches the client). That proves the channel, not the data. Local run of the static package before the pick: GNOME 34/34, Xorg 9/9.

## 2026-11-05

- **`freerdp_web` `20261105.3`** (tag 45abedc → `2336c552b`, freerdp-web-bb): the release notes page catches up with the nine versions it was missing (20261103.1 to 20261105.2), and a new unit test compares the manifest, CHANGELOG and notes. Notes and a test only, no other page code, no client change. A page-only pin: no Latest of its own.
- **One go for the site, at tag level, and a rollback** (`.github/workflows/kit.yml`, `.github/workflows/site.yml`, `build/site-go.sh`, `build/site-rollback.sh`, `test/site-go.sh`, the owner's decision): `gh workflow run kit.yml --ref main -f publish_page=<page tag>` runs the whole round and hands its release to `site.yml` with no second go. It is the owner's command; nothing else publishes, not a tag, a pin or a push. The go must name the pinned page, or the run stops at once. If the login from the published site fails, the site that was live goes back up as a new `gh-pages` commit and the run stays failed; until now a failed check left the site as it was.
- **`freerdp_web` `20261105.2`** (tag f410697 → `5f4f78d52`, freerdp-web-bb), in place of `20261105.1`, which passed the login test (round 42016319964) but goes no further: the Log's Pause and Resume become an Auto-scroll check box, a retry leaves someone reading the Log alone, and the last session's log gets its own tab, so `#log` holds only this page's lines. Page code only, no client change. The kit's tests click `#go` and read `#log`, neither of which changed. A page-only pin: no Latest of its own.
- **A page-only round finds the older pre-releases again** (`.github/workflows/kit.yml`, rdp-release-kit): round 42016319964 failed in all four `screens` jobs at "The xrdp packages". `gh release list -L 100` no longer reached `pipewire-module-xrdp-20261031.1`, number 114 of 213 releases, since that kind is published only when its inputs change. The empty tag then made `gh release download` take the Latest release instead of failing. Both lookups now list up to 1000, and an empty tag stops the step with a message.
- **`freerdp_web` `20261105.1`** (tag 7aae651 → `2fa4eec3d`, freerdp-web-bb): the page's Log can be read while it runs. Pause and Resume; scrolling up or selecting text stops it following, and a line count shows what arrived since; Copy all; Ctrl + A selects the log alone; a saved crash log opens at its start. Page code only, no client change. Lines are now appended as text nodes, so a selection survives; `textContent`, which the kit's tests read, is unchanged, and nothing trims the log. A page-only pin: the web client is built and tested again, no Latest of its own.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261105.1`** (`ccd119bec`, freerdp-18, the owner's go): a session could drop while the client sends input. Upstream's `cfb77bd0a` (in `20261104.6` to `.8`, so in kit `20261105.2`) cleared the TLS BIO's retry flag on the way into every read and write, outside the lock; the reader and the writer share that flag, so a writer could wipe the reader's "try again" and an empty socket read as a broken connection ("BIO_read returned a system error 11", the peer "BIO_read retries exceeded"). The Windows host test lost its native session that way in round 41963557961, twice. FreeRDP#14050 (`c7b7f1718`) keeps that commit's aim, no stale flag after a failure, by clearing the flag only for a failure that cannot be retried, with every change of the flags under `tls->lock`. freerdp-18's A/B on Linux (OpenSSL, 10 rounds with a second thread sending keys): master dropped 10 of 10, master without `cfb77bd0a` 0 of 9, with the fix 0 of 10. This round is its first test on Windows and LibreSSL. With it, two log-text commits that waited for a pick: `000c53aa1` (#14041, 0x80070005 named as `E_ACCESSDENIED`), `875cf922b` (NSC's missing NEON code logged at verbose level). ctest 180/180.
- **`freerdp_web` `20261104.3`** (tag 552dad8 → `5a2bea15f`, with `20261104.2`, freerdp-web-bb, the owner's go): the page no longer shows the user's name. The safety notice's ssh line is a fixed `user@server` (it copied the User field, so a saved host's name showed on screen and in any screen share; the published site never held it), the hint says to replace it, in all four languages; the host bar shows the gateway alone; the page log masks the user as `/u:***`, as it does `/p:***` (a log is what people paste into a bug report). The client still gets the real user. `test/wasm-session.sh` and `test/windows-host.ps1` accept both forms in "the page started the client with a user", so they also run against an older page (the first round, 41958432727, failed on the second copy, which the pin had missed); the login checks after it prove the user. Its tests: unit 88/88, test-page 48/48, test-i18n 64/64, the page's CI. Also here, a test only: `test/lock-resume.ps1` starts unlocked (the main Windows test leaves the screen locked, so its run started paused), unlocks with `tsdiscon` + `tscon` (freerdp-54: `tscon` alone did nothing on a VM's console session) and parses times on Windows PowerShell 5.1. On the runner it now records 129 frames before the lock, 1 while locked and 222 after, "capture resumed": CI's first real pause and resume.

## 2026-11-04

- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261104.8`** (`f09c851a3`, rdp-release-kit, with freerdp-54's and freerdp-18's fixes): integration-all rebuilt on FreeRDP master `a5d85a31f` (2026-11-04), 130 commits newer than `9f9d97e81`. Master has merged 7 of our pull requests, so their 15 picks drop out: the Windows host's sound (#13954, 4 commits), AVC420 for 10.x capability sets (#13978, 2), the I444 fast path with AVX2 (#13982, 3), the `/monitors` errno fix (#14005), the 8 MiB default thread stack (#14004, 3), the input that races a reactivation (#14020, upstream's `903e1b145` instead of our pick) and the journald define (#14029). The other 42 commits are unchanged (`git range-diff`); one, the DXGI capture pause on a desktop the process may not see, is re-fitted into upstream's new display-mode check (`win_shadow_check_resize`, ab5acfafd) in the capture loop. Master also brings the shadow server's frame pipeline kept alive with unresponsive clients (#13928), notifications registered after the peer's authentication, the SDL3 client's lock fixes and rdpsnd's reset under the play lock. Master `a5d85a31f` itself breaks RemoteFX and Progressive decoding: today's range-check commits (fea1c1e9d, 22abd3935) kept the asserts' conditions, so every in-range tile was rejected (ctest `TestFreeRDPCodecProgressive` and `TestFreeRDPCodecRemoteFX` returned -1; GFX Progressive is what Windows servers send). freerdp-54's `1aa9f8570` rejects only tiles past `UINT16_MAX - 64` (the update rectangle is the tile's 64 pixels in a UINT16); our `release-20261104.6` (`853d3d7d2`, the rebuild without it) is never pinned. A local build (gcc, Ninja, Debug, the shadow server with Mutter and the session manager, SDL3) passes ctest 180/180. And freerdp-18's `97f4d1390` (FreeRDP#14041, found by freerdp-54's review of the re-fit): upstream's resize check returns 1 on a display change, and with no duplication (capture paused on the lock screen, or a failed restart) that 1 reached `win_shadow_dxgi_get_invalid_region()` with a NULL duplication, so a resolution change on the lock screen would crash the capture thread; now there is no frame to read without a duplication. `.5` had no resize check, so this was new in `.6`/`.7`; `release-20261104.7` (`f452085f5`) is never pinned. Built with llvm-mingw by freerdp-18; this round's Windows host test runs it. This round's check for it: every test, since every product builds it.
- **The Linux host for ARM64** (`.github/workflows/kit.yml`, freerdp-ce, b89075b; same sources and pins, a new architecture): `linux-host` now builds on `ubuntu-24.04-arm` beside `ubuntu-24.04`, from the same AlmaLinux 9 image (nothing in the build is tied to x86_64: names take `uname -m`, `check-portable` accepts any `ld-linux`, aom needs no assembler on ARM). `linux-host-test` runs gnome and xorg natively on both runners, each with its own architecture's client (`sdl3-freerdp-<runner>`). The release carries `freerdp-host-<version>-linux-aarch64.tar.xz` beside the x86_64 one (each checked against its `.sha256`), a "Linux host ARM64" row in the download table and an ARM64 entry in `install.json`'s `linux` list; the x86_64 row loses "sound not tested yet", as the GNOME test checks the sound now. The READMEs install with `freerdp-host-*-linux-$(uname -m)`. Not run on ARM before: this round is the first ARM build and test.
- **The Linux host's sound is tested** (`test/linux-host/inside.sh`, freerdp-ce, a49d988; a test only, nothing built changes): the Mutter backend sends what the session plays (FreeRDP `5221ef1a8`, in `20261104.5`), and nothing checked it. Now a 1 kHz tone (-12 dBFS, 4 s) is played with `pw-cat` into the session's sink while a client with `/sound:sys:fake` is connected. The test bed has no sound card, so the sink is WirePlumber's Dummy Output, whose monitor the server records as it would a sound card's. The client must open `WAVE_FORMAT_OPUS` and get at least 60 waves that carry sound: 80 for 4 s at one every 50 ms, a wave of the tone being a few hundred bytes where one of silence is a few. The same runs in the headless GNOME the session manager starts. 3 more checks: GNOME 32, Xorg 9. freerdp-ce's local runs: GNOME 32 passed (82 and 81 waves with sound), Xorg 9.
- **`avm` `20261104.2`** (`e29696055`, avm-release-kit-ea, the owner's go), the decoder speed-ups group on top of `20261104.1`, five bit-exact commits: the motion field's first entry copied when a block's entries are all equal (eb480e0e5), `span_submv()` reading its value once and spanning both references in one pass (6c5fd113f), motion field projection skipping a side whose stored references cannot project (9d0519fc4; nothing is skipped with traj on) and reading the frame geometry once per call (e6ec29073), and `avm_calloc()` taking zeroed memory from `calloc()` (e29696055). Its release kit: round 41842876365, 16/16 (avm kit 20261104.8); ARM instruction counts against `20261104.1`: decoder −9.3 % (1440p desktop), −7.8 % (1440p text), −7.9 % (720p desktop), −5.3 % (720p text), −3 to −4 % (motion), encoder −0.05 to −0.4 %; its SIMD gate (EPYC 7763 under Intel SDE) has every path's encodes and decodes equal to pure C, and the AVX-512 kernels still ran (encoder 2675646444 instructions allowed against 2681001010 masked; decoder 277516562 against 278088236). Pictures are unchanged, so this round's check for it is the AV2 sessions as before (the Windows, Mac and Linux host tests, the xrdp-gnome demo's encode and the web client's decode).
- **The headless session manager check sees a changing screen** (`test/linux-host/inside.sh`, freerdp-ce): in kit 20261104.12 the headless GNOME's client got 2 AV1 frames, since its desktop was idle (a virtual monitor sends its first picture and then only what changes). The check now opens the same clock window in that GNOME as the regular session manager check and needs at least 20 AV1 frames with the screen changing (freerdp-ce's run: 468). Still 29 GNOME checks; the test only, nothing built changes.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261104.5`** (`a0289ef75`, freerdp-ce's two Mutter host commits, the owner's go), for the session manager above: the Mutter backend makes a virtual monitor of its own when asked (763052462, from 892a2af67), and `freerdp-shadow-sesman` routes an RDP connection to the GNOME session of the user it names (a0289ef75, from d28ea2b0e). Both are inert by default: the shadow server without the new option behaves as in `.4`, and the session manager runs only when its unit is installed. Only the Linux host builds them; the clients, the web client and the other hosts are unchanged. freerdp-ce's tests: GNOME 29/29 (the session manager on 127.0.0.1:3391, a headless GNOME for the group, frames, the session kept after the client leaves) and Xorg 9/9 with integration-all 600c1b09a (same patches). This round's check for them: the Linux host tests (gnome 29, xorg 9) and every other test as before.
- **The Linux host carries the session manager, optional and off unless installed** (`build/build-sdl3-client.sh`, `build/linux/freerdp-shadow-sesman.service`, `build/linux/host-README.txt`, `test/linux-host/inside.sh`; needs `freerdp_linux_host` with freerdp-ce's `server/shadow/sesman`, release-20261104.5 or newer; a root service, shipped with the owner's go): `HOST=1` configures FreeRDP with `WITH_SHADOW_SESMAN=ON` and puts `bin/freerdp-shadow-sesman` (checked by `build/check-portable.sh` like the server) and a system unit `freerdp-shadow-sesman.service` in the archive. The unit **runs as root**, on 127.0.0.1:3391, a port of its own (the user unit keeps 3389), and starts nothing until someone connects: it reads the first packet (the user in `Cookie: mstshash=`), finds that user's GNOME Shell, starts the shadow server in the user's own systemd manager (`freerdp-sesman-shadow`, `/ipc-socket` in `/run/user/<uid>`, `/sec:tls`, `/gfx-av1 /gfx-av2`), drops to the user and relays; TLS and the PAM login stay in the shadow server. A user with no GNOME session gets a headless GNOME Shell if they are in the group `freerdp-headless` (the unit's `--headless-group`, the owner: the session manager should start the session; nothing until the admin makes the group, since it starts before the login: on 127.0.0.1 only someone with an account here reaches it), with the shadow server's own virtual monitor (1920x1080), kept after the client leaves; anyone else with no session is refused. It is installed as root in `/opt/freerdp-host`, never from `~/.local` (a root service must not run files a user can change). The archive's README and this README say so, how to install, reach (SSH, port 3391), read the logs and remove it, and, for desktops whose journal is in memory only, that `journalctl --user` may show nothing (read it as root, or `Storage=persistent`). The GNOME test installs it as root as the README says and checks 9 more things: the unit active on 127.0.0.1:3391 only, tester handed to the shadow server of tester's GNOME, logged in (PAM), at least 20 AV1 frames, a user with no GNOME session refused with no frame, then, once in `freerdp-headless`, a headless GNOME started for them (logged in, on the virtual monitor, frames, still running after the client leaves).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261104.4`** (`1f0f0a87d`, freerdp-d2's b8f6718ae, the owner's go): the web client publishes the audio format the server sends, for Info's "Audio codec" row (page `20261104.1`, pinned in the round before, reads it): `_freerdp_web_audio_format`, three numbers, the wire format tag (0 before any sound), the rate and the channels. The web sound device (`channels/rdpsnd/client/emscripten`) is opened with a PCM copy of the wire format when rdpsnd decodes (Opus, AAC, ADPCM through freerdp_dsp), so it keeps the format rdpsnd asked `FormatSupported()` about right before `Open()` and publishes that one when its rate and channels match the opened one, else the opened format. Only the web client builds this device; the native clients and the hosts are unchanged. Tested before: both wasm builds export it; freerdp-web-f8's page check (no audio yet, stand-in formats, test-page.mjs). This round's check for it: every demo's "info at the end" has an "Audio codec" line again, now with the format, e.g. "Opus, 48 kHz, stereo" on xrdp; a PCM line where Opus is expected would mean the FormatSupported-then-Open order did not hold.
- **`avm` `20261104.1`** (`9798cd4d8`, avm-release-kit-ea, the owner's go), the AVX-512 group on top of `20261103.3`: CPU detection and AVX-512 SAD, the 64-point forward transform and a fix for its stack frame, the high bit depth convolutions (2-D, x, y); all bit-exact. Its release kit: round 41797312153, 16/16 (avm kit 20261104.7); its simd job, on an EPYC 9V45 with AVX-512, has every path's encodes and decodes equal to pure C natively and under Intel SDE (`-spr`), and the AVX-512 kernels ran (encoder 2775735778 instructions with AVX-512 allowed against 2781090150 masked; decoder 343456961 against 344028659). This round's check for it: the AV2 sessions as before (the Windows, Mac and Linux host tests, the xrdp-gnome demo's encode and the web client's decode).
- **Each AV2 test names its CPU** (`build/cpu-line.sh`, `test/linux-host.sh`, `test/mac-host.sh`, `test/record-demos.sh`, `test/windows-host.ps1`): one line with the CPU model and whether libavm's AVX-512 kernels can run there (all five of F, DQ, CD, BW and VL with the OS's zmm state; `/proc/cpuinfo` on Linux, `hw.optional.avx512*` on macOS, n/a on arm64). Windows has a flag for F only (`IsProcessorFeaturePresent(41)`), so its line says F and that the rest are not checked. GitHub hands out different CPUs, so the line says which kernels a round's AV2 sessions ran; that the kernels are right is the AVM release kit's proof.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261104.3`** (`c021eee73`, the crash fix alone, freerdp-d2's 94d8a0540, the owner's go) **with `freerdp_web` `20261104.1`** (tag 92bbcc2 → `7958df57d`, freerdp-web-f8, the owner's go). The web client's codec counters (`20261104.2`) crashed its worker with "Maximum call stack size exceeded" on Debian's xrdp 0.10.1 right after the page asked for two monitors, so the second window stayed blank. screens (xrdp-original-xorg) failed 4 of 18 on both rungs in kit 20261104.7 and .8, green in the 7 rounds before. That xrdp reactivates the session on a monitor layout change, which connects the GFX channel again on the same `RdpgfxClientContext`. gdi then sets its four draw callbacks again but never `CapsConfirm` (`libfreerdp/gdi/gfx.c`), and `web_stats_wrap()` guarded on `SurfaceCommand` only, so the second wrap saved `web_CapsConfirm` as the next `CapsConfirm` and the next Caps Confirm PDU called itself until the stack ran out. Now each callback is hooked on its own and only when it doesn't hold ours yet. freerdp-d2's test: a native A/B of the block (3 connects, each a gdi re-init and a CapsConfirm): the old code overflows the stack 2/2, the fix passes 2/2 with the counts and caps version kept; both wasm builds build and export it. The native clients and the hosts are unchanged (the code is under `__EMSCRIPTEN__`). The page `20261104.1` reads the coming audio format export (`_freerdp_web_audio_format`) for Info's "Audio codec" row and hides the row while the client has none, as with this FreeRDP. This round's checks: screens (xrdp-original-xorg) green again; the demos' "info at the end" keeps its Video codecs rows and has no "Audio codec" line; the rest as before. Latest 20261104.7 and .8 carry the crash: publish the site from this round's Latest or from 20261104.6 (FreeRDP .1, no counters).
- **`avm` `20261103.3`** (`5b965cfa4`, avm-release-kit-ea), the grouped release the owner asked for: `20261103.2` plus seven bit-exact C speed-ups; four of them touch the decoder too (mode-info offsets, motion-field projection, the x86 loop-filter decision, deblocking prefetch). Streams and decoded pictures are unchanged. Its release kit: round 41771647948, 16/16 (every target decodes every vector to the same MD5; its SIMD gate gave AVX2 = SSE2 = C), avm kit 20261104.3. This round's check for it: the AV2 sessions, encoder and decoder both (the Windows, Mac and Linux host tests), and the web client's AV2 decode (the xrdp-gnome demo's Video codecs row shows AV2).
- **The Linux host logs straight to the journal** (`build/build-sdl3-client.sh`, `build/linux/freerdp-shadow.service`, `test/linux-host/inside.sh`): with `freerdp_linux_host` `20261104.1` WinPR's journald appender builds (FreeRDP#14029), so `HOST=1` now configures FreeRDP with `WITH_SYSTEMD=ON` (libsystemd was already one of the host libraries `build/check-portable.sh` allows, for sd-bus; the clients and the other hosts keep it off) and the unit logs with `WLOG_APPENDER=journald WLOG_JOURNALD_ID=freerdp-shadow-cli WLOG_LEVEL=INFO` instead of syslog: each line reaches the journal at once with its level (INFO = priority 6) and the identifier syslog gave it, and `journalctl --user -u freerdp-shadow` shows it. `HOST=1` fails when the binary does not import `sd_journal_stream_fd` (the appender left out, as before #14029; the `20261103.2` binary fails that check). The GNOME test reads the server's lines as the user would, `journalctl --user -u freerdp-shadow` as the session's owner (it read them as root by identifier), and checks that they come from the journald appender: its stream (`_TRANSPORT=stdout`, where syslog's lines say `syslog`), the identifier `freerdp-shadow-cli`, and each line's own level (an INFO line at priority 6, GNOME's stop at WARN, 4; the console appender would give 6 to all). The README and the archive's README say what the log shows.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261104.2`** (`ecd4af2ba`) **with `freerdp_web` `20261103.4`** (tag cdf2f42 → `2688275c2`), one round as their order needs (the page first or together): the web client counts the GFX commands per codec (freerdp-d2's 736f42cab, the owner's go: 105 lines in `client/SDL/SDL3/sdl_channels.cpp`, all under `__EMSCRIPTEN__`, so the native clients and the hosts are unchanged) and exports them as `_freerdp_web_codec_stats` (layout 2: the confirmed caps version, so AV1 and AV2 are told apart, then a count and bytes per codec id, plus SolidFill, SurfaceToSurface and CacheToSurface); the page (freerdp-web-f8, the owner's go) shows them in Info's "Video codecs" as a rate and kbit/s per codec, and hides the row with no export or another layout. Tested before: both wasm builds export it, layout 2 at run time, test-page.mjs passes (JSPI); unit 88. This round is the live check: the demos' "info at the end" prints the row per session, AV2 on xrdp-gnome, AV1 4:4:4 on the Mac and Windows hosts, and what Windows' own Remote Desktop really sends.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host`, `freerdp_linux_host` `20261104.1`** (`a320ee5bc`, picked from integration-all): `20261103.2` plus freerdp-ce's three Mutter backend fixes and freerdp-d2's journald fix (the owner's go for each). The Mutter backend draws the cursor into the picture for now (4a584d783): in Mutter's metadata cursor mode Mutter 50 skipped a fresh stream's full frames as "too early", so the first picture was black in 8 of 15 runs and no later change reached the client in 12 of 12 (GNOME/mutter#5179); embedded, 3 of 3 with nothing skipped, and the clients get a transparent pointer so there is one cursor. It records the monitor again when its layout changes, and keeps the lock keys a Synchronize sets. WinPR's journald appender was never built (`WINPR_HAVE_JOURNALD_H` set in one directory's scope only, since 25f3633dc): a private definition now (FreeRDP#14029). freerdp-ce's tests: e2e 37/37; freerdp-d2's: the A/B into the journal. Only the Linux host builds the Mutter code; the clients and the other hosts get the journald fix, which needs `WITH_SYSTEMD` (off in the kit's builds), so for them nothing changes. This round's check for it: the Linux host tests (gnome, xorg) and every client and host test as before.
- **The freerdp-tk Windows video again: no "pin Firefox to your taskbar" prompt** (`test/demo/user.js`, `test/windows-host.ps1`): the "New notification" that kept PowerShell from the front, and skipped the freerdp-tk Windows video in most rounds since kit 20261103.10, is Firefox's own first-run prompt, "Would you like to pin Firefox to your taskbar? This request is coming from Firefox", over the console's Firefox (seen in 20261104.4's windows-host.mp4). It came with StorSvc stopped too, so that was a separate thing. The demo profile turns off Firefox's onboarding, upgrade and recommendation messages, and on a CI runner the test adds the same as enterprise policy (`distribution\policies.json`, `UserMessaging`); on another machine it leaves Firefox's install alone.
- **The Linux host joins the release (step 2)**: `linux-host` and `linux-host-test` (gnome, xorg) no longer run with `continue-on-error` (green in four rounds) and are in the release job's `needs`, so a round publishes only with the Linux host built and tested on both desktops. The release takes the artifact `freerdp-host-linux-x86_64` from its job's newest attempt (`build/newest-artifact.sh`, as the demo videos), checks the tarball against its `.sha256`, and publishes `freerdp-host-<version>-linux-x86_64.tar.xz` with the other assets (its checksum in `SHA256SUMS`, attested like them), a row in the release notes' download table and the `linux_host` pins table. `install.json` gets a `"linux"` section in the macOS host's shape, one entry per architecture (x86_64 for now): the file and its link, the unit (`freerdp-shadow.service`), the install command from the archive's README, what follows (127.0.0.1 only, reached over SSH; the autostart line for desktops without `graphical-session.target`), `kickstart` (`systemctl --user restart freerdp-shadow`), the log and how to remove it. The site's Get a server doesn't show it yet (a page change in freerdp-web); no demo video yet (step 3), so `build/site-anchors.json` gets no key yet: its keys name demo video files, and `build/site.sh` fails only on a video without one. README: "Installing the Linux host", keep it on 127.0.0.1 and reach it over SSH.
- **`avm` `20261103.2`** (`76a2133c2`, avm-release-kit-ea): `20261103.1` plus 6925ebb78, the nonzero count kept in the cost loop; encoder only, bit-exact. Its release kit: round 41757839809, 15/15 (avm kit release 20261104.1). This round's check for it: the AV2 sessions (the Windows and Mac host tests, the xrdp-gnome demo).
- **`freerdp_web` `20261103.3`** (tag 2bca7ff → `86d70fedd`, freerdp-web-f8, the owner's go): Info hides "Video codecs" while the client has no `_freerdp_web_codec_stats` (no current client has), and shows it again with one that has; it said "–" in every run. On top of .2, nothing else. freerdp-web's tests: unit 82, test-page all PASS, a real-client check (the row gone, the others unchanged, no page errors). This round's check for it: the demos' "info at the end" has no "Video codecs" line, the rest as before.
- **The Windows web demos are fast again: StorSvc is off during the Windows host test** (`test/windows-host.ps1`): from kit 20261103.10 to 20261104.2 the host demo took 479 to 922 s in most rounds against ~175 s. It was not the page: freerdp-web-f8's A/B without its frame counter was slow too (922 s), and Defender's real-time protection is off on the runner. In every slow run StorSvc, the Storage Service, burned 81 to 147 s of CPU, and the shadow server, dwm and the browser slowed with it; free disk was ample (27 GB on C:). With StorSvc stopped and disabled before the demos the same test took 182.5 s and 185.7 s (run 41751477744). The "New notification" that kept PowerShell from the front, and skipped the freerdp-tk Windows video in three rounds, came in the slow runs only. A CI runner has no use for the service; the test stops it there only (`GITHUB_ACTIONS`), never on another machine.
- **The Windows host test names the busy svchost** (`test/windows-host.ps1`, `Defender`): the CPU lines give each process's id, and for a `svchost` the services it hosts. The Windows web demos are slow in some rounds only (840 and 922 s against ~170 s), with or without the page's frame counter (freerdp-web-f8's A/B, run 41740460540, without `decode-stats.js`: 922 s), and in every slow run one svchost used ~140 s of CPU while none did in the fast one (41740673857); this says which service: StorSvc, the Storage Service, in run 41746509344 (595 s, 81 s of its CPU), so the lines give each drive's free space too. Defender is not it: its real-time protection is off on the runner. Diagnostics only.
- **The Mac web demo's screen is 16:9**: `test/mac/display-mode.swift` now prefers the largest 16:9 mode up to 1600 wide (1600 x 900 on the runner, as the Windows test's screen), since 1600 x 1200 (kit run 41644958011) is taller than the page's canvas and lost its bottom, the Dock with it.
- **`avm` `20261103.1`** (`55df12d6d`, avm-release-kit-ea): `20261031.2` plus one plain-C change, `av2_avg_cdf_symbols` in one vectorized pass, bit-exact; the encoder spends 1.8 to 4.1 % fewer cycles on inter frames, and the decoder calls it once per frame. Its release kit: round 41739896575, 15/15, every target bit-exact, tsan clean (avm kit release 20261103.2). This round's check for it: the AV2 sessions (the Windows host and the Mac host tests, the xrdp-gnome demo) and the web client's AV2 decoding.

## 2026-11-03

- **`freerdp_web` `20261103.2`** (tag c8015f5 → `ec91cd8b9`, freerdp-web-f8, the owner's go): the page shows the demo videos' titles and captions from `demo.json`'s `i18n.<lang>`, field by field with English as the fallback, in the intro, Get a server and Get a client, and follows a language change on the open page. On top of .1, no decode or Info code changed. freerdp-web's tests: unit 82, test-page all PASS, a Chrome check against 20261103.9's demo.json 26/26 in en/zh/ja/fr. This round's check for it: the web login test and the demos with this page.
- **A new product, the Linux host (step 1: build and test; not in the release yet)**: `HOST=1 ./build.sh` builds FreeRDP's shadow server for Linux desktops, `freerdp-host-<version>-linux-x86_64.tar.xz`, from a pin of its own, `freerdp_linux_host` (`20261103.2`, the same commit as the other FreeRDP pins: freerdp-ce's Mutter backend and c6d03209e's subsystems chosen at start). One binary, two subsystems, the first that finds a monitor wins: Mutter (GNOME on Wayland or X11; PipeWire, libei input) and X11. Built in the Linux client's AlmaLinux 9 image plus the host's headers (`build/linux/host.Dockerfile`: PAM, Xdamage, Xinerama, jinja2), with libaom (AV1), libavm (AV2), Opus and libei (new pin `libei` `1.6.0`, its client library, static: AlmaLinux 9 has none) linked in; `build/check-portable.sh` takes a third argument, the host libraries a product may need (here PAM, libsystemd, PipeWire, X11 and five of its extensions). The archive holds a systemd user unit (`build/linux/freerdp-shadow.service`: 127.0.0.1:3389, TLS security with PAM logins, AV1 and AV2, `Restart=on-failure`; its log through syslog, since WinPR's journald appender is never compiled, `WINPR_HAVE_JOURNALD_H` being set after `config.h`) and a README in the other hosts' style. `test/linux-host.sh gnome|xorg` and two non-blocking CI jobs, `linux-host` and `linux-host-test`: GNOME Shell 50 headless under systemd in a podman container (Mutter by default, `/subsystem` lists it first, AV1 and AV2 frames, idle CPU with one client, keys through libei, another account refused, GNOME's Stop ends the unit with 0 and no restart) and Xfce on Xvfb with `/subsystem:x11`.
- **The Windows host test logs Defender and the CPU** (`test/windows-host.ps1`, `Defender`): around each demo it writes Defender's detections and threats and the six processes with the most CPU time to `memory.txt` and the log (`DEFENDER …`). Since `freerdp_web` `20261103.1` (kit 20261103.10 and .11), both web demos on the Windows runner took about 3 times as long (489 s against 159 s; 274 s against 155 s), the Remote Desktop demo's last 30 s had no sound, MsMpEng held 610 MB against 160 MB, and a "New notification" kept the front, so the freerdp-tk Windows demo was skipped twice. The Mac (136 s) and Linux demos kept their times. Diagnostics only.
- **The web demos print what was decoded** (`test/wasm-demo.mjs`, freerdp-web-f8's ask): the "info at the end" keeps the H.264 rows, and a new "decode stats:" line gives the page's `freerdpDecodeStats` and each FreeRDP H.264 decoder's state ("none" = opened, but no H.264 key frame came). The Windows-RDP demo's Info said "H.264 decoder WebCodecs" with no "H.264 frames" row in kit 20261103.10, so whether Windows sent H.264 at all is still open; this answers it. Test output only, no product change.
- **A rerun's videos reach the release** (`build/newest-artifact.sh`, the release job): after `gh run rerun --failed` a run holds one artifact per attempt under the same name, and `actions/download-artifact` by name took the first attempt's. In kit run 41714694578 the xrdp-kde demo failed on a full runner disk, passed on the rerun, and 20261103.11 still shipped the first `demo-release` (21:09, no KDE video) instead of the rerun's (21:39). The release job now takes `windows-host-demo`, `demo-release` and `mac-host-test` from their newest artifacts (it gets `actions: read` for that). Checked against that run: the newest of 2, with `xrdp-kde`.
- **Emscripten 6.0.13** for the web client (`build-wasm.sh`, image pinned by its multi-arch digest), in step with avm-release-kit (the owner's ask; its round 41655702766 built libavm with it and decoded every AV2 vector bit-exact). 6.0.13 drops FS.filesystems and the .bat/.ps1 launchers, deprecates MEMORY64=2, and wasmExports no longer holds copies of unwrapped exports; avm-release-kit-ea found none of these used in freerdp-web, the FreeRDP client or the kits.
- **`freerdp_web` `20261103.1`** (tag a44abcc → `adaa52f36`, freerdp-web-f8, the owner's go): the Info panel counts the video frames again. It read counters only an archived FreeRDP commit ever filled, so it said "AV1 frames 0 total" on every server; the page now wraps the browser's VideoDecoder itself (web/decode-stats.js) and counts chunks, key chunks, bytes, pictures and decode time per codec, AV1 and H.264. freerdp-web's tests: unit 80/80, i18n 64, page 45. This round's check for it: the demos' "info at the end" shows AV1 frames above 0 (Mac, Windows, xrdp). Pinned again after kit run 41663373883: its `xrdp-gnome` demo had no sound on both tries, but GNOME Shell never reached the overview there (a GeoClue D-Bus timeout 25 s in, the video shows only the wallpaper), and that session sends AV2, which the page's new counter never wraps; the job rerun on a fresh runner with the same page passed.
- **demo.json in four languages**: every entry of `videos`, `clients`, `windows` and `mac` gets `i18n` with the title and caption in Chinese (Simplified), Japanese (です/ます) and French (vous, a no-break space before : ; ? ! and inside « »), from `build/demo-i18n.json`, keyed by the English text (freerdp-web-f8's field shape). The release job adds them (`build/demo-i18n.py`); an English text with no entry, such as a caption changed since, stays English, so edit both together. Product names are kept as they are; titles made only of them ("xrdp + GNOME Wayland, AV1") need none.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261103.2`**: `20261103.1` plus freerdp-ce's c6d03209e ("build several subsystems, pick one at start", stacked on FreeRDP#14006; the owner's go): the shadow server can be built with X11 and Mutter together and takes, at start, the first that finds a monitor (Mutter, then X11); `/subsystem:<name>` forces one, plain `/subsystem` lists them. Builds with one subsystem, as all the kit's are today, behave as before. It lets the coming Linux host be one binary for GNOME and X11 desktops. Also FreeRDP#14004's review (46961cd04, 79d692b40): the 8 MiB default stack is now the CMake variable `WINPR_THREAD_DEFAULT_STACK_SIZE` (default 8388608, 0 = the platform's), same behaviour.
- **The Mac web demo, second pass**: Firefox starts once, headless, before the video (its first launch on a fresh Mac came ~20 s late in kit run 41630233301), and the Mac's screen goes to the largest mode up to 1600 wide before the demo's server reads it (`test/mac/display-mode.swift`; the modes it found are in `web-display.txt`), so the desktop fills more of the page. Firefox's window follows the screen's size.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261103.1`**: `20261102.4` plus three fixes. 7e8ea8f8e (freerdp-d2, FreeRDP#14020): input that races a reactivation is dropped instead of failing the send; the SDL client sends input from its event thread, so a mouse-enter while the server reactivated (a size change) ended the session (kit run 41630233301, the Windows test's ipc session). 46b359005 (FreeRDP#14004 after review): every default-size WinPR thread gets at least 8 MiB of stack on Unix, in place of the shadow client thread's own (macOS gives 512 KB; libavm's AV2 encoder overflowed it). 9f9a5f5d3 (freerdp-ce, FreeRDP#14006's review): the Mutter backend's style fixes, no behaviour change (it stays off in these builds).
- **The Mac web demo, second try**: the first run (kit run 41627099963) recorded 967 frames and 135 s, and the server sent the page AV1 at 15 to 18 fps, but ffmpeg found no frames (a relative output folder; the Windows test passes an absolute one) and Chrome's profile cleanup raced its exit. Both fixed; the AV1 check now counts the server's encoded frames, since the page's Info panel said 0 while the picture came.
- **The Mac host's demo is made the Windows host's way** (the owner: "make mac demo works the same as windows host"): `test/mac-host.sh` now runs FreeRDP Web in headless Chrome (`test/wasm-demo.mjs`, `SERVER=mac`) through websockify to a Mac host of its own with AV1 only, and opens Firefox on the Mac with the media page (Big Buck Bunny, the WebGL Aquarium). No browser window is on the Mac's screen, so the video shows its desktop and Firefox, not a client showing itself. Nothing is typed there (the host runs with -auth, and the runner may not let it inject keys). New job `demo-media` hands the media to the Mac job; mac-host-test gets ffmpeg from Homebrew and 35 minutes. The release takes this video as demo.json `mac` when it exists, else the old screen recording.
- **The release page is pruned, and stays pruned**: `build/prune-prereleases.sh` deleted 176 per-round pre-releases (web-, xrdp-, demo-, pipewire-module-xrdp-, mutter-) whose kit commit has a kit release carrying the same files, keeping the newest 3 of each kind (freerdp-web's kit-release.sh and the demo job read the newest) and every one with no kit release. Before any deletion, the notes and the 8.4 MB of files no kit release holds went into `pruned-20261103-080035.tar.gz` on the pre-release `prerelease-archive` (that one file was taken down on 2026-12-22); tags stay. The release job now runs it after each publish (non-blocking). The older `xrdp-preview-*` pre-releases aren't a kind it prunes.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261102.4`: the rebuild on master `9f9d97e81` again** (it was `.3`, held back when the Windows test lost Ctrl+Alt+Del; freerdp-d2 showed the code involved was unchanged, and the test's race is fixed since kit 20261103.2). Upstream merged #13934 (the Windows shadow service), #13948 (the macOS backend), #13974 (the AV1 tuning) and more; new in it: #13925's review, #13954 rebased, the DXGI cleanup (b2f2f33ac), and freerdp-ce's Linux GNOME shadow backend (upstream PRs #14005, the /monitors errno fix, and #14006) with two fixes on top: 907e1522d no busy loop while clients are connected (WinPR has no auto-reset events; 101 % CPU idle before, 2 % after) and 59330d93d the server ends with 0 when the user stops the sharing. The Mutter backend stays off in these builds; its own product comes next.
- **Ctrl+Alt+Del in the Windows test: back to back again**: the gaps between the keys (yesterday's change) made it fail both tries (kit run 41559774950: the server's key events went from 1,926 to 89,157, the echo of the injected keys through the console flipping Ctrl and Alt before Delete). The settle check, the second try and the noted key count stay.
## 2026-11-02

- **The Windows test types Ctrl+Alt+Del with care** (kit only): kit run 41549326887 failed it because Delete reached the server before Ctrl and Alt and was typed (freerdp-d2: the code involved was byte-identical to the passing release). The test now checks the client is the foreground window after a settle, leaves 150 ms between the keys, tries once more if the server didn't take it (a product fault fails twice), and notes the server's key events before and after (the echo loop of a typed key through this console).
- **FreeRDP back to `20261102.2` for now**: `20261102.3` (the rebuild on master 9f9d97e81) failed the Windows host test (kit run 41549326887): Ctrl+Alt+Del no longer reached the service, and the server got 85,630 keyboard events in the run (a flood; 1 Delete press in the rounds before). The cause is being looked into in FreeRDP; this release ships the page and the install.json `kickstart` on the last good FreeRDP.
- **`freerdp_web` `20261102.1`** (`220ac9656`, freerdp-web-20, the owner's go): the page in four languages (Language menu: Auto, English, 中文, 日本語, Français); Get a server shows the macOS host after Windows, from install.json `mac` (a card per processor: command, the two permissions in the page's own words, restart, removal) with demo.json `mac` as its video; the safety banner opens with "Your security is your own duty": an unofficial community client, as is; its author always keeps RDP behind SSH; every server the kit ships listens on 127.0.0.1 only; never open an RDP port to a network. freerdp-web's own tests: unit 77/77, i18n 64 (Japanese and French browsers added), the server and page tests.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261102.3`: integration-all rebuilt again, on master `9f9d97e81`** (freerdp-d2's integration-all-next2, checked and adopted): upstream merged #13934 (the Windows shadow service), #13948 (the macOS backend), #13974 (the AV1 tuning) and more, so integration-all is master plus 41 commits. New in it: #13925's review (one capability version for AV2, the AV1 I444 flags reused; the test data's AV2 settings), #13954 rebased, the DXGI cleanup (b2f2f33ac: the two access-denied branches of #13949 that our pause made unreachable are gone; #13949's DuplicateOutput retry stays), and freerdp-ce's Linux GNOME shadow backend on Mutter's APIs (600d167a9 also fixes /monitors:N refused when a stale errno was set, in every build; e98a978bd, 5221ef1a8: `-DWITH_SHADOW_MUTTER=ON`, off by default, so no kit product changes yet; its own product comes next). Kit check: every commit of `20261102.2` not in master is in this one; server/shadow/Mac identical. freerdp-d2's Linux build and ctest 179/179 passed, and its WITH_SHADOW_MUTTER build compiles clean.
- **install.json's `mac` entries get `kickstart`**, the restart command alone (freerdp-web asked: the page writes the permissions sentence itself, in four languages).
- **install.json lists the macOS host** (the owner: the page's server install part gets the Mac shadow server): a `mac` entry per architecture (Apple Silicon, Intel) with the file, its URL, the Terminal command from build/macos/host-README.txt (download, unpack with ditto, copy the app and the LaunchAgent, bootstrap it), what to allow in System Settings (Screen Recording, Accessibility) and the removal commands; like the Windows entry, the server listens on 127.0.0.1 only, for SSH.
- **The release carries the macOS host's demo video**: `mac-host.mp4` and `mac-host.jpg`, made from mac-host-test's recording (the first recording: kit run 41460724255, 13.7 s, the client showing the Mac's own screen as a hall of mirrors, System Settings opening), and `demo.json` lists it under `mac` and among the videos. The release job now waits for mac-host-test (still non-blocking).
- **mac-host-test records a demo video**: 15 s of its first session with macOS's own `screencapture -V` (the runner's screen, where our client shows the Mac's own screen), turned into `mac-host.mp4` and a picture when ffmpeg is there; in the job's artifact for now, into the release once it records well.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261102.2`: integration-all rebuilt on FreeRDP master `c6d2998da`** (the owner: "all three as you advise"; freerdp-d2 built the candidate integration-all-next, the kit checked and adopted it): master now has FreeRDP 3.33.0, a security fix, and 15 of our pull requests (#13805, #13933, #13935, #13943, #13946, #13956, #13957, #13961, #13971, #13973, #13975, …), so integration-all is master plus 59 commits instead of master `dae0390a4` plus 69. Each part comes from its current branch with the review fixes: #13934 (the service), #13954 (Windows sound), #13958 (held keys, with the deadlock fix), #13948 (the Mac backend), #13970 (Media Foundation H.264, reworked to fail configuration when the encoder refuses a value; not yet run on Windows Server: this round does), #13974, #13978, #13982, #13983, the AVC444 fixes, the Mac login-window work, the 8 MiB stack. Checked by the kit: every commit of the old integration not in master is in the new one, five Mac ones by content (#13948 is a squash; server/CMakeLists.txt identical, mac_shadow.c only added brackets). Our DXGI pause (feature-shadow-win-service) sits on top of caomengxuan666's merged #13949 and checks first, so the behaviour is ours (a lock can last hours; #13949 gives up after 2 minutes); #13949's DuplicateOutput retry stays. freerdp-d2's Linux build and ctest (179/179) passed.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261102.1`** (`9b32d8883`, freerdp-d2's fix on neon-rgb-to-yuv420, FreeRDP#13983): `20261101.20` plus three commits. The x86 SSE4.1 `RGBToYUV420` (BGRX/BGRA: the H.264 AVC420 encode and AVC444's main view) never wrote U and V for an odd last column or an odd last row; those chroma samples kept whatever the buffer held, so at an odd frame size (e.g. 1601x901) the right or bottom edge came out in a wrong colour. The edges now go to the generic routine, as NEON's do. The test now checks the edges of every implementation: on x86 it failed at 1x1 and 15x3 before the fix and passes after; TestPrimitives and the H.264, planar, progressive and RemoteFX codec tests pass (freerdp-d2, Linux). The Windows and Mac host tests run at even sizes (1600x900, 1024x768), so this round doesn't exercise the edge itself.
## 2026-11-01

- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.20`** (`e95e6755d`, freerdp-d2's 63da26ad1 on shadow-client-thread-stack, the owner's go): `20261101.19` plus an 8 MiB stack for the shadow server's client thread, which encodes inline. With the platform's default (512 KB on macOS), libavm's AV2 encoder overflowed it: the Mac host died at the start of every AV2 session (SIGBUS in `___chkstk_darwin` ← `av2_pack_bitstream`, two macOS crash reports, kit mac-capture-probe run 41370598608). freerdp-d2 reproduced it on Linux with a 512 KiB thread stack (3 of 3 crashed, fault 524,480 bytes below the stack top in the recursive partition search) and the fix held (3 of 3). On Windows the flag makes it a reservation, committed as used. The Mac host's LaunchAgent takes `/gfx-av2` again, and mac-host-test's AV2-capable client expects AV2.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.19`** (`3d563e528`, freerdp-d2's 72b43140e on shadow-release-held-keys, the owner's go): `20261101.18` plus one fix for a deadlock that `.8`'s release of held keys (#13958) brought in. On a client's Synchronize, `shadow_input_release_keys` took the server's client-list lock to see whether another client still held a key, while the capture thread held that lock around `shadow_subsystem_frame_update`, which waits for every client thread to take the frame (`WaitForSubscribers`): each waited for the other, and every later user of the lock stopped too (the next client, the sound thread). It needed a frame right around the Synchronize, so it was intermittent; the Mac host hit it in every mac-host-test run, and `sample` of the frozen server on the macOS runner showed exactly those two threads (kit run 41377533918). `win_shadow.c` has the same lock-and-wait pattern, so the Windows host could freeze the same way. The fix counts each key's holders under the server's own lock and no longer touches the client list; a key another client holds stays down, as before. freerdp-d2's reproduction on Linux (an X11 shadow made to lock like Mac/Windows, the screen changing, repeated connects): hung in 4 of 7 runs before, none in 8 runs (320 connects) after. The cherry-pick's conflict with the AV2 fields in `shadow.h` resolved as freerdp-d2 did (both files byte-identical to its f4e47369c).
- **The macOS host leaves AV2 out for now: an AV2 session crashed it.** mac-host-test and the `mac-capture-probe` branch (run 41370598608) showed the server dying at the start of every AV2 session, twice, with macOS crash reports: `SIGBUS KERN_PROTECTION_FAILURE` in `___chkstk_darwin` called from libavm's `av2_pack_bitstream`, on `shadow_client_thread`, which encodes inline. That is a stack overflow: FreeRDP creates that thread with the platform's default stack (`shadow_client.c:3236`, `CreateThread(nullptr, 0, …)`), 512 KB on macOS against 8 MB on Linux and 1 MB on Windows (whose AV2 check passes). The LaunchAgent drops `/gfx-av2`, so the kit's clients, which offer AV2 by default, get AV1 (339 and 352 AV1 frames in the same probe); the README and release notes say AV1 and H.264. The FreeRDP fix (a larger stack for that thread) is asked of a FreeRDP session; AV2 comes back with its pick. Also seen, not yet understood: sometimes the first session after the server starts hangs before the GFX caps confirm.
- **mac-host-test, round 2**: its first run (kit 41366524328) found that the macOS host goes down at the start of an AV2 session on the runner (its log ends at the AV2 caps confirm, the port closes); the test's "AV1" session had got AV2, since the client offers both and the server takes AV2 first. AV1 now runs with `/gfx:AV2:off`, AV2 runs last, the test checks the host is still alive after each, and it keeps macOS's crash reports of the server.
- **The macOS host is tested on CI, like the Windows one** (the owner: "a macOS demo like Windows?"): a new job, `mac-host-test`, runs this round's FreeRDP-Shadow.app on a GitHub macOS runner (arm64) sharing the runner's own screen, and this round's macOS client connects twice (`test/mac-host.sh`): an AV1 session and an AV2 session, each needing at least 30 frames in 20 s, with screenshots. It was thought impossible (a CI Mac can't grant Screen Recording), but GitHub's macOS images grant it to `/bin/bash`; the throwaway branch `mac-capture-probe` found the way (run 41366210580: 348 AV1 frames, up to 29 fps, the Mac's hall of mirrors). The host runs with `-auth` there, since the in-session host takes only the screen owner's login and the runner account's password can't be set; and apps open and close during each session, since ScreenCaptureKit hands over a frame only when the screen changes. New, so it doesn't block a release yet; a demo video comes next.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.18`** (`18da48a67`, freerdp-84's 523258ddc, the owner's go): `20261101.17` plus NEON `RGBToAVC444YUV` and `RGBToAVC444YUVv2`. arm64 had none, so H.264 AVC444 on the Mac host converted every frame in generic C. Byte-identical in both views (edge columns and an odd last row go to the generic double-row routine, as SSE4.1 does). Unit-tested on an Apple M5: TestPrimitivesYUV 3/3, 80 strict AVC444 cases (v1 and v2, both views whole; two mutants caught); 1080p v1 1.93 → 0.40 ms, v2 2.22 → 0.44 ms. Only arm64 builds change. It shows in a Mac host session that uses AVC444, which the LaunchAgent's `-gfx-avc444` leaves out; not measured in a session.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.17`** (`dc8706adf`, freerdp-84's 72e4a7e96, the owner's go): `20261101.16` plus a NEON `RGBToYUV420_8u_P3AC4R`. arm64 had none, so on the Mac host AV1 I420 and the YUV conversion in front of H.264 (`codec/yuv.c`) ran generic C. Byte-identical to the generic routine (the columns past the last 16-pixel block and an odd last row go to it). Unit-tested on an Apple M5: TestPrimitivesYUV 3/3, 32 strict generic-vs-NEON cases (5 formats, odd sizes, padded strides; a wrong-coefficient mutant caught); 1080p 1.13 → 0.20 ms. Only arm64 builds change (the Mac host, the Mac and Linux aarch64 clients); not yet measured in a Mac host session.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.16`** (`c810f068e`, freerdp-84's 6530a9025, the owner's go): `20261101.15` plus an AVX2 `RGBToI444_8u` (its own source file built with -mavx2, picked at run time when the CPU has AVX2, as prim_copy_avx2 is). 1080p 1.02 ms (SSE4.1) → 0.54 ms; byte-identical output, so the AV1 stream doesn't change. TestPrimitivesYUV passes on amd64 (widths 31/32/33/63 added; a wrong-permute mutant caught).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.15`** (`53b98dda2`, freerdp-84's i444-simd 21f9db383, the owner's go): `20261101.14` plus one commit. `RGBToI444_8u` had only a per-pixel generic routine (FreeRDPReadColor + FreeRDPSplitColor for each pixel); it now has a fast path for the 32-bit formats, generic, SSE4.1 and NEON, with the same integer math, so the output is byte-identical and the AV1 stream unchanged: 1080p 10.6 ms → 1.0 ms (SSE4.1) / 1.1 ms (generic). freerdp-84's AV1 I444 bench: 1080p text 21.7 → 11.7 ms per frame, video 20.6 → 14.9, idle 8.4 → 7.1; 900p text 17.9 → 10.8, video 15.9 → 11.5; PSNR and bit rate the same. TestPrimitivesYUV passes on amd64 (two mutants caught); NEON passed 56 of 56 cases under qemu-aarch64 and TestPrimitivesYUV natively on an Apple M5 (1080p: NEON 0.37 ms, generic C 0.77 ms); not yet in a Mac host session. The Windows job's `av1-stats.txt` should show lower encode times.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.14`** (`8b613b0a2`, freerdp-bc's dbc167b07, the owner's go): `20261101.13` plus one Mac fix. The Mac shadow server ignored the RDP Synchronize event, so the Caps Lock flag on the key events it posted was whatever the last client had left, and a new client with Caps Lock off typed capitals. It now follows the client's Caps Lock. Proven on a Mac in daemon mode: before, abc / Caps / def typed "ABCdef"; after, "abcDEF" in 6 of 6 runs, with "synchronize 0x00000000: caps lock off" at each connect. Not run end to end: a client connecting with Caps Lock on (the test's X server can't set the Lock modifier); the same path with the bit set.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.13`** (`843fb8507`, freerdp-bc's 6ba69fe38, the owner's go): `20261101.12` plus one Mac fix. The Mac host never sent its cursor shapes, so clients drew only their default arrow: the shadow server sends shapes only when ShowMouseCursor is set, which only `/server-side-cursor` does (its help text reads the other way round), and otherwise sends SYSPTR_DEFAULT. The Mac's frames never contain the cursor, so the Mac backend now always sets it, in the app as packaged today and in daemon mode. Proven with xfreerdp3 3.32.2: before, 5-6 xf_Pointer_SetDefault and no xf_Pointer_New; after, xf_Pointer_New x5 and Set x10 as the Mac's cursor changed (text 23x22 ↔ arrow 28x40).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.12`** (`f1f151455`, freerdp-bc's feature-shadow-mac-loginwindow, three more commits, the owner's go): `20261101.11` plus the display following. The Mac shadow surface follows a display change (a ResetGraphics to the client at the new size), at the login-window handover too; the displays are checked once a second, since the reconfiguration callback never reaches a CLI process without an NSApplication; and when ScreenCaptureKit names a display differently from Quartz (as root at the login window Quartz gives IDs 26/28/30 where ScreenCaptureKit lists 1), the display of the same size is captured, where the login window's capture failed once a second before. Proven on a Mac (macOS 26.7.1, daemon and agent, one client connection never reconnected): 1470x956 → 1280x832 → 1470x956 in the session, each a ResetGraphics; logout at 1280x832 with the login window captured through the fallback; login back to 1470x956. The in-session app gets the follow too.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.11`** (`c40d50851`, freerdp-bc's feature-shadow-mac-loginwindow, stages 1-3, the owner's go): `20261101.10` plus four Mac commits. The Mac shadow server can run as a root daemon with an agent in each session (the login window included), over XPC: input goes to the HID system as root at the login window, and any local user but root may log in there. Proven on a Mac (macOS 26.7.1): the login window over RDP, typing into its password field, and one client connection kept from the login window through the login to the user's desktop, the agent switching at logout and login. It is opt-in (`FREERDP_SHADOW_MAC_AGENT_SERVICE` and a new `freerdp-shadow-agent`); the kit's package still runs the app in the user's session as before, and packaging the daemon mode (a root LaunchDaemon with `HOME=/var/root`, a LaunchAgent for LoginWindow and Aqua) is a release of its own. Not handled yet: a different display size at the handover.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.10`** (`17a07c355`, freerdp-bc's shadow-avc420-v10, FreeRDP#13978, the owner's go): `20261101.9` plus one fix. The shadow server enabled AVC420 only for clients whose caps carry `RDPGFX_CAPS_FLAG_AVC420_ENABLED`, an RDP 8.1 flag, so an RDP 10 client (Windows' own Remote Desktop client, xfreerdp3) never got plain AVC420, and with `-gfx-avc444` fell back to RemoteFX. Now 8.1 sets keep their flag and 10.0+ sets get AVC420 unless they say AVC_DISABLED; the server's `-gfx-avc420` still applies. freerdp-bc's A/B on the Mac (server `-gfx-avc444`, xfreerdp3 3.32.2): RemoteFX x836 with the first frame after 24 s before, AVC420 with the first frame after 8 s after. So `-gfx-avc444` now means AVC420 for every modern client: the Windows host keeps it (its README says so), and the Mac host's LaunchAgent takes it again (AVC420 measured 15-18 times less traffic than AVC444 there).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.9`** (`08b240301`, freerdp-71's h264-diff-tile-chroma-rows, the owner's go): `20261101.8` plus one fix. `diff_tile` read a tile's U and V at row y instead of y/2: a 256x256 grey frame whose lower half changed colour reported 12 changed tiles, 4 of them falsely in the upper half; now exactly the 8 lower ones. AVC444v1 with changed regions 33.5 → 34.2 dB with 3% fewer bits, AVC420 unchanged. The whole stack `.5` to `.9` against master (freerdp-71, OpenH264, changed regions): AVC444v2 12.2 dB at 22.5 Mbit/s → 35.1 dB at 12.2 Mbit/s, AVC420 2.85 → 0.39 Mbit/s (-86%) at the same quality; h264.c and yuv.c blob-identical to its measured integration-shadow-win 72c9249f1.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.8`** (`c310adbb6`, freerdp-71's h264-encode-keep-last-frame, the owner's go): `20261101.7` plus one fix. The H.264 encoder alternates between two sets of planes and converts only the changed region, so outside it the encoder saw the frame before last, or black (the second set starts zeroed): a "change" on every frame. It now copies the last frame's planes first, unless the region is the whole frame (up to 4.3 MB of memcpy per frame at 1600x900). Measured alone on master: AVC420 with changed regions 2.85 → 0.61 Mbit/s at the same quality. The trade-off, measured: with OpenH264's all-keyframe AVC444, bits go up 13% (12.0 → 13.5 Mbit/s for v1), since those keyframes were cheap while half black; Media Foundation's AVC444 predicts from the last frame and should gain instead (not measured; the Windows job's AVC444 record shows it). Picked with the conflict against `.6` resolved as freerdp-71 did (both helpers, `.6`'s first).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.7`** (`4ee6e9c3c`, freerdp-71's avc444v2-aux-change-detect, the owner's go): `20261101.6` plus one fix. The change detection compared AVC444v2's auxiliary (chroma) view at screen columns, but v2 lays that view out by the frame's width. Measured alone on master: AVC444v2 full frame 33.9 → 35.1 dB (+5% bits); AVC420 and v1 byte-identical. With `.5` and `.6`, AVC444v2 with changed regions goes from 12.2 dB at 22.5 Mbit/s to 34.9 dB at 12.1 Mbit/s, the same as a full frame. Picked on integration-all with the conflict against `.6` in h264.c's detect_changes calls resolved as freerdp-71 did (h264.c and yuv.c blob-identical to its measured integration-shadow-win e35bc1171).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.6`** (`eb2147f27`, freerdp-71's h264-encode-aligned-regions, the owner's go): `20261101.5` plus one fix. Clients rebuild AVC444's chroma relative to each region's corner (odd columns and rows, quarter samples), and the shadow server's changed regions started at any pixel. `avc420_compress`/`avc444_compress` now round a region out to the 16-pixel macroblock grid, inside the frame. Measured alone on master (freerdp-71, Linux): AVC420 with changed regions 2.85 → 1.86 Mbit/s at the same quality, AVC444v1 33.5 → 35.0 dB with 19% fewer bits, full frames byte-identical. The Windows job's AVC444 record (`avc444.png`) is the release test.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.5`** (`aa5bb29a8`, freerdp-71's avc444v2-encode-region, the owner's go): `20261101.4` plus one fix, the cause of the blocky AVC444 picture, and not the Media Foundation encoder (the reference-frame idea was ruled out on the runner: mf-scratch run 41277334615, 1, 2 and 4 references made the same stream size). The shadow server encodes only the changed rectangle, and for AVC444v2 `RGBToAVC444YUVv2` put the V half at the region's width/2 from the U half, where the layout needs the frame's width/2 (MS-RDPEGFX 3.3.8.3.3): every region narrower than the screen wrote its chroma detail into the wrong columns, and it built up frame after frame, with OpenH264 too. `yuv.c` now converts whole rows for the auxiliary view (what is sent is still decided by change detection, so no extra bits): AVC444v2 with dirty rectangles went from 12.2 dB at 22.5 Mbit/s to 30.7 dB at 12.6 Mbit/s in freerdp-71's harness; full-frame v2, v1 and AVC420 are byte-identical. The release test is the Windows job's AVC444 record: `avc444.png` against `.13`'s. The Windows host keeps `-gfx-avc444` until that is seen; turning AVC444 on there is its own later release.
- **Correction: the Windows host's `-gfx-avc444` gives modern clients RemoteFX, not AVC420** (found by freerdp-bc): FreeRDP's shadow server turns AVC420 on only for clients whose caps carry `RDPGFX_CAPS_FLAG_AVC420_ENABLED`, which RDP 10 caps never do, so Windows' own Remote Desktop client falls back to RemoteFX (correct pictures, more bytes). The Windows host keeps the flag until the AVC444 fixes (FreeRDP 20261101.5-.9) are in, since AVC444 is blocky before them; the README now says so. The test's AVC420 check passed because its client asks for AVC420 alone.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.4`** (`b5a9a3314`, freerdp-bc's FreeRDP#13975, the owner's go): `20261101.3` plus a VideoToolbox H.264 encoder. The Mac host had no H.264 encoder (VideoToolbox only decoded, the Mac build has no OpenH264 or FFmpeg), so clients without AV1 got RemoteFX: an idle screen cost about 65 KB/s, now about 1.4 KB/s, and keys arrive within seconds over a ~60 KB/s link where RemoteFX queued them for minutes. Its LaunchAgent keeps the default, AVC444: an RDP 10 client gets no plain AVC420 from FreeRDP's shadow server (`shadow_client.c:1876` reads `RDPGFX_CAPS_FLAG_AVC420_ENABLED`, a flag only RDP 8.1 caps carry), so with `-gfx-avc444` it would get RemoteFX, which starved a ~60 KB/s link (freerdp-bc, 2026-11-01). Forced AVC420 from the client side measured 15-18 times less traffic than AVC444 (median frame about 60 times smaller), which a FreeRDP fix for that flag is to bring to RDP 10 clients. VideoToolbox on the Mac offers H.264 and HEVC encoders in hardware and no AV1 or AV2 one (VTCopyVideoEncoderList), so AV1 and AV2 stay software encodes there. Proven on the Mac by freerdp-bc (TestFreeRDPCodecH264 256 round trips on the hardware encoder; the shadow host with xfreerdp3 3.32.2, a correct picture; and integration-all's b5a9a3314 itself, built on an Apple M5 with macOS 26.7.1: TestFreeRDPCodecH264 passed, 256 encoder sessions on the hardware encoder, the merged test's VideoToolbox branch run); CI only builds and packages it. Cherry-picking it onto integration-all met the Media Foundation encoder's change to TestFreeRDPCodecH264.c: both kept (the MF probe, and VideoToolbox among the builds that can encode).
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.3`** (`87e14738c`, freerdp-7a's AV1 round 2, the owner's go: "2 or 3 Mbit/s is OK, even 4"): `20261101.2` plus four commits. The shadow server's AV1 target goes from 500 to 3000 kbit/s (video +1.5 dB against 2 Mbit/s, the same encode time; text and an idle desktop stay under 750 kbit/s at any target). The encoder converts only the damaged rectangle to YUV and is told which rectangle that is (I444 idle -58%, video -18 to -22% encode time, the same PSNR); on Windows the damage comes from DXGI's dirty rectangles. AV1 also joins the full-frame codec list it was missing from. And the X11 shadow backend compared captures including the alpha byte, so every capture looked like a whole new screen (new TestShadowCaptureCompare): the kit builds no X11 shadow, but integration-all carries all of our FreeRDP. freerdp-7a's numbers are from Linux (8 cores); the Windows job's `av1-stats.txt` has the runner's.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.2`** (`9d88f4d2a`, freerdp-71's DXGI fix, the owner's go): `20261101.1` plus one commit. A shadow server in the user's own session (not the service) kept a dead desktop duplication when the screen locked, so each capture pass, up to 120 a second, failed again and logged an error for as long as the screen stayed locked. Now it logs one "capture paused", tries again every 250 ms (at once on a desktop change, so the service still follows to Winlogon) and logs "capture resumed". The Windows job runs freerdp-71's `test/lock-resume.ps1` after its main test, as a record (its VERDICT in `lock-resume/after-summary.txt`); no A/B (the owner: no A/B that day), so the bug on `.1` rests on reading the code.
- **The Windows host leaves AVC444 out** (freerdp-71's finding, kit only): its install command (README, release notes) and the test's service now pass `-gfx-avc444`. The shadow server offers AVC444v2 to every RDP 10 client that doesn't refuse H.264 (`shadow_client.c:1001-1013`), so Windows' own Remote Desktop client got AVC444 from the Media Foundation encoder, and the `.13` round's `avc444.png` is blocky in the deeper levels where `h264.png` (AVC420) is sharp. FreeRDP's AVC444 sends luma and chroma pictures in turn, from one encoder: it needs one that predicts from two pictures back (as GNOME Remote Desktop's x264 does); OpenH264 makes every picture a keyframe there (11.6 Mbit/s against 0.42 for AVC420, freerdp-71's measurement). FreeRDP clients still get AV2 or AV1 first. The test's AVC444 pass stays a record.
- **`freerdp`, `freerdp_host`, `freerdp_mac_host` `20261101.1`** (`d49eb0322`, freerdp-bc's FreeRDP#13971, the owner's go): integration-all `20261031.13` plus one WinPR fix. Its Apple key table mapped the right Control key (`kVK_RightControl`) to the right Windows key, so the Mac host dropped it ("no key for scancode 0x011d"); now it is VK_RCONTROL. Verified on the Mac (right Ctrl+A/E typed as expected, 0 dropped keys) and by `TestScancode` (fails without the fix, passes with it). It touches only WinPR's input tables, which every product carries.

## 2026-10-31

- **AV1 encodes in realtime: `freerdp`, `freerdp_host`, `freerdp_mac_host` `20261031.13`** (`1411e7524`, freerdp-7a's av1-encoder-tune, the owner's plan): `.12` plus two commits. FreeRDP's av1.c made no `aom_codec_control` calls, so libaom ran at cpu-used 0 (its slowest), on one thread, without its screen-content tools. It now runs at cpu-used 10 with `AOM_CONTENT_SCREEN`, row-mt and up to 4 threads: freerdp-7a's bench on Linux (8 cores) 2.4-2.7x faster at 1080p and 5.5-10.5x at 900p/720p, text +12 dB at fewer bits; a 20 s X11 shadow session at 1600x900 I444 made 642 frames (the 32 fps cap) where master made 240, on less CPU. The shadow server logs the encoder's numbers every 5 s per client; `test/windows-host.ps1` keeps them in `av1-stats.txt`. Only the hosts encode AV1 (libaom); the clients decode with dav1d, unchanged.
- **The H.264 check, fixed** (round 41265999593 failed only there): `freerdp-shadow-cli` allows AV1, AVC420 and AVC444 by default and tries AV1 first, and the test client offers AV1, so the session was AV1 and Media Foundation never encoded. The test's H.264 server now runs with `/gfx-av1:off -gfx-avc444`. An AVC444 session (what Windows' own client asks for) runs as well and is recorded in `notes.txt`, not checked yet. The host README said to add `/gfx-avc420`; it is on by default, and the README now says so.
- **The Windows host encodes H.264 with Media Foundation: `freerdp`, `freerdp_host`, `freerdp_mac_host` `20261031.12`** (`2b9e65a99`, freerdp-71's FreeRDP#13970, the owner's go): integration-all `.11` plus the encoder (`libfreerdp/codec/h264_mf.c`, Windows' own H.264 MFT: low latency, Constrained Baseline, no B-frames, one GOP) and its test. The host builds with `-DWITH_MEDIA_FOUNDATION=ON`, so `freerdp-shadow-cli /gfx-avc420` serves clients that only decode H.264 (Windows' own Remote Desktop client among them), with no OpenH264. The installed service keeps `/gfx-av1 /gfx-av2`. The host build also makes a test-only SDL3 client that decodes H.264 through Media Foundation (`h264-test-client-windows-x86_64.exe`, its own artifact, never released): `test/windows-host.ps1` checks AVC420 frames and the server's encoder line with it. The kit's Windows client keeps H.264 off: with it, FreeRDP asks Windows' own Remote Desktop for AVC444 by default. Proven before the pick on Windows Server 2025 (kit branch mf-scratch, run 41262537989: the round trip test passes, output from frame 0, 4.7 ms per 720p frame).
- **One FreeRDP: `freerdp`, `freerdp_host` and `freerdp_mac_host` `20261031.11`** (`be0506d8f`, the owner: "integration all"): the fork's new `integration-all` is integration-latest (the clients' `.9`) plus every commit of integration-shadow-win (the Windows host's `.8`) and integration-shadow-mac (the Mac host's `.10`) not in it already, 24 cherry-picks with no conflict, all on master dae0390a4. The three products now build the same commit, so a fix in the shadow server or the clients reaches all of them in one pick. The clients gain only server-side code (the shadow server is not in their builds); the hosts gain the clients' fixes in the shared libraries (the padded-bitmap fix #13946, the decoder-only libavm build, the rdpsnd client's dropped wave).
- **AV2 on by default** (the owner, 2026-10-31): where both ends have it, sessions use AV2.
  The xrdp packages built with AV2 ship `gfx.toml` with `order = [ "AV2", "AV1", "H.264",
  "RFX" ]`, and the install notes now give the command that puts AV1 first again. The Windows
  host's install command and the Mac host's LaunchAgent add `/gfx-av2` next to `/gfx-av1`.
  Clients that don't offer AV2 still get AV1 (or H.264). The web tests expect AV2 from xrdp
  where its packages have it. The Windows test keeps its own AV1 sessions, and the page's
  presets are unchanged (a freerdp-web change).
  The GNOME and KDE test images now set the same order (AV2 first where their xrdp has it):
  the GNOME image still checked for AV1 first and did not build (kit run 41254428284).
- **`freerdp` `20261031.9`** (`76b4c2e1f`, freerdp-59's, from integration-latest): `.7` plus
  two fixes. The SDL3 clients' connection dialog and clipboard read a freed queue item for
  every message (FreeRDP#13961; master d5d230ddd turned a copy into `auto&` before `pop()`), so
  the page log read "����ection is being established": valgrind on sdl-freerdp 165 errors with
  `.7`, 0 with `.9`. And a sound wave that does not decode is dropped, sound plays on
  (FreeRDP#13957). The web test now fails on a garbled page log.
- **`freerdp` `20261031.7`** (`d7f066be3`, freerdp-59's, from integration-latest): the clients
  move to FreeRDP master dae0390a4, where our Emscripten and SDL pull requests are now merged;
  on top only the AV2 extension (#13925), the physical monitor size (#13805) and xrdp's padded
  bitmaps (#13946). The TLS 1.2 retry (#13944, closed) is gone: the kit's LibreSSL patch fixes
  the cause. Tested before the pick: ctest 211/211, kit round 41199723802, xrdp sway e2e 57/57.
- **`freerdp_host` `20261031.8`** (`be82c8dc0`, freerdp-59's, from integration-shadow-win):
  `.6` plus FreeRDP#13958, the keys a client leaves held are let go when it leaves or sends a
  Synchronize (a client dropped mid-shortcut left Win or Alt down on the console; shown on the
  X11 shadow server, before and after, and on Windows 11: a client pressed Win+Alt and was
  killed without a disconnect; with the old host LWin and Alt stayed down, with `.8` none, as
  Windows' own GetAsyncKeyState reads it). The host README drops its known-issue paragraph.
- **`avm` `20261031.2`** (`b132a0a6`, avm-6e's): two encoder thread races fixed (tile-packing
  counters, TMVP bands); bit-exact with `20261031.1` at 1 and 4 threads. The first race is why
  `20261031.1`'s ARM bench stream differed from x86. avm-release-kit's new thread-safety gate
  (TSan): 14/14 on this pick, 12/14 failing on `20261031.1`.
- **Upstream, TLS 1.3 to Windows' own Remote Desktop**: FreeRDP#13944 (the retry with TLS
  1.2) is closed, since the cause is LibreSSL's ClientHello; it is reported to LibreSSL as
  libressl/portable#1452 (a bug report, no code). `freerdp` `20261031.3` keeps the retry
  commit; the kit's LibreSSL patch is the fix for the Windows and web clients until LibreSSL
  decides.
- **`freerdp_host` `20261031.6`** (`c4a445237`, freerdp-59's, from integration-shadow-win):
  uninstall puts back the Ctrl+Alt+Del policy as install found it (`SoftwareSASGeneration`;
  install keeps the old state in the service's key and changes it only when services could
  not send Ctrl+Alt+Del; tested from not set, 2 and 3), so README.txt drops its `reg delete`.
  It is `20261031.5` plus that, and `20261031.5` (`d2136687d`) made the Windows host's sound
  work. It offered Opus with a block alignment of 4, so rdpsnd padded every packet and the
  client's decoder gave up after the first one; now 1 (FreeRDP#13954; the generic fix in
  rdpsnd's server is freerdp-d0's #13952). Measured on a Windows 11 PC: a 1 kHz tone at
  -12 dBFS captured by the shadow server came out at -12.0 dBFS on the client, 321 packets
  in 16 s (before: 1, then silence). The runner has no sound card, so the kit's test still
  says SKIP there. Rebuilt on master dae0390a4; the 1601 x 901 fix is FreeRDP#13956.
- **The macOS host joins the release** (the owner: "do not do real build, just as it should works,
  go on"): kit.yml builds it on both architectures (job `mac-host`, as mac-host.yml does on its
  branch), and the release carries `freerdp-host-<version>-macos-arm64.zip` and `-x86_64.zip`
  with a line each in the release notes. It is built and packaged, not tested: a CI Mac cannot
  grant a new app Screen Recording. The site's Get a server doesn't show it yet (a page change).
- **`freerdp_mac_host` `20261031.10`** (`fc2c32540`, freerdp-d0's, from integration-shadow-mac,
  in place of `20261031.4`): the extended keys reach the Mac: both Command keys (so ⌘C and ⌘V),
  the arrows, Home/End, PgUp/PgDn, Forward Delete, keypad Enter and right Option/Ctrl
  (`mac_shadow.c` looked up the Apple key code without KBDEXT; the X11 shadow ORs it in).
  Also rdpsnd's server no longer pads Opus waves (#13952), and `-sec-nla` turns EXT off too
  (#13953). Tested on the Mac: it builds with no warnings, and a client connected and saw the
  screen; the full key run and the sound run are still to do (the Mac's ssh timed out).
- **A new product: the macOS host** (the owner: "make it possible", freerdp-d0's work).
  `freerdp-host-<version>-macos-<arch>.zip`: FreeRDP's shadow server as FreeRDP-Shadow.app
  (bundle id org.freerdp.shadow; signed ad hoc, so each update asks for Screen & System
  Audio Recording and Accessibility again, as freerdp-d0 measured: an ad hoc signature's
  designated requirement is the build's own hash, a stable one needs a signing identity), a LaunchAgent that starts it in your session at
  login (`/sec:tls`: logins are the Mac's own), and a README. **`freerdp_mac_host`
  `20261031.4`** (`920d496f4`): ScreenCaptureKit capture of every display and of the sound
  the Mac plays, Quartz input, the cursor drawn by the client, capture again after the
  display sleeps; confirmed by the owner on his Mac. `build-macos-client.sh` builds it with
  `HOST=1` (macOS 13 at least, libaom for AV1, libavm for AV2), and
  `.github/workflows/mac-host.yml` builds and packages it on both architectures; CI cannot
  grant a new app Screen Recording, so the capture itself is tested by hand on a Mac.
- **LibreSSL patched: NLA over TLS 1.3 to Windows' own Remote Desktop** (the owner: "patch
  libressl"). LibreSSL's TLS 1.3 client sends `psk_key_exchange_modes` only when it means to
  resume, so a first connection has none; Windows' Schannel then fails issuing its session
  ticket and ends the connection with internal_error, right on the first CredSSP message.
  OpenSSL always sends it, so the kit's Linux and macOS clients (OpenSSL) connected and the
  Windows and web clients (LibreSSL) did not (freerdp-59, on a Windows 11 host: a minimal
  LibreSSL client 0/3, patched 3/3). `build/patches/libressl/0001-tls13-send-psk-kex-modes.patch`
  sends it always, as OpenSSL does; LibreSSL's master still has the old condition
  (2026-10-31). The kit applies a source's patches after unpacking (`build/lib.sh`,
  `build/patches/<name>/*.patch`), and their hash joins its build stamp. The Windows run's
  TLS probe (native client, no `/tls` option) tells whether it works; the demos keep
  `/tls:enforce:1.2` until it does.
- **Correction, `freerdp` `20261031.3`**: its TLS 1.2 retry (FreeRDP#13944) never fires with
  LibreSSL, where the failure shows on the first write, not as the alert it waits for; it
  needs rework (freerdp-59). The entry below said every client reconnects with TLS 1.2.
- **libavm `20261031.1`** (`02733e96a`, avm-6e's): speed 10's time budget (opt-in), the
  per-frame mode-info clear from 3.3 to 0.3 ms, SIMD avg 8x8; bit-exact.

## 2026-10-30

- **AV2, in every client and the Windows host** (the owner: "go ahead", with AV2 opt-in next to
  AV1). A new pin, **`avm` `20261030.1`** (`dc33252c9`): libavm, AV2's reference, from
  the AVM work's own release (its release kit gates it: 56/56 decode vectors on x86_64,
  aarch64 and wasm), built here with the same options (its two ML encoder experiments
  off, so no TensorFlow Lite and nothing downloaded during the build). **`freerdp`
  `20261030.3`** (`57d847e65`): integration-latest-av2, the clients' FreeRDP plus the AV2
  extension, FreeRDP#13925 (5 commits); the Linux, Windows and macOS clients now
  decode AV2 with libavm and offer it, and servers keep picking AV1 unless told to use
  AV2. The web client too since **`freerdp` `20261030.5`** (`83e58241c`): our
  `av2-decoder-only` commit lets av2.c link a decoder-only libavm (`WITH_AVM_ENCODER=OFF`,
  libavm with `CONFIG_AV2_ENCODER=0`, as the AVM release kit builds it for wasm): its
  WebAssembly grows 10.6 -> 12.6 MB (+19 %; the whole library, encoder included, made it
  15.9 MB, so 20261030.4's kit left AV2 out of the page). **freerdp-web `20261030.5`**:
  About names the AV2 decoder (libavm, in the page). `test/windows-host.ps1` also logs
  the web client in to the AV2 server: the server must confirm AV2 (FRDP_2) for it.
  On ARM64 Windows libavm is built with `CONFIG_RUNTIME_CPU_DETECT=0`: its
  `arm_cpudetect.c` knows MSVC's way to ask the CPU, not mingw clang's, and NEON is in
  every ARM64 CPU (run 41116070345's windows (aarch64) job failed there).
  **`freerdp_host` `20261030.4`** (`7ee083d79`): the Windows host's FreeRDP plus the
  same extension, so its shadow server encodes AV2 when started with `/gfx-av2` (the
  service's install line keeps AV1). `test/windows-host.ps1` adds an AV2 session with the
  run's own client: the frames must come in as `RDPGFX_CODECID_AV2` (a scratch run of the
  same build: 136 of them, run 41110824436).
- **AV2 in the web client, fixed; libavm `20261030.2`** (`faad89dfe`). Run 41117771521
  built every native client with AV2 but not the web client: a decoder-only libavm
  installs no `avm_encoder.h`, and the earlier local build had passed only on headers a
  full build had left in its cache. Our FreeRDP commit `av2-decoder-only` now leaves the
  encoder's headers, fields and code out when libavm has no encoder (`#if` guards instead
  of stubs); **`freerdp` `20261030.6`** carries it (integration-latest-av2). libavm
  20261030.2 (the AVM release: NEON high-bit-depth loop filter, SIMD128 for WebAssembly)
  is built for the browser with `AVM_TARGET_CPU=x86`, its SSE kernels compiled to
  SIMD128, 1.3-1.5x faster decoding; checked with a build from an empty work tree.
- **libavm `20261030.3`** (`45f70cd11`). The encoder's realtime speed 10 (camera-like
  content) decides blocks without the full RD search: 1440p on 4 threads goes from 25 to
  about 35 fps in the AVM release's own measure, at +11.6 % BD-rate, on speed 10 only;
  speed 9, which the Windows host uses for screens, is unchanged. Two per-block clears are
  trimmed, bit-exact, in the decoder too. libavm now asks an ARM64 Windows CPU what it has
  when built with mingw, so the Windows ARM64 client gets its run-time CPU check back.
- **freerdp-web `20261030.6`** (`dd551139d`): Session settings' Video is a list of codecs
  in an order (the owner's idea): *Least data*, *Least CPU* and *Custom* (drag and drop, or a
  row's arrows) next to Automatic, which still sends a bare `/gfx`. RDP cannot send an
  order (the server confirms the best capability set it knows), so the page keeps the
  list's order by leaving out a codec the server would take before one placed above it.
- **`freerdp_host` `20261031.2`** (`39bc96a1`, freerdp-59's): `20261030.7` plus
  shadow-win-monitor-bounds. Windows gives a monitor's right and bottom as exclusive bounds,
  the shadow core read them as inclusive: a 1600 x 900 screen became a 1601 x 901 surface, the
  copy rounded to 16 rows and clipped to it read one row past the 1600 x 900 capture, and the
  server died on the first frame (run 41166695002, the first with a 1600 x 900 screen; at
  1024 x 768 the rounding happened to fit, and clients were told 1025 x 769 since 2014).
- **freerdp-web `20261030.7`**: only its page test changes, which still chose the AV1 4:2:0
  that 20261030.6 replaced and so stopped `site.yml` before 20261030.6 went live (site run
  41164816290; the live site stayed on 20261031.1). It chooses Least data now.
- **libavm `20261030.4`** (`caea56916`): the encoder's realtime speed 10 at the middle
  point the owner chose between speed and quality: against the full RD search +4.8 % BD-rate
  (was +11.6 %) for about 11 % more encoding time (1440p in the AVM release's CI: x86
  17.4 -> 16.1 fps, ARM 23.8 -> 21.4 fps); the decoder and screen content are unchanged.
- **The Windows host's demo, as the others** (the owner: Start's search was slow, and what was
  typed landed in it; a dialog about the paging file sat on the desktop; the desktop
  filled half the picture). `test/wasm-demo.mjs` starts Notepad from Win+R's Run box (a
  new `chordRemote`: a key with the Windows key held), then `webdemo` from it: Firefox on
  the Windows PC with Big Buck Bunny next to the WebGL Aquarium, the same page and
  settings as on the Linux servers (`test/demo/media.html`, `user.js`); the captions
  claim no sound, which the Windows shadow server does not send yet.
  `test/windows-host.ps1` sets the runner's screen to 1600 x 900 before any server starts
  (1024 x 768 before; the shadow server shares the screen as it is), closes the "System
  Properties" dialog, serves the page on 127.0.0.1:8000 and puts `webdemo.cmd` where Run
  finds it. `windows-host.yml` hands it the media from `demo.yml`'s cache. The video also
  joins the intro (demo.json's `videos`, address `#windows-host`).
- **freerdp-tk on Windows, a video** (the owner: Windows' own Remote Desktop as the server,
  and the same video and fish as the other demos). `test/client-demo/windows.ps1` on the
  Windows runner: the kit's Windows client unpacked from its zip in a PowerShell window,
  freerdp-tk started from it, a connection to Windows' own Remote Desktop on the same PC
  (127.0.0.2, a session of its own for the test user, whose profile is made first),
  Notepad and then `webdemo` from Win+R (the client holds the keyboard), disconnect,
  freerdp-tk again and the saved connection, its password from Credential Manager.
  `hook/drive.py` keeps its steps; its pointer and keys now go through a small layer,
  xdotool on Linux as before, Windows' SendInput with scan codes on Windows
  (`hook/wininput.py`). ffmpeg records the screen (gdigrab), `winrec.py` the speakers
  (WASAPI loopback; a runner without a sound device gives a silent video), muxed at the
  measured offset. It joins Get a client's freerdp-tk videos (demo.json's `clients`).
- **freerdp-web `20261031.1`**: Get a server shows Windows' own Remote Desktop (nothing to
  install) before the shadow server, and install.json's `av2` (written when the xrdp
  packages have AV2) as an AV2 part with its line.
- **`freerdp` `20261031.3`** (`99a0bd94c`, freerdp-59's): `20261031.1` plus
  tls13-nla-fallback, with the owner's go. Windows Server 2025's own Remote Desktop accepts a TLS
  1.3 handshake, then answers the first CredSSP message with a fatal internal_error alert
  (TLS 1.2 works; run 41176456545's probe). When 1.3 was negotiated, no maximum was set
  and that authenticated alert comes, the client connects once more with TLS 1.2 and says
  so in its log. `/tls:enforce:1.3` still fails, as asked. The Windows run's no-`/tls`
  probe proves it; the demos keep `/tls:enforce:1.2` until it does.
- **`freerdp` `20261031.1`** (`b646cb806`, freerdp-59's pick): `20261030.6` plus one
  commit, update-bitmap-padded-width: a legacy bitmap wider than its rectangle is accepted
  again; only a rectangle wider than its bitmap (memory) is refused. With 20261030.6, every
  client of the kit lost xrdp sessions that use legacy bitmap updates (freerdp-59 found it
  through avm-6e's sway e2e: "Invalid BITMAP_DATA: width=12 != right - left=8", then the
  session dropped). Its proof: xrdp's sway-systemd e2e 57/57 with this client (the
  microphone records again), FreeRDP's new TestUpdateBitmap; here, the login test below.
- **The native login test types, without GFX** (`test/xrdp-session.sh`): freerdp-59 found
  that FreeRDP master 343f23134 (#13884) refuses xrdp's legacy bitmap updates, whose bitmap
  is padded to a multiple of 4 pixels while the rectangle keeps its width, and drops the
  session; the kit's clients since `freerdp` `20261030.6` have it. The tests missed it: with
  GFX nothing is legacy, and the sway login (`/bpp:24`, legacy) never changed the screen. Now
  the Xorg session is joined again with `/bpp:24` and typed in, and so is sway: the client
  must stay connected with no "Invalid BITMAP_DATA". It fails on the 20261030.6 client and is
  meant to pass on the fixed one (freerdp-59's update-bitmap-padded-width).
- **`xrdp` `20261030.1`** (`4986f5c7`, avm-6e's pick of integration-wlup-all): the kit's
  xrdp (release-20261028.1's stack) plus the AV2 encoder (libavm), so the packages are built
  with `--enable-av2`. In avm-6e's runs: make check 295/295, AV2 end to end 17/17 (4:2:0 and
  4:4:4, every frame acknowledged, AV1 and H.264 still for the others), the wlup suites green
  (sway 42/42 and 57/57, GNOME 46/46, KDE 39/39, with FreeRDP 1ba0aa521 as the client). The
  kit's web test logs in a third time with `XRDP_AV2=1`: AV2 first in `gfx.toml` (the release
  notes' line), and xrdp's log must say it started an AV2 session.
- **xrdp packages are built with AV2 when the pinned xrdp has it** (the owner: xrdp with AV2,
  on this machine too): `build/build-xrdp-pkg.sh` builds libavm from `sources.lock`
  (static, the AVM release kit's options, the encoder only) and passes `--enable-av2` when
  xrdp's `configure.ac` offers it (avm-6e's encoder, FreeRDP's FRDP_2 / AV2 codec id), then
  checks configure's summary; `NO_AV2=1` (a release marked `no-av2`) leaves it out.
  Fedora's build image gets `gcc-c++` (libavm's CMake project declares C++). Today's xrdp
  pin has no `--enable-av2`, so its packages are as before until the pin moves. Even then
  AV2 is the server's to turn on, as everywhere: the package's `gfx.toml` keeps
  `order = [ "AV1", "H.264", "RFX" ]`, and `"AV2"` put first there (as its comment says)
  makes xrdp offer it; every FreeRDP client of the kit, the page's included, takes it.
- **The demos' Firefox skips its terms-of-use dialog** (`test/demo/user.js`): newer Firefox,
  the Windows runner's, opened on "Welcome to Firefox" in front of the video and the Aquarium.
- **Windows' own Remote Desktop takes TLS 1.2 from our clients, not 1.3** (run 41176456545:
  the native client's `/auth-only` against Windows Server 2025's own server failed by default
  and with `/tls:enforce:1.3`, and passed with `/tls:enforce:1.2`; the page got "tlsv1 alert
  internal error" from Windows). Until a client release fixes it (freerdp-59 is on it), the
  two demos to it pass `/tls:enforce:1.2` as a user would, in the page's Extra options and in
  freerdp-tk's extra arguments, and their checks ask for a session, not a file: the page's
  data in, freerdp-tk's both visits. Win+D before `webdemo`, so Firefox opens in front of
  Notepad (it opened behind it).
- **FreeRDP Web to Windows' own Remote Desktop, a video** (the owner: "freerdp-tk and
  freerdp-web to the Windows server"). `test/windows-host.ps1` opens Windows Server's own
  Remote Desktop to the test user (Remote Desktop Users, its profile made first), and the
  web client reaches it through a websockify of its own (127.0.0.1:3391 to 127.0.0.2:3389):
  a session of its own, Notepad and `webdemo` from Win+R, its sound through the session
  (the last 30 s' peak reported). `wasm-demo.mjs`: `SERVER=windows-rdp`. It joins the
  Windows section of Get a server and the intro (`#windows-rdp`). Nothing installed on
  Windows: Windows' own server, FreeRDP Web in the browser.
- **`freerdp_host` `20261030.7`** (`f21401f50`, freerdp-59's): the Windows shadow server
  sends sound, what the PC plays (WASAPI loopback of the default playback device, Opus or
  PCM to the client); integration-shadow-win rebuilt on master 2a508c725, where #13931 and
  #13932 are merged. `test/windows-host.ps1` checks the server's word that it captures, and
  that the web client hears the Windows PC (the shadow host video's last 30 s above
  -50 dB); the native client asks for `/sound` too.
- **Sound on the Windows runner: none.** It has no sound card, and none installs unattended:
  the virtual Scream card (github.com/duncanthrax/scream 4.0) waited on Windows' driver prompt
  with devcon and with pnputil, its signer trusted as a publisher and as a root (runs
  41164824167, 41166695002, 41169262905). So `test/windows-host.ps1` checks the shadow
  server's sound only where there is a playback device and says SKIP otherwise, and the shadow
  host video's captions claim sound only then. Windows' own Remote Desktop sessions have their
  own playback device (Remote Audio), so the browser's video to it has sound; the freerdp-tk
  video plays it on the runner, which has nowhere to play it.
- **The Linux freerdp-tk videos play the web video and WebGL too, with sound**: in GNOME a
  terminal, a line, then `webdemo` (Firefox with Big Buck Bunny next to the WebGL
  Aquarium), as the page's demos do. `test/client-demo/run.sh` records the client's sound
  with the display (PulseAudio's null sink monitor; the picture alone if there is none);
  `record-demos.sh` reports its peak.

- **A new product: the Windows host** (the owner: a Windows backend, "go ahead to do them all").
  `freerdp-host-<version>-windows-x86_64.zip`: FreeRDP's shadow server
  (`freerdp-shadow-cli`), `freerdp-shadow-service`, which runs it as SYSTEM on the
  console session, and `winpr-hash`, with a README. It shares a Windows PC's own screen,
  the logon and lock screens, UAC prompts and Ctrl+Alt+Del included, in AV1 (libaom
  3.15.2, a new pin), with Windows-account logins (WinPR on Windows uses Windows' own
  SSPI). Built by `build-windows.sh` with `HOST=1` from a pin of its own,
  **`freerdp_host` `20261030.2`** (`3df368ba5`): our release picked from the fork's
  integration-shadow-win, FreeRDP master 472f1901f plus our pull requests #13931 and
  #13932 (build fixes), #13933 (DXGI capture that follows the secure desktop), #13934
  (the service, Ctrl+Alt+Del) and #13935 (a Unix-socket listener on Windows), and a fix
  found by the web test, added to #13933 and #13934: DXGI reports changes only and the
  Windows subsystem left refresh requests unanswered, so a client of a desktop that did
  not change got a black screen until something moved; the
  clients keep `freerdp` `20261028.1`. `windows-host.yml` builds it and tests it on a
  Windows Server 2025 runner with `test/windows-host.ps1`: a SAM-file login and a Unix
  socket by hand; through the service, SYSTEM on the console session, Windows-account
  logins, the web client through websockify decoding AV1, the native client's AV1
  frames, Ctrl+Alt+Del and the lock screen followed. It also records FreeRDP Web on the
  host (`wasm-demo.mjs`, `SERVER=windows`), which the release adds to `demo.json` as
  `windows`. kit.yml calls it with the run's own clients; the release lists the archive
  and gives `install.json` a `windows` entry (the PowerShell line that installs it).
  Found on the way and filed with the PRs: upstream's default Desktop Sharing capture
  sends no frame on Server 2025; Windows' own sshd (OpenSSH 9.5p2) cannot forward to a
  Unix socket. The experiment's history: branch `win-shadow`.
- **freerdp-web `20261030.4`** (`24892e5`): Get a server shows the Windows host
  (`install.json`'s `windows`, 20261030.3) and its video (`demo.json`'s `windows`).

- **freerdp-web `20261030.2`** (`e78f230`): a new page, **Get a client** (the owner: Get a server
  also held the client and its demo, and Install as app confused): the three ways to connect
  side by side (this browser, the Chrome app, a native client with freerdp-tk and its demo
  videos, moved from Get a server). Get a server keeps the servers; the header's Install as
  app becomes Get a client, and the install page starts with "You probably don't need
  this." `install.json` and `demo.json` are unchanged; comments in `build/site.sh`,
  `test/record-demos.sh`, `demo.yml` and `kit.yml` now name the page that shows them.
- **freerdp-web `20261030.1`** (`f2df14f`): Get a server shows plain `uvx freerdp-tk`.
- **freerdp-tk `0.3.2`** (`2f90588`, on PyPI; 0.3.1 + one fix), the three findings of 10-28
  fixed there (the owner: "fix the three freerdp-tk issues and release"), shipped with the native
  clients:
  - "(auto)" follows `PATH` order: each folder in turn, the names only order the clients
    within one. The release's launcher puts its own `bin/` first, so it takes its own
    `sdl-freerdp`, not Debian's `sdl-freerdp3`. Each program is listed once (0.3.2): on
    merged-/usr systems `/bin` and `/usr/bin` are one folder, and 0.3.1 listed it twice,
    as the release demo's log showed.
  - Started by uvx on a Python without Tk (`$UV` set), freerdp-tk starts again with uv's
    own Python (`uv tool run --from freerdp-tk==<version>`, `UV_PYTHON_PREFERENCE=only-managed`),
    once; elsewhere it says what to install. Plain `uvx freerdp-tk` works on a Debian desktop.
  - Where Tk draws with X core fonts (`::tk::pkgconfig get fontsystem` is `x11`: the Tk of
    python-build-standalone, in uv's Pythons and the kit's releases), `...`, `*` and `->`
    instead of `…`, `•` and `→`, which came out as other characters.
- **The freerdp-tk demos prove the fixes instead of working around them**: Debian's client
  stays installed for the release video, and a check reads that "(auto)" lists the release's
  own client first; the uvx video runs plain `uvx freerdp-tk`, and a check reads that both
  visits ran on uv's own Python (`sys.base_prefix`: under uvx `sys.executable` is the tool
  environment's); both check the ASCII glyphs (`hook/drive.py` logs the Python, the clients
  and the glyphs). The hook loads only where `tkinter` exists, so the first, Tk-less Python
  prints no error into the video's terminal, only freerdp-tk's own line.

## 2026-10-28

- **freerdp-web `20261028.11`** (`3576fe9`): Get a server shows freerdp-tk under the native
  clients, `uvx --managed-python freerdp-tk`, and its two demo videos (demo.json's `clients`).
- **Demo videos of freerdp-tk, the native clients' connection window** (the owner: one OS is
  enough; one for the release, one for uvx): `client-release` and `client-uvx` in
  `test/record-demos.sh`, recorded by `wasm-session.sh`'s new `CLIENT_DEMO` against the
  xrdp-gnome server. Linux only: a computer of its own in a container (`test/client-demo/`:
  Debian 13, Xvfb, Openbox, GNOME Keyring, recorded by ffmpeg) on the server's network, so
  no runner of Windows or macOS has to reach a Linux server or record its screen. The user
  unpacks the kit's Linux client (the kit run's own build) or runs
  `uvx --managed-python freerdp-tk` (with Debian's FreeRDP 3 client, which has no AV1:
  xrdp sends H.264), fills in a connection,
  saves it with its password in the keyring, works in GNOME, disconnects, starts freerdp-tk
  again and double-clicks the saved connection, which logs in with the password from the
  keyring. The pointer and the keys are real X input (xdotool); `hook/drive.py` runs inside
  freerdp-tk's process only to find where Tk drew each field. demo.json lists them under
  `clients`, apart from the splash's `videos`; `build/site.sh` copies them; the page's Get a
  server shows them under the native clients. New in the matrix, so `continue-on-error` like
  KDE's until they have recorded on CI.
- Found while recording: freerdp-tk's "(auto)" client takes the first name of its list found
  anywhere on `PATH` (`sdl-freerdp3` before `sdl-freerdp`), not the first directory on
  `PATH`: on a computer with Debian's `freerdp3-sdl`, the release's freerdp-tk starts Debian's
  client, not the one beside it. The demo takes Debian's away for the release video; the fix
  belongs to freerdp-tk.
- Found too: plain `uvx freerdp-tk` takes the system's Python when there is one, and
  Debian's has no Tk unless `python3-tk` is installed (Openbox alone brings `python3`):
  "No module named 'tkinter'". `--managed-python` makes uv use its own Python, which has Tk;
  the page and the demo say so. And the Tk of python-build-standalone (the clients' bundled
  Python and uv's) is built without Xft: it draws with X's core fonts, where "…" (List…)
  comes out as other glyphs.
- **A run started by hand from main releases like a push** (`kit.yml`, the demo and release
  jobs): a push that only moves the freerdp_web pin builds only the web client (`changes.sh`:
  "web"), so freerdp-web `20261028.10` got no rolling release and the site had nothing new to
  publish; a run by hand builds everything ("all") but skipped the demos and the release. Now
  `gh workflow run kit.yml --ref main` makes the release that publishes a page-only change.
- **freerdp-web `20261028.10`** (`9f3ede1`): English and Simplified Chinese, following the
  browser's language (English the default; the 🌐 Language switch overrides it), and About with
  a row per decoder.
- **The install table's sessions, a line per kind** (the owner: Wayland and Xorg on one line
  confused): "Wayland: GNOME, KDE Plasma, sway; Xorg: the default session" (Debian, Ubuntu) and
  "Wayland: GNOME (the default), KDE Plasma, sway; Xorg: with xorgxrdp, below" (Fedora), in
  the notes and `install.json`; the site's page (freerdp-web `20261028.9`) shows each part on its
  own line. "KDE" is "KDE Plasma"; sway keeps the lowercase its project writes.
- **freerdp-web `20261028.9`** (`20261028.6` to `.8` before it): the slogan "You here, you in
  the cloud: one desktop.", 蛮蛮 and the twins take turns beside the tagline, like a marquee,
  without caption or buttons; each plays to its end and holds 3 s; the mascot videos play for
  everyone. Get a server shows the Wayland and Xorg sessions a line each.
- **Demo titles in one pattern** (the owner): `<server> + <desktop> <Wayland|Xorg>[, <tag>]...`, the
  tags comma-separated (the codec first, only where the server's log names it: xrdp's AV1
  encoder, the two-screen demo's too; then Two monitors; new tags at the end): "xrdp + GNOME
  Wayland, AV1, Two monitors" (was "…, two screens") and
  "upstream xrdp + Xfce Xorg" (was "upstream xrdp + Xfce"); the others already fit.
- **The browser login test reloads a page that is not cross-origin isolated after 15 s**
  (`test/wasm-session.mjs`): served without COOP/COEP, the page is isolated only after
  coi-serviceworker's reload, which a cold Chrome sometimes lost; the screens ladder's rung 1
  then failed before the login began (runs 40717903650 and 40722131197, a different Xorg server
  each time; rung 2 passed against the same server).
- **freerdp-web `20261028.5`** (`1f38b97`; `20261028.4` before it): a second mascot, 蛮蛮, the
  paired bird of the Classic of Mountains and Seas (one wing and one eye each, they fly only
  together), with a Twins / 蛮蛮 switch under the card, and its still picture for reduced
  motion.
- **freerdp-web `20261028.3`** (`fb688e9`): a mascot beside the tagline, entangled twins (you
  here, you in the cloud), a muted 10 s loop (66 KB) made with Google Gemini (Veo); still for
  reduced motion, gone during a session.
- **freerdp-web `20261028.2`** (`cda3ab24`): a "Get a server" page, which shows this
  release's `install.json`, and the toolbar's Info is the session only, with the build's facts
  in a panel of their own, About. Its `kit-release.sh` reads the page commit from the new key
  line (`967423b`).
- **The demo recordings find this commit's pre-releases by their tag**: `test/record-demos.sh`
  looked for "(kit <commit>)" at the end of a title, which the new titles (`e68c530`) no
  longer have, so run 40717903650 recorded nothing and published no rolling release. The tag
  ends with the commit (`<kind>-<YYYYMMDD>.<N>-<commit>`); older releases are still found by
  their title.
- **GNOME's Mutter for Fedora 45, an opt-in** (the owner's go): Fedora's own `mutter-51.0-1.fc45`
  source package (from Koji, pinned by SHA-256; the same files as the signed one on the
  mirrors) with our fix for a Wayland window that lands on the wrong monitor when the monitor
  layout moves its monitor (`patches/mutter/`, GNOME/mutter#5162, merge request !5438),
  rebuilt as `51.0-1.0kit1.fc45` by `build/build-mutter.sh`, which then installs it with
  Fedora's gnome-shell in a fresh container (gnome-shell keeps it and starts). The release
  sorts after Fedora's own and before its next update, which replaces it. CI job `mutter`
  (x86_64 and ARM64) builds it only when its inputs change (about 40 minutes), otherwise takes
  the packages of the `mutter-…` pre-release that has them; the rolling release carries
  them, and its Install xrdp notes and `install.json` offer the command for Fedora 45.
- **`install.json` for the site's "Get a server" page**: the rolling release carries the
  install table as data (`build/xrdp-install-notes.sh --json`: one entry per distribution
  release with its sessions, its command and Fedora's xorgxrdp command, plus the start
  command), with the client archives and their links; `build/site.sh` puts it next to the
  page. Its checksum is in `SHA256SUMS`; it is not attested, being made after the tag. A
  release without it (before today) still makes a site; the page then links to the releases.
- **Release titles end with their tag** (the owner's wish): the rolling release is "RDP All in
  One (browser, clients, server) `<YYYYMMDD>.<N>`", the pre-releases "Web client
  `web-…`", "xrdp packages `xrdp-…`", "pipewire-module-xrdp for Fedora … `pipewire-module-xrdp-…`"
  and "Demo videos `demo-…`". The title was also the key that names a build's inputs and
  keeps a second run of one commit from publishing again; the key is now a line
  `<!-- kit-key: … -->` in the notes, and `build/prerelease-tag.sh` matches either, so
  releases published before keep theirs. freerdp-web's `kit-release.sh` (967423b) reads the
  page commit from the key too. "preview" leaves the rolling release's notes as well.
  `test/publish.sh` 34/34.
- **FreeRDP `release-20261028.1`** (`b53133ba`): integration-latest rebuilt on master
  `670e10b29`. Upstream merged four of our pull requests today, which drop out of the
  integration: the Web Audio microphone (#13811), no connection dialog window (#13860), SDL3
  clipboard events with every field set (#13872) and hotkeys from the key event's own modifiers
  (#13852). Master also brings upstream's hardening (invalid order bounds, messages and
  fastpath input before activation, the brush cache, H.264 reset bounds, smartcard strings)
  and 39 other commits. Still carried: the browser clipboard (#13733), the MessageChannel yield
  (#13864), the page's monitors (#13865) and the physical monitor size (#13805). Tested before
  the pick: Linux and Windows clients built from it, xrdp logins on Fedora 45 (19/19) and
  Debian 13 (12/12), browser logins with Asyncify and JSPI (5/5 each).
- **freerdp-web `20261028.1`** (`cb551db5`): no change to the page itself; its screens tests.
  `test-screens-wlup.mjs` waited for a dark canvas before Separate screens, and GNOME's overview
  right after login is dark too: on a slow server foot opened only after the layout change (12
  of 30 runs with the GNOME server held to one CPU), and the windows-stay check failed for
  another reason than the Mutter race it tests. foot now has a background of its own and the
  test waits for it (9 of 9 in time). Both screens tests closing the second window could hang
  on a `window.close()` that never answers (3 times in 60 runs); they wait 5 s at most. Local
  ladder with them: Xorg (Debian's xrdp and ours) and GNOME passed; KDE runs in CI only (it
  needs `/dev/udmabuf`).
- **`test/wasm-session.sh`**: `EXTRA_RPMS=<dir>` installs more Fedora 45 packages into the
  GNOME image (used to test a patched Mutter), and the image's `pkgs/` is fresh each run: it
  kept every earlier run's packages.

## 2026-10-27

- **The GNOME All screens check is a known failure**: `test/screens.sh` keeps a list of
  known failures (server, check, why). A rung whose only failed checks are known is
  KNOWN, not FAIL, and the `screens` job stays green; any other failure still fails it.
  The one entry: `xrdp-gnome`'s window check, which loses a race in Mutter about half
  the time (the window's pending Wayland move takes the monitor under its old position
  when the layout moves its monitor).
- **Fedora is Wayland first**: Fedora's desktops have no Xorg session any
  more, so its packages list the Wayland sessions first in `xrdp.ini` (GNOME, KDE, sway,
  then Xorg). With no `autorun=`, xrdp starts the first session for a client that sends a
  password, so GNOME is now Fedora's default. Its `xrdp` only *suggests* `xorgxrdp`
  (it recommended it): dnf installs recommended packages, and could take Fedora's own
  xorgxrdp, built for xrdp 0.10. The release notes' Fedora command installs `xrdp` and
  `pipewire-module-xrdp`; xorgxrdp has its own line under the table. Debian and Ubuntu
  are unchanged (Xorg first, xorgxrdp recommended). `test/xrdp-session.sh` checks the
  default per family and picks the Xorg session with `autorun=Xorg`.
- **FreeRDP release-20261027.1** (`1ba0aa521`): integration-latest rebuilt on the same
  master (b2403bb99) with two more of our open pull requests, both for every client:
  hotkeys read the key event's own modifiers (#13852; `SDL_GetModState()` is the state
  after every queued event, so in the browser, where the main loop takes a batch of key
  events between two yields, a quick Right Shift + D was missed and a `d` typed just
  before Shift disconnected the session), and the physical monitor size goes out in
  millimetres (#13805; SDL3 sent pixels, so a 2880-pixel window was announced as a
  2.88 m monitor; it sends 0, "not given", as SDL3 has no physical size). #13733 and
  #13811 were rebased onto that master upstream; their patches did not change. Tested
  before the pick: the web client built from it, a browser login with Asyncify and with
  JSPI (5 of 5 each), the native Linux client built.
- **freerdp-tk 0.3.0**: the connection window keeps passwords in the system's own store
  (Credential Manager, Keychain, Secret Service or KWallet; asks again when the server
  rejects one), runs before/after commands around a session, picks the monitors to use,
  and starts only the FreeRDP 3 SDL client. It needs `keyring`, which the bundled Python
  lacks: `build/launcher.sh` now installs what freerdp-tk's own `uv.lock` (at the pinned
  tag) lists for the target OS, each wheel checked against the lock's SHA-256 by pip
  (`--require-hashes`): keyring and jaraco's helpers everywhere, pywin32-ctypes on
  Windows, SecretStorage with jeepney and cryptography on Linux. Their licences go to
  `licenses/freerdp_tk/needs/`, their versions into the MANIFEST; the build imports
  keyring and its backend's libraries with the bundled Python (Linux, macOS). Without
  them 0.3.0 still runs, but cannot remember a password.
- The upstream check watches SDL's stable line (3.4) for the web client too, as it
  builds 3.4 since 2026-10-25; it still watched 3.2.

- **The kit publishes the site** (the owner's decision; same address,
  congzhangzh.github.io/freerdp-web/). freerdp-web published it, pulling the kit's
  pre-releases back (its client, `web-*`, and the demo set, `demo-*`), with the videos'
  addresses in its own `media.json` at the tag being published: a cycle, which every
  renamed demo video had to cross twice. Now one direction: freerdp-web holds the page's
  source and tags, the kit pins a tag, builds, tests, records, and publishes. The new
  `site` workflow (by hand, never on its own) takes one kit release (default the latest):
  `build/site.sh` assembles its web client and page, its demos with their addresses
  (`build/site-anchors.json`, moved here from `media.json`; an unknown video stops it) and
  `RELEASE`; then freerdp-web's page test (`test-page.mjs` at the page's commit) and a
  browser login from exactly those files (Asyncify, JSPI) to the release's xrdp; with
  **publish**, a commit to freerdp-web's branch `gh-pages` (a deploy key for that
  repository, secret `FREERDP_WEB_PAGES_KEY`), which its Pages serve, then a login from the
  live site. Locally, from release `20261027.2`: the site assembled (5 videos), the page
  test passed, the login from its files 5 of 5.

- **The demo videos lose "preview" too** (the owner's decision): `xrdp-gnome`,
  `xrdp-gnome-screens` and `xrdp-kde` (the kit's xrdp), formerly `xrdp-preview-*`;
  `xrdp-original-xfce` and `grd-gnome` keep theirs. freerdp-web's `media.json` knows
  both names (the old ones stay as aliases), so its splash finds every demo set.

- **One xrdp: ours, with Xorg and Wayland sessions, in the rolling release** (the owner's
  decision). The kit built two xrdp lines: xrdp's release 0.10.6.1 (Xorg only, no
  `libwlup.so`), which the rolling release carried, and our release as a preview, in
  pre-releases only, without PipeWire's xrdp module. So "Latest" installed on Fedora
  offered no Wayland session ("Unrecognised session code 31" for `[GNOME]`), and GNOME
  with sound took two releases. Now:
  - one `xrdp` pin, our fork's `release-20261027.1` (`8ef7574a`), and `xorgxrdp` its
    development commit (`20261018.1`); `xrdp_preview`, `xorgxrdp_preview`, xrdp 0.10.6.1,
    xorgxrdp 0.10.5 and their signatures (`signed.lock`, `keys/`) go;
  - the rolling release carries these packages, with `pipewire-module-xrdp` for Fedora,
    and a table to install them, release by release, with direct links
    (`build/xrdp-install-notes.sh`);
  - no "preview" in new names: the pre-release is `xrdp-<YYYYMMDD>.<N>-<kit commit>`,
    the version `0.10.80+<pin's version>.<commit>` (`0.10.80+20261027.1.8ef7574a`), which
    sorts after the earlier preview packages (`~preview`) and upgrades them; old
    `xrdp-preview-*` pre-releases keep their names; `build-xrdp.sh`, `check-deps.sh`
    and `test/xrdp-session.sh` have no `--preview` any more;
  - KDE Plasma too: the KWin backend is built and `[KDE]` (code 32) is on the login
    screen where the release's plasma-wayland-protocols has the output device registry
    (1.21 and newer): Debian testing, Ubuntu 26.10, Fedora 43 to 45. Debian 13 (1.17),
    Ubuntu 26.04 (1.20) and 24.04 (1.10) are marked `no-kde`;
  - the releases are the preview's (`distros.list`, with its marks): Debian 12 is no
    longer built, since GNOME's backend needs GNOME 46 or newer;
  - the ladder's and the demo's "original" is xrdp's upstream release as Debian 13
    ships it (`wasm-session.sh` with the packages dir `debian`); the ladder's servers
    are `xrdp-original-xorg`, `xrdp-xorg`, `xrdp-gnome`, `xrdp-kde`; the demo videos keep
    their names (`xrdp-preview-*`), which freerdp-web's `media.json` links.
  Locally: `build-xrdp.sh` and `test/xrdp-session.sh` on
  fedora:45 (18 of 18: Xorg, sway, the login screen lists GNOME and KDE after Xorg,
  PipeWire's module) and debian:testing (17 of 17); browser logins
  (`wasm-session.sh`) to GNOME from those Fedora 45 packages, to KDE compiled from the
  pin (root podman), and to Debian 13's own xrdp (0.10.1), 5 of 5 each; the All screens
  rung against Debian's xrdp, 19 and 18 checks; `test/publish.sh` 31 of 31,
  `test/overrides.sh` 31 of 31; the install table from placeholder files for every
  release.

- **xrdp preview: the Wayland sessions are on the login screen.** The preview packages
  (rpm and deb) list `[GNOME]` (code 31, backend `mutter`) when the GNOME backend was
  built, and `[Wayland]` (sway, code 30) unless the release is marked `no-sway`; xrdp's
  own `xrdp.ini` only has them commented out, so after installing a package the login
  screen offered Xorg and Xvnc only, and a Wayland session took an edit by hand. They come
  after `[Xorg]`, which stays the default: with no `autorun=`, xrdp starts the first
  session for a client that sends a password. `build-xrdp.sh` passes the `no-sway` mark
  to the build as `NO_SWAY`. The tests add the sections only when an older package lacks
  them, and `xrdp-session.sh --preview` checks that the package lists sway.
- **freerdp-web `20261027.2`** (`77fc7eb3`): a logoff is the end of the session, not a lost
  connection. xrdp's development branch (the preview's base) ends a session the server
  ends as Windows does, with Set Error Info `ERRINFO_LOGOFF_BY_USER` and the Disconnect
  Provider Ultimatum, and FreeRDP's SDL3 client then exits with its code 2, `LOGOFF`
  (`client/SDL/SDL3/sdl_utils.hpp`); the page took every exit for a lost connection and
  reconnected, starting a new session. It now maps the client's codes: logoff, idle and
  logon timeouts, a connection replaced or denied, missing privileges, licensing and the
  like end the session ("The session ended: logged off."), with Reconnect offered; only a
  lost connection retries on its own. xrdp 0.10.6.1 sends no error info, so its client never
  exits and the page's own watchdog ended the session there. On the kit's servers (page as
  `bb26d25`; the tag adds only the version and release notes): reconnect 11 of 11 on the
  preview ("The session ended: logged off.") and on 0.10.6.1; capture 15 of 15 on the
  preview; All screens on Xorg green.
- **freerdp-web `20261027.1`** (`f18a3428`): a session the server ends (a log out) now ends in
  the page too, with the end bar, and Reconnect logs in again (the browser's FreeRDP never
  exits after a clean end, so the page waited for it); the mouse and the keys are released
  by themselves when the session is over; Info names each codec with its colour and says
  whether the browser decodes it in hardware. Its tests: All screens on KWin 6.8 (outputs
  kscreen-doctor lists without `enabled`), a retry while the X session's authority is not
  ready, and the client's log when a logoff shows no end bar. On the kit's servers, page as
  `7a30440` (the tag only adds the version and release notes): capture 15 of 15 on xrdp
  0.10.6.1 and on the preview; reconnect 11 of 11 on 0.10.6.1, 10 of 11 on the preview (a
  server logoff reached the page as a lost connection; first put down here as xrdp's
  side, it was the page's: see `20261027.2`);
  All screens on Xorg and KDE green, GNOME as before (a Mutter race).
- **xrdp preview `release-20261027.1`** (`8ef7574a`): `release-20261026.4` plus KDE's
  multi-monitor layout on KWin 6.8: xrdp bound `kde_output_management_v2` version 18, and
  KWin 6.8 takes custom modes only from version 22, so it refused every resize ("too old
  kde-output-management-v2 protocol versions"); after a Reconnect the output stayed as wide
  as the whole desktop. xrdp now binds the newest version both sides know. The kit's KDE
  server (Arch, KWin 6.8.1): freerdp-web's test-screens-wlup 5 of 5 (0 refusals, against 3
  and a 1280-wide output with `.4`). Also: the fork's wlup end-to-end CI runs again (the
  backpressure suite never built the client image its GNOME image needs), an end-to-end
  check that GNOME's primary is the client's and is Meta-0, and two lines astyle wanted.
  On that commit the fork's CI passed build-and-test and the wlup suites: sway 42 of 42
  and 57 of 57, GNOME 46 of 46, backpressure on Xorg, sway and GNOME; its runner has no
  vgem, so xrdp's own KDE suite was skipped there (KDE: the kit's test above).
- **FreeRDP `release-20261026.4`** (`c12c6df85`): `release-20261026.3` plus our pull request
  #13872, for every client: the SDL3 client's clipboard events start from `{}` and set
  every field. A brace initializer only set the event union's first member, so the event
  for a new server format list carried `num_mime_types` from the stack; a negative value
  aborted the client on the server's next copy (7 of 10 runs of a gcc 16 Debug build
  against xrdp), and 1 would have read a stray pointer. The kit's optimised build happened
  not to abort before the change either. Locally, from the rebuilt tree (`SRC_freerdp`):
  `xrdp-session.sh debian:13` 8 of 8, `wasm-session.sh` 5 of 5 on Asyncify and on JSPI;
  the clipboard against xrdp, the same as with `release-20261026.3`: native server → local
  text 6 of 6, local → server 3 of 3, freerdp-web's `test-clip.mjs` (text and images both
  ways) 2 of 2.

## 2026-10-26

**Several monitors: tests as a ladder, and a demo**

- **`test/screens.sh`, the multi-monitor ladder** (CI job `screens`): for each server, rung 1
  is the one-monitor browser login (`wasm-session.sh`, unchanged); on a fresh server of the
  same kind, the rung above it runs freerdp-web's own All screens tests
  (`SCREENS=<tests> wasm-session.sh`, the pinned page's `test-screens*.mjs`, which wasm-build
  now hands on in `dist/wasm/tests/`). Rung 2, Xorg: `xrdp-original-xorg` (xrdp's release)
  and `xrdp-preview-xorg`, a monitor per screen and one wide desktop. Rung 3, Wayland
  through the preview's wlup: `xrdp-preview-gnome`, `xrdp-preview-kde`, a desktop monitor
  per screen with this window's the primary, its windows kept there. The summary says
  whether a failure is basic (rung 1 fails already) or one of several monitors only.
  Nothing waits for the job: a red rung shows, the products are published all the same.
  Local run with freerdp-web 20261026.6's tests, client web-20261026.9 (FreeRDP
  release-20261026.3), xrdp preview 6b3df599: xrdp 0.10.6.1 rung 1 5/0, separate 19/0
  (one NOTE: its Reconnect keeps one monitor, fixed in devel 5376e6de), span 18/0;
  the preview with Xorg 5/0, 20/0, 18/0; GNOME 5/0, 5/0. KDE runs in CI only (here
  `/dev/udmabuf` is not open to the user). The GNOME and KDE images carry foot, the
  terminal the wlup test opens.
- **Demo `xrdp-preview-gnome-screens`**: All screens on two screens side by side
  (`test/wasm-demo-screens.mjs`, `DEMO_SCREENS=1`): the page on the left of two 960 × 1080
  screens, Separate screens, the terminal staying on GNOME's primary, Super+Shift+Right
  moving it to the other screen, the overview over both, one screen again. Both windows
  are recorded by Chrome's screencast and composed by ffmpeg; a pixel that changes ten
  times a second keeps each window sending frames (a screencast sends one only when the
  window is composited, so a still window held a frame from the middle of an animation).
  The second window is not clicked to fill its screen: headless Chrome gives that full
  screen at the origin of its emulated screens.
- **Demo names say which xrdp**: `xrdp-original-xfce` (xrdp's release),
  `xrdp-preview-gnome`, `xrdp-preview-kde` (the preview), `grd-gnome`
  (gnome-remote-desktop), instead of `demo-<server>`; freerdp-web 20261026.6's
  `media.json` maps them to the same lasting addresses.
- **freerdp-web `20261026.6`** (`95c836b4`): the page of `.5`, with the All screens tests
  the kit runs (`ENGINE` for podman, `PASSWORD`, a short temporary profile, a white xterm,
  xrdp 0.10.6's Reconnect as a NOTE, a wait for the terminal before Separate screens)
  and the new demo names.

**Releases: rolling, by date**

- **xrdp preview `release-20261026.4`** (`6b3df599`): `release-20261026.3` plus: a session's
  windows stay on the client's primary screen when the client goes from one monitor to
  several (freerdp-web's All screens). The output that held them used to go to the leftmost
  screen, so every window moved to the other screen, also at each reconnect; GNOME and KDE.
  freerdp-web's test-screens-wlup checks it (fails with `.3` on both desktops, passes 5 of 5
  with `.4`). Every wlup suite passed on that commit, all four together: sway 42 of 42 and
  57 of 57, GNOME 44 of 44, KDE 39 of 39.
- **xrdp preview `release-20261026.3`** (`5f77b058`): `release-20261026.2` plus two fixes found
  on a real pair of screens (2560x1440 and 1706x1067, AV1): GNOME took no layout with a
  pixel's gap between monitors ("Logical monitors not adjacent"), so the client's primary
  was lost; gaps and overlaps of up to 4 pixels are now closed. And `max_fps` (xrdp.ini,
  the GNOME or KDE session): without a GPU GNOME composites in software, and two monitors
  under a scrolling load took gnome-shell to 134 % of a CPU at the default 60 frames a
  second, 91 % at 30. Every wlup suite passed on that commit, one at a time: sway 42 of
  42 and 57 of 57, GNOME 44 of 44, KDE 39 of 39.
- **xrdp preview `release-20261026.2`** (`a1c78563`): `release-20261026.1` plus the same for
  KDE Plasma (wlup's KWin backend): the output that is cast for the first monitor, a KWin
  virtual output for each other one, at the client's positions with its primary monitor
  first (Plasma's panel). Every wlup suite passed on that commit, all four together: sway
  42 of 42 and 57 of 57, GNOME 44 of 44, KDE 39 of 39 (with its new two-monitor checks); and
  freerdp-web's test-screens-wlup 4 of 4 on GNOME and on KDE, the mid-session layout of All
  screens -> Separate screens. (Pinned by 77f18a7; this entry came one commit late.)
- **xrdp preview `release-20261026.1`** (`816daad4`), picked from integration-wlup-all on
  the fork: GNOME sessions (wlup's Mutter backend) get a virtual monitor per RDP monitor
  instead of one as wide as all of them, with the client's primary monitor as GNOME's (the
  top bar), also when the client changes its layout mid-session (freerdp-web's All screens
  -> Separate screens). The chansrv Opus parts now sit on a newer xrdp devel, which brings 3
  of its commits (#3927). Every wlup suite passed on that commit: sway 42 of 42 and 57 of 57,
  KDE 35 of 35, GNOME 44 of 44 (with its new two-monitor checks; run alone after a run of
  all four together lost GNOME's first login to load), and freerdp-web's
  test-screens-gnome, which fails without the change.
- Web client: the freerdp-web page 20261026.5 (`5788b71`): under capture (Pointer Lock) the
  remote pointer now shows on every screen of All screens, not only in the page's window.
  The client is unchanged (FreeRDP `release-20261026.3`).
- **FreeRDP `release-20261026.3`** (`cef3ddb47`): `release-20261026.2` plus our pull request
  #13860: no connection dialog window in a browser. Its SDL window took the session's one
  canvas, so after FreeRDP's auto-reconnect the canvas was 0 x 0 (no picture) and no window
  had the keyboard focus (no keys; the mouse still worked). freerdp-web's suite passed 22 of
  22 with it, and its new checks (the canvas and the keys after a reconnect) fail with
  `release-20261026.2`.
- Web client: the freerdp-web page 20261026.4 (`0c27b25`): that client, and All screens ▾
  asking for the mode.
- **FreeRDP `release-20261026.2`** (`dbba4a4ce`): `release-20261026.1` plus our pull request
  #13865: in a browser the page may split the client's one canvas into monitors
  (`Module.freerdpMonitors`), and the display layout then carries a monitor per screen, also
  at the first activation after a connect or reconnect. Emscripten only. freerdp-web's suite
  passed 22 of 22 with it, test-screens 5 of 5 in both of its modes (the session's RandR
  monitors: two 640x480 or one 1280x480).
- Web client: the freerdp-web page 20261026.3 (`bf7d6fd`): All screens as separate monitors
  (the default) or one wide desktop.
- **FreeRDP `release-20261026.1`** (`0cae530ae`): `release-20261025.1` plus our pull request
  #13864, the MessageChannel yield: `pollset_poll`'s yield waits on a MessageChannel task
  instead of `emscripten_sleep(0)`, whose `setTimeout(0)` the browser clamps to 4 ms. Emscripten
  only (native clients compile the same code as before). Forced on every empty poll, an
  xterm scrolling random text received 53–57 kB/s with `setTimeout` and 1913–2291 kB/s with
  the MessageChannel, JSPI and Asyncify alike; as shipped the yield does not fire in our
  pthread client, so sessions measure the same. freerdp-web's suite passed 22 of 22 (11
  tests, both engines) with this client. pins.notes watches #13864 too.
- Web client: the freerdp-web page 20261026.2 (`0b12d92`), the release that names this client.
- Web client: the freerdp-web page 20261026.1 (`b6fce61`): **All screens**, the remote
  desktop spread over every screen through the Window Management API (one large monitor for
  the server), and the JSPI measurements in its README and notes. Same client pins.

## 2026-10-25

**Releases: rolling, by date**

- **A new freerdp-web release costs one web build, not the whole kit**: a push that only
  moves the `freerdp_web` pin ran all 52 jobs (native clients on six platforms, xrdp on
  every distribution, demos, the rolling release), about 30 minutes, although only the web
  client reads the page. `build/changes.sh` now compares the push with its base (comments,
  docs and the pins tables aside): only the pin changed → scope `web`, and only `wasm-build`
  and `wasm` run, the login test taking its xrdp packages from the newest `web-*`
  pre-release. Anything else, a pull request and a run by hand → `all`, as before.
  `test/changes.sh` checks it on a throwaway repository (8 cases).
- Web client: the freerdp-web page 20261025.2 (`c1982be`). The page's code is the same
  as 20261025.1's; the release is the first one published the new way (its tag publishes
  nothing; the site goes out by hand with this kit's client of that page, after a login
  from the files going live).
- **FreeRDP `release-20261025.1`** (`d708a57aa`), the first release picked
  under the fork's new branch rule: integration-latest rebuilt on FreeRDP
  master `b2403bb99` (2026-10-23, 96 commits past the 20261021.1 base),
  tested, then picked as `release-<YYYYMMDD>.<N>`. Four of the pull
  requests the preview carried are in master now (sound #13732, H.264
  through WebCodecs #13812, #13838, #13839), so it carries two: the browser
  clipboard (#13733) and the Web Audio microphone (#13811). Older picks keep
  their `wasm-preview-…` names. Locally, every client built from it: web
  (Asyncify and JSPI, each logged in to xrdp: 5 of 5), Linux (stable xrdp
  debian:13: 8 of 8; the xrdp preview on debian:testing: 12 of 12),
  Windows x86_64 (check-windows ok).
- **Every client builds our FreeRDP preview** (`freerdp` 20261021.1,
  `79f10e8ae`, fork branch `wasm-preview-20261021.1-79f10e8`): the Linux,
  Windows and macOS clients leave FreeRDP 3.32.2 for the commit the web
  client already built, FreeRDP master 29cb8ef1b plus four open pull
  requests whose code compiles under Emscripten only. The release follows
  our own preview, not FreeRDP's release schedule. What the native clients
  gain: the Opus microphone fix (#13810). 3.32.2 handed `opus_encode()`
  whatever the capture device delivered, and Opus takes whole packets only
  (2.5 to 60 ms), so audin dropped the connection with
  `ERROR_INTERNAL_ERROR` once a server picked Opus for the microphone (the
  xrdp preview with `MicrophoneOpus=true`). One pin, `freerdp`, for all four
  clients: `freerdp_preview` goes, `SRC_freerdp` now overrides the web
  build too, and `check-upstream.sh` no longer compares FreeRDP with its
  releases. Archives are named `sdl3-freerdp-20261021.1-<os>-<arch>`.
- Web client: the freerdp-web page 20261025.1 (`1167155`), which loads the
  JSPI build where `WebAssembly.Suspending` exists and sends pointer events
  under Capture, so the pointer moves with SDL 3.4.
- **Web client, two builds**: the same objects linked twice, with Asyncify
  (`web/`, 10.6 MB, every browser with WebAssembly) and with JSPI
  (`web/jspi/`, 6.9 MB, Chrome 137+: the browser suspends the code, so
  nothing is rewritten for it). Both are link options, so the second link
  compiles nothing. freerdp-web's page picks one (`web/engine.js`, from its
  release after 20261024.1); CI logs in with each (`WASM_ENGINE=jspi
  test/wasm-session.sh`, output in `dist/test/wasm-jspi/`).
- Web client: SDL `3.4.18+timer` (`1d615c14f`, fork branch
  `emscripten-timer-3.4`), upstream's newest release plus the timer fix
  (the same change as on 3.2.30); 3.4.18 has the `/tmp/filedrop` guard
  already, so that backport goes. SDL 3.4 reads the mouse from pointer
  events, and the page under Capture sent only mouse events: Capture needs
  the freerdp-web release after 20261024.1 (its pointer-event fix), which
  the kit pins next. Until then this web client's pointer does not move
  under Capture.
- LibreSSL 4.4.0 (Windows and web clients; issue #12): it removes the weak
  `emSign ECC Root CA - G3` from its `cert.pem`, fixes the build with
  llvm-mingw's own `endian.h`, and fixes Windows' `poll()`, `connect()` and
  `struct timeval` (DTLS timeouts). Hash from OpenBSD's `SHA256`, the same
  as the GitHub release asset's. FreeRDP's `scripts/mingw.sh` still pins
  4.3.3, so the kit no longer follows it here.
- **The GNOME demo records again** (failed since 9e3f5e3): unloading
  AppArmor took docker's `docker-default` profile with it, and dockerd loads
  it only when it starts, so runc refused the RUN steps of the GNOME
  image's build (`apt-get … exit code: 1`, no apt output). The demo job
  restarts docker after the teardown.

- **Every release carries its demo videos**: the kit's run records them
  (`demo.yml`, now a workflow the kit calls) once its web client and xrdp
  preview are published, and the release waits for them. The `demo-*`
  pre-release stays, for freerdp-web's splash. A recording that fails now
  stops the release.
- **Demos record again** (broken since 2026-10-24): every login to the
  Fedora servers was refused by sshd's PAM account check ("could not obtain
  user info" from `unix_chkpwd`). The runner's AppArmor profile
  `unix-chkpwd` attaches by path to that program inside the containers too,
  and denies the `CAP_DAC_OVERRIDE` Fedora's setuid `unix_chkpwd` needs for
  its mode-0000 `/etc/shadow`. Found with a throwaway workflow: a minimal
  Fedora 45 + sshd server failed the same way on the runner (root and
  rootless podman alike) and logged in on another host; `strace` showed the
  helper's `/etc/shadow` open failing with `EACCES`, and the kernel logged
  the denial. The demo jobs now unload AppArmor on their throwaway runner,
  and the server log shows the account as each side sees it.
- **macOS client**, arm64 and x86_64 (`build-macos.sh`), with freerdp-tk
  and a standalone CPython 3.13.17 per architecture, like Linux and Windows:
  built natively with Apple clang for macOS 12 and newer, every library
  static, only macOS's own libraries and frameworks linked
  (`build/check-macos.sh`), ad-hoc signed. CI builds arm64 on `macos-15` and
  x86_64 on `macos-15-intel`; the release waits for both. Two fixes the
  build needed: FreeType 2.15 found macOS 26's HVF library, which has no
  plain arm64 slice, and the static link failed (`FT_DISABLE_HVF=ON`); and
  macOS's own `sha256sum -c` accepts a malformed line, so the hash checks
  use `shasum`. Not notarized: a browser download needs
  `xattr -dr com.apple.quarantine` once.
- Every push to main that changes a build and passes every test publishes
  the release `<YYYYMMDD>.<N>`, made GitHub's latest: the Linux and
  Windows clients, the xrdp packages and the web client, with
  `SHA256SUMS` and build provenance. The never-used `v<YYYY>.<MM>.<N>` tag
  release is gone: the kit is rolling, and the date is the version. Until
  now the native clients were only CI artifacts; this makes them a download.
- The clients come ready to use: with freerdp-tk 0.1.1 (a Tkinter window
  to save and open connections, pinned by its release's commit) and a
  standalone CPython 3.13.17 with Tk (python-build-standalone 20261021,
  pinned per platform by GitHub's digest), started by `freerdp-tk`
  (Windows: `freerdp-tk.cmd`), which puts the archive's own `sdl-freerdp`
  first. No Python or Tk needed on the machine. The smoke test loads the
  bundled Python, Tk and freerdp-tk on every distribution it runs on.
- No prefix on any release tag, ours included: freerdp-web and freerdp-tk
  tag their next releases `<YYYYMMDD>.<N>` / `0.2.0`, not `v…`.
  `check-release-pins.sh` takes the bare tag or the older `v` one, and
  checks freerdp-tk's pin too; `check-upstream.sh` watches both repos
  either way.
- xrdp preview 20261025.1 (`94f7cf46`): the previous one plus a fix that
  builds it on ARM64. xrdp's development branch builds with `-Werror`, and
  `libxrdp/xrdp_caps.c:655` (from 2014) tested `jpeg_prop[0] < 0` on a
  `char`, which is unsigned on ARM64 (`-Wtype-limits`); it now compares the
  byte as unsigned (fork branch `caps-jpeg-quality-unsigned`, on devel, for
  upstream). Checked on x86_64 with `-funsigned-char`: the old commit fails
  with exactly the ARM64 error, the new one builds. The stable xrdp 0.10.6.1
  never had the problem (a release builds without `-Werror`).
- xrdp packages and the xrdp preview for ARM64 too (`ubuntu-24.04-arm`
  runners, each logged in to with the ARM64 client); the x86_64 artifacts
  keep their names.
- Web client: SDL `3.2.30+timer+filedrop` (`3beaaf641`, fork branch
  `emscripten-timer-threads-filedrop`), the previous pin plus upstream's
  267e681a0 backported: SDL's Emscripten windows run
  `FS.mkdir("/tmp/filedrop")`, which threw `EEXIST` when a window was made
  while another was open. At a network drop FreeRDP's retry dialog made
  one: the exception unwound the main thread while it held the dialog's
  mutex, the Asyncify client then exited (the page's retry brought the
  session back by luck), and a JSPI build hung for good. With the guard,
  freerdp-web's `test-reconnect.mjs` on a JSPI build passes 3 of 3 (0 of 4
  before); the session comes back through FreeRDP's own retry, in the same
  client. SDL 3.4 has the guard but was not taken: with it, the remote
  pointer stopped following relative motion under pointer capture
  (`test-capture.mjs`, both engines).

**Docs and releases**

- Our changes upstream: every `change` line in `pins.notes` names the pull
  requests and issues that carry it upstream (the README's tables link
  them). `check-upstream.sh` reports their state, and the daily `upstream`
  job opens an issue once all of a pin's are merged or fixed, so the pin
  goes back to an upstream release. On 2026-10-25: FreeRDP #13732 and
  #13812 are merged, #13733 and #13811 open; SDL #16587 open; the seven xrdp
  pull requests of the preview open.
- A change to the notes, the tables or their scripts alone builds nothing
  and makes no pre-release: the `pins` workflow checks it instead.

## 2026-10-24

**Web client**

- **SDL for the Emscripten build: 3.2.30 plus a fix of its timers**
  (`sdl3_wasm 3.2.30+timer`, a commit on a fork branch). With threads,
  SDL 3.2.30 uses the Emscripten timer code, which was written for a single
  thread: a JavaScript timeout belongs to the thread that set it, so a
  timer removed from another thread stayed armed and then called through
  its freed entry ("table index is out of bounds" in
  `SDL_Emscripten_TimerHelper`). FreeRDP's client removes and adds its
  display timer from both its RDP thread and the main thread, so about one
  first session in three threw the error. The fix keeps the timer list and
  every timeout on the main runtime thread (`emscripten_proxy_sync` from
  other threads), looks the timer up again after its callback, and clears
  pending timeouts on quit. Tested by a first login repeated against both
  builds (unpatched 9 of 28 sessions with the error, patched 0 of 16),
  freerdp-web's reconnect test (18 of 18 checks, clients quitting and
  starting again), and a `-Werror` compile with and without threads. The
  pin goes back to a plain SDL release once upstream has the fix.
- Linked with `-sMODULARIZE=1 -sEXPORT_NAME=createFreeRDP`: every
  connection gets a new runtime, so freerdp-web reconnects in the same page.
- freerdp-web 20261024.1: several passkeys and a recovery code for one
  vault; reconnect without a passkey prompt or a typed password.

**Docs and releases**

- The pins at a glance: `pins.notes` says what each product is built from
  and how it is tested, and for every pin that is not a plain upstream
  release, its base, what it changes and how that is tested.
  `build/pins-table.sh` joins it with `sources.lock` into the README's
  tables (CI fails when they are stale or the two files disagree), and
  `build/release-notes.sh` puts them in the notes of every release.
- This changelog.

## 2026-10-21

**Upstream updates**: SDL 3.2.30 for the web client, freetype 2.15.0,
Opus 1.6.1, llvm-mingw 20261020.

**Web client**: FreeRDP preview 20261021.1 (master of 2026-10-21 plus the
four Emscripten pull requests; AV1 #13731 and the Opus microphone fix #13810
are in master now). freerdp-web is taken by its releases only (20261021.1,
20261021.2). Pre-releases are named by date: `web-<YYYYMMDD>.<N>-<kit commit>`.

**xrdp preview**: 20261021.1 (`bfba3d7f`); AV1 is offered first
(`gfx.toml`: AV1, H.264, RFX).

**xrdp packages**: Fedora ships PipeWire's xrdp module (pipewire-module-xrdp
0.2), as its own pre-release, published only when its inputs change.

**Demos**: GNOME 51 and KDE Plasma on Wayland through the xrdp preview, in
AV1, recorded in CI as `demo-*` pre-releases, with the sound at the time it
was played. Getting systemd containers to run on GitHub's runners took the
seccomp, AppArmor and user-namespace changes in `wasm-session.sh` and the
demo workflow.

**Build and CI**: the Linux ccache keyed by architecture, not runner name;
three tries at the Linux client image's packages.

**Licence**: Apache-2.0, with a NOTICE.

## 2026-10-20

- Builder images (the tools installed once per image), ccache and local
  sources for Windows and xrdp too; local sources with submodules, and LTO
  back on.
- Release policy: frozen releases (one name per build, published once,
  never replaced) and a two-week limit on pending upstream updates.
- Web client: FreeRDP preview 20261020.1 (microphone and H.264);
  freerdp-web 0.4.12.

## 2026-10-19

- Web client: Emscripten 6.0.12, as FreeRDP's own CI (#13728); dependency
  stamps name the compiler, so a new one rebuilds everything.
- Quick rebuilds: ccache, and local source checkouts for the development
  loop (`SRC_<name>=<dir>`, `sources.local`).
- xrdp preview: a `no-av1` mark for releases without libaom 3.0.
- Release checksums under the names the assets are downloaded as.
- freerdp-web 0.4.6 and 0.4.7 (`/scale-desktop` for high-DPI screens).

## 2026-10-18

- xrdp preview: xrdp's development commit with Wayland sessions and AV1,
  built and tested in CI (an Xorg and a Wayland login), published as
  `xrdp-preview-*`.
- Web client: FreeRDP preview `fdf8d54` (master plus the four Emscripten
  pull requests); the page moves to freerdp-web's own site, which takes the
  tested client from the kit's `web-*` pre-release.
- `check-upstream.sh` and a daily job that opens one issue per upstream
  update.
- docs/RELEASE.md: channels, inputs, gates, flow.

## 2026-10-17

- Windows client: FreeRDP's SDL3 client cross-compiled with llvm-mingw.
- Web client preview: FreeRDP in the browser, tested by a browser login.
- Every download and hash check stops the build on failure; git fetches
  are retried.

## 2026-10-16

- The portable SDL3 FreeRDP client for Linux, built from pinned sources,
  runs on glibc 2.34 and newer.
- xrdp and xorgxrdp packages for Debian, Ubuntu and Fedora, each tested by
  an RDP login in a fresh container of its release.
