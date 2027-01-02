# Installer à la main, et tous les détails

[English](install.md) · [日本語](install.ja.md) · **Français** · [中文](install.zh.md)

**La plupart des gens n'ont pas besoin de cette page.** `uvx rdp-kit-server@latest install` et `uvx rdp-kit-client@latest` apportent les bons fichiers et règlent tout ; [le manuel](https://congzhangzh.github.io/freerdp-web/manual.html) les explique. Cette page sert à un ordinateur sans Internet, à qui veut les fichiers eux-mêmes, et à qui veut savoir exactement ce qui est installé.

<a id="what-runs-where"></a>
## Ce qui fonctionne, et où

| Système | S'y connecter (serveur) | Bureaux montrés par le serveur | Se connecter depuis lui (application) | État |
|---|---|---|---|---|
| **Linux**, x86_64 et ARM64, glibc 2.34 ou plus récente | ✅ `uvx rdp-kit-server` | Wayland : GNOME 45, KDE Plasma (KWin 6.8), sway 1.12 ou plus récents, et notre propre [Soul](https://congzhangzh.github.io/freerdp-web/soul.html). X11 : tous les bureaux | ✅ `uvx rdp-kit-client` | dans chaque version ; x86_64 doit réussir tous les tests |
| **Windows** 10, 11 et Server, x86_64 et ARM64 | ✅ `uvx rdp-kit-server` | celui de l'ordinateur, l'écran de connexion aussi | ✅ `uvx rdp-kit-client` | dans chaque version ; testé sur Server 2025 et Windows 11 sur ARM |
| **Mac**, puce Apple | ✅ macOS 13 ou plus récent | celui de l'ordinateur, la fenêtre de connexion aussi | ✅ macOS 12 ou plus récent | publié quand une machine Mac est libre ; sinon les derniers fichiers restent |
| **GNU/Hurd**, Debian, amd64 | ✅ le serveur shadow, par les étapes [ci-dessous](#on-the-hurd) ; gestionnaire de sessions : pas encore | [Soul](https://congzhangzh.github.io/freerdp-web/soul.html), un utilisateur et un bureau | pas essayé | expérimental : à compiler depuis les sources, pas dans les fichiers publiés |
| **iPhone, iPad** | – | – | 🧪 application à compiler vous-même depuis notre FreeRDP | pas dans l'App Store |
| **Un navigateur** | – | – | ✅ [la page web](https://congzhangzh.github.io/freerdp-web/), rien à installer | testé avec Chrome ; [ce qui manque aux autres](https://github.com/congzhangzh/freerdp-web/blob/main/docs/browsers.md) (en anglais) |

<a id="on-the-hurd"></a>
**Sur le Hurd, étape par étape.** Le serveur et Soul y fonctionnent ; on les compile une fois depuis les sources.

1. Démarrez une machine Hurd : [quatre façons](https://github.com/congzhangzh/soul-os/blob/main/hurd/start/README.md), une commande chacune.
2. Compilez-y Wayland, wlroots, GTK et Soul Desktop : [la liste](https://github.com/congzhangzh/soul-os/blob/main/hurd/README.md).
3. Compilez notre serveur : notre FreeRDP `release-20270101.6`, celui essayé là-bas, avec les deux [correctifs](https://github.com/congzhangzh/soul-os/tree/main/hurd/patches) `freerdp-…`, puis [`rdp/build.sh`](https://github.com/congzhangzh/soul-os/blob/main/hurd/rdp/build.sh).
4. Créez un utilisateur avec un mot de passe, ici `soul`, et démarrez son bureau et le serveur avec `rdp/soul-rdp start`.
5. Connectez-vous au port 3388 avec l'application ou n'importe quel client RDP, sous ce nom.

```
# on a Linux computer with KVM and Docker or Podman: a Hurd machine
git clone https://github.com/congzhangzh/soul-os && cd soul-os/hurd/start && ./run.sh debootstrap
ssh -i out/key -p 2226 root@127.0.0.1
# in the Hurd, when everything is built (step 2 and 3), as root, for the user "soul"
rdp/soul-rdp start
# on the Linux computer, and leave it open: port 3388 of the Hurd; then connect to 127.0.0.1:3388
ssh -i out/key -p 2226 -N -L 3388:127.0.0.1:3388 root@127.0.0.1
```

Vous obtenez : la connexion avec votre mot de passe, le bureau, la saisie, l'image en AV1 ou RemoteFX, et le son quand PipeWire tourne. Limites actuelles : un seul utilisateur et un seul bureau, choisis d'avance, car le gestionnaire de sessions n'y fonctionne pas encore ; ni H.264 ni AV2, ni fichiers ni USB ; l'image fait 1280x720 et est mise à l'échelle de votre écran. Prenez une machine que vous pouvez perdre : son noyau s'est déjà arrêté une fois sous forte charge, et un disque s'est bloqué une fois. (Pages liées en anglais.)

## Téléchargement

Vous n'avez rien à télécharger à la main : les deux commandes ci-dessus apportent les bons fichiers.

- **Le serveur :** `uvx rdp-kit-server@latest install`. Pour en savoir plus : [Serveur shadow](#serveur-shadow--partager-lécran-de-cet-ordinateur) et [le gestionnaire de sessions](install.md#the-session-manager-runs-as-root).
- **La page web :** [ouvrez-la](https://congzhangzh.github.io/freerdp-web/). Comment se connecter : [freerdp-web](https://github.com/congzhangzh/freerdp-web#connect) (en anglais).
- **L'application :** `uvx rdp-kit-client@latest`.
- **Les fichiers eux-mêmes :** [la dernière version](https://github.com/congzhangzh/rdp-release-kit/releases/latest), avec un tableau par système, les sommes de contrôle et la façon de vérifier l'origine d'un fichier.
- **xrdp,** une autre solution sous Linux : [les paquets xrdp](install.md#xrdp-packages).

**Pour utiliser directement les fichiers téléchargés :**
Décompressez le client pour votre plateforme et lancez `rdp-kit-client` (Windows :
double-cliquez sur `rdp-kit-client.cmd` ; macOS : double-cliquez sur `RDP Kit Client.app` dans le dossier
décompressé, et laissez-la dans ce dossier ; macOS demande une fois s'il faut ouvrir une app téléchargée sur Internet) : RDP Kit Client, une fenêtre pour enregistrer et ouvrir des
connexions ; il embarque son propre Python et Tk, rien à installer. Son ancien nom,
`freerdp-tk` (`freerdp-tk.cmd`, `freerdp-tk.command`), fonctionne toujours : il le signale, puis
lance `rdp-kit-client`. Sur macOS, lancez les fichiers `.command` depuis le Terminal : un double-clic sur eux est refusé. Vous pouvez aussi lancer
directement le client : `bin/sdl-freerdp /v:server /u:user` (Windows : `sdl-freerdp.exe`).
Les notes de version contiennent un tableau par plateforme, les sommes de contrôle et la façon de
vérifier l'origine d'un fichier.

<!-- camera-client -->
Caméra (clients) : pour partager la caméra de cet ordinateur, cochez Caméra dans RDP Kit Client, ou ajoutez /dvc:rdpecam à la ligne de commande. Il faut un client de la version 20261128.2 ou plus récente : un client plus ancien refuse de se connecter avec cette option.
<!-- /camera-client -->

**Périphériques USB (aperçu, pas encore essayé sur de vrais périphériques) :** pendant la connexion, les clients Linux, macOS et Windows peuvent prêter un périphérique USB à l'ordinateur distant : cochez-le dans la liste « Périphériques USB (aperçu) » de RDP Kit Client, ou ajoutez `/usb:id:<vid>:<pid>` à la ligne de commande (`lsusb` affiche les deux numéros). Rien n'est partagé sans votre choix. Sous Linux, le client a besoin de l'accès en écriture à ce périphérique ; donnez-le une fois, en root, par une règle pour ce seul périphérique, puis rebranchez-le : `echo 'SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="<vid>", ATTR{idProduct}=="<pid>", TAG+="uaccess"' | sudo tee /etc/udev/rules.d/70-freerdp-usb-<vid>-<pid>.rules && sudo udevadm control --reload`. Sur un Mac, un périphérique que macOS utilise lui-même (une clé USB, par exemple) demande que la connexion tourne en administrateur. RDP Kit Client vous le demande d'abord, puis macOS demande votre mot de passe ; pour cette connexion, tout le client tourne en administrateur (root). Depuis le Terminal, dans le dossier décompressé : `sudo bin/sdl-freerdp /v:<server> /u:<user> /usb:id:<vid>:<pid>` (seule la connexion tourne en root, pas la fenêtre RDP Kit Client). **Sous Windows**, le client ne peut utiliser un périphérique qu'après lui avoir donné le pilote WinUSB, une fois, avec l'outil gratuit Zadig (https://zadig.akeo.ie) : branchez le périphérique, lancez Zadig (il demande les droits d'administrateur), choisissez Options → List All Devices, sélectionnez votre périphérique (vérifiez que « USB ID » affiche son `<vid> <pid>`), choisissez WinUSB comme pilote, puis cliquez sur Replace Driver. ⚠️ **Le périphérique quitte alors son pilote Windows habituel :** sur cet ordinateur, une clé USB n'apparaît plus comme un lecteur, et une imprimante ou un téléphone ne marche plus avec ses propres applications, jusqu'à ce que vous remettiez le pilote. Zadig liste tous les périphériques : ne choisissez jamais votre clavier, votre souris, un hub, ni le disque sur lequel Windows tourne. Pour remettre le pilote : ouvrez le Gestionnaire de périphériques, faites un clic droit sur le périphérique (sous « Périphériques de bus USB »), choisissez Désinstaller l'appareil, cochez « Tenter de supprimer le pilote de cet appareil », puis débranchez le périphérique et rebranchez-le ; Windows réinstalle son propre pilote. Branchez le périphérique avant de vous connecter : le client Windows ne voit pas un périphérique branché pendant la session. Le Bureau à distance de Windows reçoit l'USB ; notre serveur Linux aussi, si son administrateur l'active (voir « L'USB sur le serveur Linux »). **Dans le navigateur :** dans Chrome ou Edge, la page web peut aussi partager un périphérique USB : cliquez sur « Partager un périphérique USB (aperçu) » avant de vous connecter, puis choisissez-le dans la liste du navigateur. Une page web ne peut pas partager les clés USB, claviers, souris, clés de sécurité, webcams ni périphériques audio ; les adaptateurs série, les cartes de développement et les imprimantes fonctionnent. Sous Windows, le périphérique a besoin de WinUSB (Zadig, ci-dessus) ; sous Linux, de la même règle que pour le client.

**Windows sans Zadig : usbipd-win.** Si vous installez le programme gratuit usbipd-win (de ses propres auteurs, il ne fait pas partie du kit), le périphérique garde son pilote Windows habituel et n'a pas besoin de Zadig. Une fois, en administrateur (dans PowerShell ou le Terminal) : installez-le avec `winget install usbipd`, puis partagez le périphérique avec `usbipd bind --busid <busid>` (`usbipd list` affiche le busid). Le périphérique continue de marcher normalement sur cet ordinateur ; il n'est retiré que pendant que vous le prêtez dans une session, et revient à la déconnexion. RDP Kit Client utilise usbipd-win de lui-même quand il est installé. ⚠️ **usbipd-win permet aux autres ordinateurs de votre réseau local de prendre un périphérique partagé** : désactivez sa règle de pare-feu, RDP Kit Client n'en a pas besoin : `Disable-NetFirewallRule -DisplayName usbipd`. Si vous utilisez aussi usbipd-win avec WSL, gardez la règle et ne partagez que les périphériques voulus. Quand vous cochez un périphérique, RDP Kit Client fait les étapes lui-même et vous demande avant chacune : installer usbipd-win, le limiter à cet ordinateur, partager le périphérique. Windows demande les droits d'administrateur. Un périphérique reste partagé jusqu'à `usbipd unbind --busid <busid>`.

**UDP (facultatif) :** cochez « Utiliser l'UDP si le serveur le propose » dans RDP Kit Client, ou ajoutez `/multitransport:udp`, pour utiliser le transport UDP de RDP avec un serveur qui le propose en connexion directe (le Bureau à distance de Windows, ou notre serveur installé avec `--enable-udp`). Par défaut, les clients n'utilisent que le TCP.

Pour partager l'écran d'un ordinateur (Windows, Linux ou Mac), prenez son
archive `freerdp-host-*` : voir [Serveur shadow](#serveur-shadow--partager-lécran-de-cet-ordinateur).

## Serveur shadow : partager l'écran de cet ordinateur

Le premier produit du kit, et le plus testé. Le serveur shadow de FreeRDP partage
l'écran qu'un ordinateur affiche déjà, le bureau de la personne qui l'utilise, avec n'importe quel client RDP :
les clients FreeRDP du kit et RDP Kit Client, FreeRDP Web dans un navigateur, ou la Connexion Bureau
à distance de Windows. Il fonctionne comme VNC ou l'Assistance à distance, mais par RDP, avec l'image
en AV1 4:2:0, encodée sur la carte graphique lorsqu'elle dispose d'un encodeur AV1. Sous Linux,
le gestionnaire de sessions peut aussi démarrer un bureau pour chaque utilisateur ; voir [le gestionnaire de sessions](install.md#the-session-manager-runs-as-root).

| | Windows (en premier) | Linux | macOS (Apple Silicon) |
|---|---|---|---|
| Fichier | `freerdp-host-<version>-windows-x86_64.zip`, `-windows-aarch64.zip` | `freerdp-host-<version>-linux-x86_64.tar.xz`, `-linux-aarch64.tar.xz` | `freerdp-host-<version>-macos-arm64.zip` |
| S'exécute comme | un service Windows, `freerdp-shadow-service`, qui exécute le serveur en tant que SYSTEM sur la session console : écrans de connexion et de verrouillage, invites UAC et Ctrl+Alt+Suppr également | le [gestionnaire de sessions](install.md#the-session-manager-runs-as-root), `freerdp-shadow-sesman` : un service système root qui confie chaque utilisateur à un serveur shadow dans sa propre session GNOME (Mutter, Wayland ou X11), et démarre un GNOME sans écran pour qui n'en a pas ; ou, sans root, une [unité utilisateur](install.md#the-user-unit-your-own-desktop-no-root) systemd, `freerdp-shadow.service`, dans la session de bureau où vous êtes : GNOME, ou tout autre bureau X11 | un LaunchDaemon root, `io.github.congzhangzh.freerdp-shadow.daemon`, avec un agent (`freerdp-shadow-agent`) dans la session de la console : la fenêtre de connexion, puis votre bureau, sur une seule connexion ; ou, sans root, un LaunchAgent dans votre session de connexion (`FreeRDP-Shadow.app`) |
| AV1 4:2:0 | sur la carte graphique via Media Foundation lorsqu'elle dispose d'un encodeur AV1 (testé : un GPU d'ordinateur portable NVIDIA), sinon libaom | sur la carte graphique via VA-API (pas encore éprouvé sur un vrai GPU), sinon libaom | libaom (aucune puce Apple n'encode l'AV1) |
| Aussi | AV2 (libavm), H.264 AVC420 de Media Foundation pour les clients sans AV1, le son du PC | AV2, le son de la session (PipeWire), les touches via libei | AV2, H.264 et HEVC de VideoToolbox (HEVC : serveur `/gfx-hevc:i420` ; client FreeRDP Web, options supplémentaires `/gfx:HEVC:i420,AVC420`), le son du Mac |
| Connexion | un compte Windows (Network Level Authentication) | votre propre compte (PAM, sur TLS) : le gestionnaire de sessions vous confie à votre propre GNOME ; l'unité utilisateur n'accepte que le propriétaire du bureau | un compte macOS local (PAM, sur TLS) : via le daemon, tout utilisateur local sauf root à la fenêtre de connexion (puis vous vous connectez sur la fenêtre de connexion, comme devant le Mac), ou l'utilisateur de la console ; le LaunchAgent n'accepte que son propre utilisateur |
| Caméra | Caméra (Windows) : la caméra d'un client connecté apparaît dans les applications Windows sous le nom « FreeRDP Camera ». Il faut Windows 11 ou Windows Server 2025 (build 22000 ou ultérieur) ; Windows Server 2022 n'a pas de caméras virtuelles. Une seule caméra à la fois, celle du premier client qui la partage ; les clients en lecture seule ne peuvent pas la partager. La caméra du client ne fonctionne que pendant qu'une application lit la caméra virtuelle. Si une application du serveur ne voit pas de caméra, autorisez-la dans Paramètres > Confidentialité et sécurité > Caméra : activez « Accès à la caméra » et « Autoriser les applications de bureau à accéder à votre caméra ». | Caméra (serveur Linux) : la caméra d'un client connecté apparaît dans les applications de cet ordinateur sous le nom « FreeRDP Camera ». Il faut le module v4l2loopback de votre distribution, chargé avec ce nom ; le README.txt de l'archive donne les commandes. La caméra du client ne fonctionne que pendant qu'une application la lit (v4l2loopback 0.13 ou ultérieur ; avec la 0.12.7 d'Ubuntu 24.04, elle fonctionne tant que le client est connecté). Une seule caméra à la fois ; les clients en lecture seule ne peuvent pas la partager. | Caméra (serveur macOS) : nécessite la version signée, pas encore publiée ; cette version du serveur n'a pas de caméra. La caméra du client macOS fonctionne. |
| Lecteurs | pas encore | les dossiers partagés par un client apparaissent dans `~/RemoteDrives/<nom>` pendant la connexion (aperçu ; `fuse3` nécessaire) | pas encore |
| Testé en CI, à chaque version | Windows Server 2025 (x86_64) et Windows 11 sur ARM : AV1, connexions Windows, Ctrl+Alt+Suppr, écran de verrouillage, deux écrans (x86_64), FreeRDP Web | GNOME headless et Xfce, sur x86_64 et ARM64 : gestionnaire de sessions (un GNOME connecté et un GNOME sans écran), unité utilisateur, AV1, AV2, touches, son, autre compte refusé | un runner macOS de GitHub : une session AV1 et une session AV2 face au LaunchAgent, et le daemon installé comme ci-dessous (le runner ne peut pas afficher sa fenêtre de connexion) |

`<version>` est le numéro de la version elle-même (par exemple 20261128.3) : chaque téléchargement d'une version le porte, et la version de FreeRDP est à l'intérieur, dans MANIFEST.

### Installation

**Windows**, dans un PowerShell administrateur, dans le dossier décompressé :

```powershell
.\freerdp-shadow-service.exe install --allow-sas -- /bind-address:127.0.0.1 /port:3388 /gfx-av1 /gfx-av2 -gfx-avc444
```

Il démarre aussitôt et avec Windows, sur le port 3388 : le serveur shadow écoute sur 3388 sous
tous les systèmes, et 3389 reste libre pour le Bureau à distance de Windows. AV1 uniquement : `/gfx-av2:off` à la place de `/gfx-av2`.
`--allow-sas` permet au service d'envoyer Ctrl+Alt+Suppr (la stratégie SoftwareSASGeneration) ; omettez-le
si vous ne le souhaitez pas. Désinstallez-le avec `.\freerdp-shadow-service.exe uninstall`,
qui remet aussi cette stratégie dans l'état où l'installation l'avait trouvée. Sans service, pour le bureau
de l'utilisateur connecté uniquement : `.\freerdp-shadow-cli.exe /bind-address:127.0.0.1 /port:3388 /gfx-av1 /gfx-av2`.

**Linux** avec GNOME, en root : le gestionnaire de sessions. Un seul service pour tous les
utilisateurs de l'ordinateur, présent avant toute connexion ; un utilisateur sans session GNOME peut
en obtenir une sans écran (détails dans [The session manager](install.md#the-session-manager-runs-as-root)) :

```sh
sudo tar -xJf freerdp-host-*-linux-$(uname -m).tar.xz -C /opt
sudo mv /opt/freerdp-host-*-linux-$(uname -m) /opt/freerdp-host
sudo chown -R root:root /opt/freerdp-host
sudo cp /opt/freerdp-host/freerdp-shadow-sesman.service /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now freerdp-shadow-sesman.service
```

Sans root, ou sur un autre bureau X11 : l'unité utilisateur, sous votre propre compte, dans la
session de bureau que vous voulez partager (détails dans [The user unit](install.md#the-user-unit-your-own-desktop-no-root)) :

```sh
tar -xJf freerdp-host-*-linux-$(uname -m).tar.xz
mkdir -p ~/.local/opt ~/.config/systemd/user
mv freerdp-host-*-linux-$(uname -m) ~/.local/opt/freerdp-host
cp ~/.local/opt/freerdp-host/freerdp-shadow.service ~/.config/systemd/user/
systemctl --user daemon-reload && systemctl --user enable --now freerdp-shadow.service
```

Les deux écoutent sur 3388 : installez l'un ou l'autre.

**Un bureau verrouillé :** si votre bureau GNOME ou KDE Plasma est verrouillé, la connexion RDP avec le mot de passe de votre compte le déverrouille : vous ne tapez votre mot de passe qu'une fois. L'écran de l'ordinateur lui-même affiche alors aussi le bureau déverrouillé : toute personne devant lui peut le voir et s'en servir. Il se reverrouille à la déconnexion.

**GNOME 51 : après la connexion à un bureau verrouillé, le clavier ne répond pas.** Cliquez une fois dans la fenêtre avant de taper ; si la vue d'ensemble s'ouvre, cliquez encore une fois. C'est un défaut connu de GNOME 51.

**Écrans sur le serveur :** avec les écrans virtuels de GNOME, chaque connexion choisit ce que deviennent les écrans de la session : Auto, Créer de nouveaux écrans ou Garder ceux du serveur (`/screens-on-server:auto|make|keep` ; dans RDP Kit Client : Écrans sur le serveur). Créer de nouveaux écrans retire ceux en trop ; leurs fenêtres passent sur les écrans restants. Les écrans appartiennent à l'appareil qui les a créés : un deuxième appareil ne les modifie pas tant que le premier est connecté.

**Choisir votre bureau :** une session que le gestionnaire de sessions lance pour vous est GNOME, sauf si vous en choisissez un autre : écrivez `plasma`, `sway` (ou `gnome`) dans le fichier `~/.config/freerdp/sesman/desktop` (`mkdir -p ~/.config/freerdp/sesman && echo plasma > ~/.config/freerdp/sesman/desktop`), et votre prochaine nouvelle session l'utilise. **KDE Plasma** (KWin 6.8 ou plus récent) a l'image, le clavier et le pointeur, le redimensionnement et plusieurs écrans, le presse-papiers (le texte dans les deux sens, et les fichiers venant de votre ordinateur), le son, vos lecteurs partagés et la reconnexion à la même session. Avec KDE, le bureau de l'écran principal peut être un peu plus petit que votre fenêtre : jusqu'à 7 pixels plus étroit et 1 pixel moins haut, et ce fin bord reste noir. Sans GPU, KWin dessine en logiciel grâce à `/dev/udmabuf`, et votre compte doit pouvoir l'ouvrir : `ls -l /dev/udmabuf` montre son groupe (souvent `kvm`) ; ajoutez-vous avec `sudo usermod -aG kvm $USER` (le nom de ce groupe), puis déconnectez-vous et reconnectez-vous.

**sway** (1.12 ou plus récent) : écrivez `sway` dans le même fichier. Il a l'image, le clavier et le pointeur, le redimensionnement et plusieurs écrans, le presse-papiers (le texte dans les deux sens, et les fichiers venant de votre ordinateur), le son, vos lecteurs partagés et la reconnexion à la même session. Le pointeur de la souris est dessiné par votre propre ordinateur, comme sous GNOME et KDE : il reste net et suit votre main. D'autres compositeurs basés sur wlroots peuvent aussi marcher, avec un seul écran, mais seul sway est testé. Pas encore : le déverrouillage d'un bureau verrouillé par votre connexion RDP.

**Votre propre Plasma ou sway :** si vous êtes déjà connecté à KDE Plasma ou sway sur cet ordinateur, le gestionnaire de sessions partage ce bureau tel quel : avec ses propres écrans, que votre client met à l'échelle. L'écran de l'ordinateur lui-même montre tout ce que vous faites : toute personne devant lui peut le voir et s'en servir. Si ce bureau est verrouillé, la connexion RDP déverrouille Plasma ; avec sway, vous voyez son écran de verrouillage et y tapez votre mot de passe. À la déconnexion, un bureau KDE qui était verrouillé quand vous vous êtes connecté est verrouillé de nouveau. Un bureau sway n'est pas verrouillé pour vous : verrouillez-le vous-même avant de vous déconnecter si quelqu'un peut se trouver devant l'ordinateur.

**macOS**, après la décompression, en administrateur : le daemon. Un seul serveur pour le Mac, présent avant toute
connexion : il affiche la fenêtre de connexion et vous suit jusqu'à votre bureau sur la même connexion :

```sh
sudo bash ./install-daemon.sh
```

Il installe l'app dans /Applications, le serveur comme LaunchDaemon root sur 127.0.0.1:3388, et son agent comme
LaunchAgent à la fenêtre de connexion et dans chaque session. Autorisez ensuite `freerdp-shadow-agent`
(dans /Applications/FreeRDP-Shadow.app/Contents/MacOS) dans Réglages Système > Confidentialité et sécurité, à la fois
sous Enregistrement de l'écran et de l'audio système et sous Accessibilité, puis redémarrez l'agent, sous votre propre
compte (sans sudo) : `launchctl kickstart -k gui/$(id -u)/io.github.congzhangzh.freerdp-shadow.agent`. L'autorisation vaut aussi à la fenêtre de connexion. Journaux : /var/log/freerdp-shadow/. Désinstallez-le avec
`sudo bash /Applications/FreeRDP-Shadow.app/Contents/Resources/uninstall-daemon.sh`
(`--app` retire aussi
l'app, `--logs` ses journaux).

Sans root, pour votre propre session seulement : l'app LaunchAgent.

```sh
cp -R FreeRDP-Shadow.app /Applications/
cp io.github.congzhangzh.freerdp-shadow.plist ~/Library/LaunchAgents/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/io.github.congzhangzh.freerdp-shadow.plist
```

Autorisez ensuite FreeRDP Shadow dans Réglages Système > Confidentialité et sécurité, à la fois sous Enregistrement de
l'écran et de l'audio système et sous Accessibilité, puis redémarrez-le :
`launchctl kickstart -k gui/$(id -u)/io.github.congzhangzh.freerdp-shadow`.

Les deux écoutent sur 3388 : installez l'un ou l'autre (`install-daemon.sh` refuse tant que l'app écoute ;
`launchctl bootout gui/$(id -u)/io.github.congzhangzh.freerdp-shadow` l'arrête). Les deux sont signés avec notre Developer ID et notariés par Apple. La mise à jour depuis une ancienne version non signée redemande une fois les deux autorisations, car le nom du serveur a changé avec la signature : retirez l'ancienne entrée FreeRDP Shadow (le bouton moins), puis autorisez la nouvelle. Les mises à jour suivantes, signées de la même façon, devraient les conserver.

Vous utilisez déjà le LaunchAgent d'une ancienne version ? Il continue de fonctionner sous son ancien nom. Pour passer au nouveau, arrêtez et retirez l'ancien, puis lancez les lignes `cp` et `bootstrap` ci-dessus : `launchctl bootout gui/$(id -u)/org.freerdp.shadow` et `rm ~/Library/LaunchAgents/org.freerdp.shadow.plist`.

Le `README.txt` de chaque archive donne tous les détails pour sa plateforme : journaux, options, désinstallation.

### Connexion

Les trois n'écoutent que sur 127.0.0.1:3388. Gardez-le ainsi, et accédez au serveur par SSH (voir
[Déploiement d'un serveur](#déploiement-dun-serveur--ne-pas-exposer-rdp-sur-internet)) :

```sh
ssh -N -L 13388:127.0.0.1:3388 user@host &
sdl-freerdp /v:127.0.0.1:13388 /u:user
```

Ou utilisez RDP Kit Client avec 127.0.0.1:13388. Pour FreeRDP Web, un hôte Linux installé
avec `uvx rdp-kit-server install` apporte sa propre passerelle web : redirigez plutôt le port 3390
(`ssh -N -L 13390:127.0.0.1:3390 user@host`, puis la passerelle 127.0.0.1:13390 dans la page). Sous Windows et macOS,
démarrez-en une sur l'hôte (`websockify 127.0.0.1:3390 127.0.0.1:3388`).
`freerdp-shadow-cli /codec-list` affiche les encodeurs dont dispose l'ordinateur, et
`/codec-first:software` ou `/codec-first:hardware:<id>` en choisit un. Le journal indique l'encodeur
utilisé, par exemple : `AV1 encoder: Media Foundation 0 NVIDIA AV1 Encoder MFT (hardware, …), libaom as fallback`.

**L'image AV2 :** un client n'obtient l'AV2 que s'il le demande en premier. Le serveur l'encode alors en mode Q à qp 120 (depuis cette version ; avant : CQ à qp 100, qui paraissait flou). Chaque type d'image a sa propre qualité : l'image reste nette à un débit modéré, mais une zone qui vient de changer peut paraître floue quelques secondes, jusqu'à l'image plus nette suivante. Pour donner la même qualité à toutes les images (plus de netteté tardive ; un changement de plan un peu plus doux), mettez `FREERDP_SHADOW_CODEC=av2:fixed-qp:on` dans le fichier `~/.config/freerdp/shadow/shadow.conf` du serveur, ou lancez-le avec `/codec:av2:fixed-qp:on`.

**Le HEVC depuis le serveur :** lancez le serveur avec `/gfx-hevc:i444` (ou `i420`). Un client qui demande le HEVC en premier le reçoit alors : dans RDP Kit Client, réglez « Codec graphique » sur HEVC:i444,AV1 (ou HEVC:i420,AV1) ; dans le client SDL, `/gfx:HEVC:i444`. C'est du 10 bits pour les clients qui savent le décoder (les nôtres à partir de cette version) et du 8 bits pour les autres, encodé en logiciel (Kvazaar) ; sur un Mac, le 4:2:0 8 bits utilise le matériel du Mac. `FREERDP_SHADOW_CODEC=hevc:bit-depth:8` dans le fichier `~/.config/freerdp/shadow/shadow.conf` du serveur envoie du 8 bits à tous.

### Ce qu'il ne fait pas

- **Il conserve la taille propre de l'écran.** Les moniteurs, leur résolution et leur échelle restent
  tels que l'ordinateur les a, et la fenêtre du client montre cet écran, réduit s'il est plus petit.
  Les options `/dynamic-resolution`, la disposition `/multimon` et l'échelle HiDPI d'un client ne changent rien ici.
  Cela vaut pour le bureau de quelqu'un ; une session sans écran lancée par le gestionnaire de sessions suit le client (ci-dessous).
- **Une fenêtre par écran seulement dans le client SDL.** Windows partage tous ses écrans par défaut (`/monitors:<N>` n'en partage qu'un ; 0 est l'écran principal). Un Mac partage un seul écran. Linux en partage un par défaut : sous X11, `/monitors:all` les partage tous, et un bureau GNOME (Mutter) en partage un, et une session GNOME sans écran en a un par écran du client. Quand le serveur partage plusieurs écrans, le client SDL avec `/multimon` affiche chacun dans sa propre fenêtre, sur un écran du client (avec des bandes noires si les tailles diffèrent) ; sans `/multimon`, et dans FreeRDP Web et RDP Kit Client, ils sont côte à côte dans une seule fenêtre.
- **Un Mac redémarré avec FileVault activé** affiche l'écran de déverrouillage du disque avant le démarrage de macOS :
  aucun serveur RDP ne peut l'afficher (`sudo fdesetup authrestart` pour les redémarrages prévus). L'app LaunchAgent
  ne démarre qu'une fois que vous êtes connecté ; le daemon affiche la fenêtre de connexion.

**Une session qui suit le client :** sous Linux avec GNOME, c'est le cas de la session sans écran du gestionnaire de sessions. Elle reçoit un écran pour chaque écran envoyé par le client (jusqu'à 16), à la taille de la fenêtre du client, et suit quand vous la redimensionnez. Sous GNOME 50 et plus récent, elle prend aussi l'échelle du client (1,0 avant). Branchez ou retirez un écran pendant la connexion : la session suit, et les fenêtres d'un écran retiré passent sur les autres. Le gestionnaire de sessions peut aussi démarrer KDE Plasma et sway (voir « Choisir votre bureau »). Sous Windows, les sessions séparées sont celles du Bureau à distance de Windows, sur une édition Pro.

**L'USB sur le serveur Linux (aperçu, pas encore essayé sur de vrais périphériques ; désactivé par défaut) :** un utilisateur connecté peut prêter un périphérique USB à cet ordinateur ; il y apparaît alors comme un périphérique branché. Pour l'autoriser, lancez ceci une fois en root : le serveur peut alors utiliser l'hôte USB virtuel du noyau (vhci-hcd).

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

Seuls les périphériques listés dans `FREERDP_SHADOW_USB_ALLOW` sont acceptés (chacun `vid:pid`, quatre chiffres hexadécimaux chacun, séparés par des virgules) ; il n'y a pas de « tous ». Une connexion en lecture seule n'a pas d'USB. Les webcams et les périphériques audio ne marchent pas encore ainsi. Une variable du même nom dans l'environnement du serveur l'emporte sur le fichier.

## Ce que le kit construit

| Artefact | Canal | S'exécute sur |
|---|---|---|
| `sdl-freerdp` (le client SDL3 de FreeRDP), avec AV1 (dav1d) et Opus, plus [RDP Kit Client](https://github.com/congzhangzh/rdp-kit-client) (`rdp-kit-client`, anciennement freerdp-tk) et son Python | préversion : notre préversion de FreeRDP, la même que celle du client web (voir les versions épinglées plus bas) | Linux x86_64 / aarch64 avec glibc ≥ 2.34 et `libpulse.so.0` de PulseAudio : RHEL/Rocky/Alma 9, Debian 12, Ubuntu 22.04, Fedora 35 et plus récentes |
| `sdl-freerdp.exe`, le même client pour Windows, avec RDP Kit Client et son Python | préversion, la même | Windows 10 et 11, x86_64 et ARM64 |
| `sdl-freerdp`, le même client pour macOS, avec RDP Kit Client et son Python | préversion, la même | macOS 12 et plus récent, Apple Silicon (arm64) ; plus les Mac Intel (la dernière : version 20261122.6) |
| Client web FreeRDP (WebAssembly) avec la page [freerdp-web](https://github.com/congzhangzh/freerdp-web) | préversion : FreeRDP master + pull requests ouvertes (voir les versions épinglées plus bas) | un navigateur récent (testé : Chrome) ; servi depuis GitHub Pages |
| Le serveur shadow de FreeRDP (`freerdp-shadow-cli`), avec `freerdp-shadow-service` sous Windows, le gestionnaire de sessions ou une unité utilisateur systemd sous Linux, un LaunchDaemon et son agent, ou une app LaunchAgent, sous macOS : AV1 (GPU ou libaom), AV2, H.264 sous Windows et macOS, et sous Linux depuis une carte graphique avec VA-API, son | préversion, le même FreeRDP | Windows 10 et 11 x86_64 et ARM64 ; Linux x86_64 / aarch64 avec glibc ≥ 2.34 (GNOME, ou tout bureau X11) ; macOS sur Apple Silicon |
| Paquets natifs xrdp + xorgxrdp (.deb / .rpm) | stable | x86_64 et ARM64 : Debian testing, 13, 12 ; Ubuntu 26.10, 26.04, 24.04 ; Fedora 45, 44, 43 |

## Plus

Le reste de ce README n'existe qu'en anglais, car il change à chaque version : compilation
et tests ([Build](build.md#build)), les versions épinglées ([The pins at a glance](build.md#the-pins-at-a-glance)),
le [client Windows](build.md#windows-client), le [client web](build.md#web-client-preview),
l'[hôte Linux en détail](install.md#linux-host) et son [gestionnaire de sessions](install.md#the-session-manager-runs-as-root),
les [paquets xrdp](install.md#xrdp-packages) et les [performances](build.md#performance-on-different-hardware).

## Déploiement d'un serveur : ne pas exposer RDP sur Internet

Les serveurs RDP sont une cible d'attaque fréquente, et xrdp en particulier évolue
rapidement. N'exposez pas un port RDP (3389, ou le 3388 du serveur shadow) au réseau. Faites écouter le serveur sur
l'interface de bouclage uniquement, et accédez-y par SSH, qui gère déjà
l'authentification, les clés et la protection contre la force brute :

```ini
; /etc/xrdp/xrdp.ini
port=tcp://.:3389          ; 127.0.0.1:3389 only
```

```sh
# on the client
ssh -N -L 3389:127.0.0.1:3389 user@server &
sdl-freerdp /v:127.0.0.1:3389 /u:user
```

Cela vaut aussi pour gnome-remote-desktop et tout autre serveur RDP.

## Licences

Le kit lui-même (ses scripts, workflows et documents) est placé sous
la licence Apache 2.0 : voir [LICENSE](../LICENSE) et [NOTICE](../NOTICE).

Le client combine FreeRDP (Apache-2.0), SDL3 et SDL3_ttf (zlib),
FreeType (FTL), OpenSSL (Apache-2.0), Opus et dav1d (BSD), zlib et
jansson (style MIT). Le texte de leurs licences se trouve dans chaque archive sous
`licenses/`.

HEVC est couvert par des brevets. Les clients Linux et Windows décodent HEVC en logiciel avec FFmpeg (LGPL) ; ailleurs, HEVC passe par le codec de votre carte graphique ou de votre système. Les utilisateurs commerciaux doivent vérifier leur propre licence HEVC.

**L'hôte GPL (Linux x86_64) :** `freerdp-host-<version>-linux-x86_64-gpl.tar.xz` est le même serveur avec x265 en plus, un second encodeur HEVC utilisé en priorité s'il est présent. Comme x265 est sous GPL, cette archive est dans son ensemble sous GPL-3.0 (LICENSE.GPL-3.0 à l'intérieur), et ses sources sont dans la même version (les fichiers `gpl-source-*`). L'hôte normal ne contient aucun code GPL ; ne prenez celui-ci que si vous voulez x265.
