# 手作業でのインストールと、すべての詳細

[English](install.md) · **日本語** · [Français](install.fr.md) · [中文](install.zh.md)

**ほとんどの人には、このページは必要ありません。**`uvx rdp-kit-server@latest install` と `uvx rdp-kit-client@latest` が合ったファイルを取得して設定し、[マニュアル](https://congzhangzh.github.io/freerdp-web/manual.html)が説明します。このページは、インターネットにつながらないコンピューター、ファイルそのものが必要な方、何が設定されるのかを正確に知りたい方のためのものです。

<a id="what-runs-where"></a>
## どこで何が動くか

| システム | 接続される側(サーバー) | サーバーが見せるデスクトップ | 接続する側(アプリ) | 状態 |
|---|---|---|---|---|
| **Linux**(x86_64とARM64、glibc 2.34以降) | ✅ `uvx rdp-kit-server` | Wayland: GNOME 45以降、KDE Plasma(KWin 6.8以降)、sway 1.12以降、私たちの[Soul](https://congzhangzh.github.io/freerdp-web/soul.html)。X11: どのデスクトップでも | ✅ `uvx rdp-kit-client` | 毎回のリリースに入ります。x86_64はすべてのテストに合格する必要があります |
| **Windows** 10、11、Server(x86_64とARM64) | ✅ `uvx rdp-kit-server` | そのコンピューターの画面。ログイン画面も | ✅ `uvx rdp-kit-client` | 毎回のリリースに入ります。Server 2025とARM版Windows 11でテスト済み |
| **Mac**(Appleシリコン) | ✅ macOS 13以降 | そのコンピューターの画面。ログインウインドウも | ✅ macOS 12以降 | ビルド用のMacが空いているときに公開します。なければ直前のファイルが残ります |
| **GNU/Hurd**(Debian、amd64) | ✅ シャドウサーバー([下の手順](#on-the-hurd))。セッションマネージャーはまだです | [Soul](https://congzhangzh.github.io/freerdp-web/soul.html)。1人のユーザーに1つのデスクトップ | 未確認 | 実験中。ソースからビルドします。公開ファイルには入っていません |
| **iPhone、iPad** | – | – | 🧪 私たちのFreeRDPからご自分でビルドします | App Storeにはありません |
| **ブラウザー** | – | – | ✅ [Webページ](https://congzhangzh.github.io/freerdp-web/)。インストール不要 | Chromeでテスト済み。[ほかのブラウザーに足りないもの](https://github.com/congzhangzh/freerdp-web/blob/main/docs/browsers.md)(英語) |

<a id="on-the-hurd"></a>
**Hurdでの手順。** サーバーとSoulはHurdで動きます。最初に一度、ソースからビルドします。

1. Hurdのマシンを起動します: [4つの方法](https://github.com/congzhangzh/soul-os/blob/main/hurd/start/README.md)。どれもコマンド1つです。
2. その中でWayland、wlroots、GTK、Soul Desktopをビルドします: [一覧](https://github.com/congzhangzh/soul-os/blob/main/hurd/README.md)。
3. 私たちのサーバーをビルドします: Hurdで試した版、私たちのFreeRDP `release-20270101.6`に2つの`freerdp-…`[パッチ](https://github.com/congzhangzh/soul-os/tree/main/hurd/patches)を当て、[`rdp/build.sh`](https://github.com/congzhangzh/soul-os/blob/main/hurd/rdp/build.sh)を実行します。
4. パスワード付きのユーザー(ここでは`soul`)を作り、`rdp/soul-rdp start`でそのユーザーのデスクトップとサーバーを起動します。
5. アプリまたは任意のRDPクライアントで、そのユーザーとしてポート3388に接続します。

```
# on a Linux computer with KVM and Docker or Podman: a Hurd machine
git clone https://github.com/congzhangzh/soul-os && cd soul-os/hurd/start && ./run.sh debootstrap
ssh -i out/key -p 2226 root@127.0.0.1
# in the Hurd, when everything is built (step 2 and 3), as root, for the user "soul"
rdp/soul-rdp start
# on the Linux computer, and leave it open: port 3388 of the Hurd; then connect to 127.0.0.1:3388
ssh -i out/key -p 2226 -N -L 3388:127.0.0.1:3388 root@127.0.0.1
```

使えるもの: パスワードでのログイン、デスクトップ、文字入力、AV1またはRemoteFXの映像、PipeWireが動いていれば音声。今の制限: セッションマネージャーはまだ動かないので、前もって決めた1人のユーザーに1つのデスクトップです。H.264とAV2、ファイルとUSBはまだありません。映像は1280x720で、画面に合わせて拡大・縮小します。失ってもよいマシンで使ってください。高い負荷でカーネルが一度止まり、ディスクが一度応答しなくなったことがあります。(リンク先は英語です。)

## ダウンロード

手作業でダウンロードする必要はありません。上の2つのコマンドが、合ったファイルを取得します。

- **サーバー:** `uvx rdp-kit-server@latest install`。詳しくは[シャドウサーバー](#シャドウサーバー-このコンピューターの画面そのものを共有する)と[セッションマネージャー](install.md#the-session-manager-runs-as-root)をご覧ください。
- **Webページ:** [開く](https://congzhangzh.github.io/freerdp-web/)。接続の方法は[freerdp-web](https://github.com/congzhangzh/freerdp-web#connect)(英語)にあります。
- **アプリ:** `uvx rdp-kit-client@latest`。
- **ファイルそのもの:** [最新リリース](https://github.com/congzhangzh/rdp-release-kit/releases/latest)。システムごとの表、チェックサム、ファイルの出所を確認する方法が載っています。
- **xrdp**(Linux向けのもう1つの方法): [xrdpパッケージ](install.md#xrdp-packages)。

**ダウンロードしたファイルを直接使う場合:**
お使いのプラットフォーム用のクライアントを展開し、`rdp-kit-client` を起動してください
(Windows: `rdp-kit-client.cmd` をダブルクリック。macOS: 展開したフォルダーの `RDP Kit Client.app` をダブルクリックします。
アプリはそのフォルダーに置いたままにしてください。インターネットからダウンロードしたアプリを開くか、macOSが一度だけ確認します)。RDP Kit Clientは接続の保存と
オープンを行うウィンドウです。Python と Tk は同梱されているため、別途インストールするものはありません。
旧名の `freerdp-tk`(`freerdp-tk.cmd`、`freerdp-tk.command`)も引き続き使えます。新しい名前を知らせてから
`rdp-kit-client` を起動します。macOSでは、`.command`ファイルはターミナルから実行してください。ダブルクリックでは開けません。
クライアントを直接実行することもできます:
`bin/sdl-freerdp /v:server /u:user`(Windows: `sdl-freerdp.exe`)。
リリースノートには、プラットフォームごとの表、チェックサム、ファイルの出所を確認する方法が載っています。

<!-- camera-client -->
カメラ（クライアント）：このコンピューターのカメラを共有するには、RDP Kit Clientで「カメラ」をオンにするか、コマンドラインに /dvc:rdpecamを加えます。リリース20261128.2以降のクライアントが必要です。古いクライアントはこの指定があると接続を拒否します。
<!-- /camera-client -->

**USBデバイス(プレビュー、実際のデバイスではまだ未確認)：** 接続中、Linux、macOS、WindowsのクライアントはUSBデバイスをリモートのコンピューターに貸し出せます。RDP Kit Clientの「USBデバイス(プレビュー)」一覧でチェックを入れるか、コマンドラインに`/usb:id:<vid>:<pid>`を加えます(2つの番号は`lsusb`で表示されます)。選ばない限り何も共有されません。Linuxでは、クライアントにそのデバイスへの書き込み権限が必要です。rootで一度だけ、そのデバイス専用の規則を追加し、デバイスを挿し直してください：`echo 'SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="<vid>", ATTR{idProduct}=="<pid>", TAG+="uaccess"' | sudo tee /etc/udev/rules.d/70-freerdp-usb-<vid>-<pid>.rules && sudo udevadm control --reload`。Mac では、macOS 自身が使っている機器（USB メモリーなど）を共有するには、接続を管理者として実行する必要があります。RDP Kit Client が先に確認し、次に macOS がパスワードを求めます。その接続の間は、クライアント全体が管理者（root）として動きます。ターミナルからは、展開したフォルダーで：`sudo bin/sdl-freerdp /v:<server> /u:<user> /usb:id:<vid>:<pid>`（root で動くのはこの接続だけで、RDP Kit Client のウィンドウは違います）。**Windowsでは**、無料ツールZadig(https://zadig.akeo.ie)でそのデバイスにWinUSBドライバーを一度入れてから、クライアントで使えるようになります。デバイスを挿し、Zadigを実行し(管理者権限を求められます)、Options → List All Devicesを選び、デバイスを選んで(「USB ID」がその`<vid> <pid>`であることを確認)、ドライバーにWinUSBを選び、Replace Driverを押します。⚠️ **その後、デバイスは通常のWindowsドライバーから外れます：**このコンピューターでは、USBメモリはドライブとして表示されなくなり、プリンターやスマートフォンも専用のアプリで使えなくなります。ドライバーを元に戻すまでこの状態が続きます。Zadigはすべてのデバイスを表示するので、キーボード、マウス、ハブ、Windowsが動いているディスクは絶対に選ばないでください。元に戻すには、デバイス マネージャーを開き、そのデバイス(「ユニバーサル シリアル バス デバイス」の下)を右クリックして「デバイスのアンインストール」を選び、「このデバイスのドライバーを削除しようとしました」にチェックを入れてから、デバイスを抜いて挿し直します。Windowsが自身のドライバーを入れ直します。接続する前にデバイスを挿してください。Windowsのクライアントは、セッション中に挿したデバイスを認識しません。Windows自身のリモートデスクトップはUSBを受け取れます。私たちのLinuxサーバーも、管理者が有効にすれば受け取れます(「LinuxサーバーでのUSB」参照)。**ブラウザーでは：**ChromeやEdgeでは、WebページからもUSBデバイスを共有できます。接続する前に「USBデバイスを共有(プレビュー)」を押し、ブラウザーの一覧から選びます。WebページではUSBメモリ、キーボード、マウス、セキュリティキー、Webカメラ、音声デバイスは共有できません。シリアルアダプター、開発ボード、プリンターは使えます。Windowsでは、デバイスにWinUSBが必要です(上記のZadig)。Linuxでは、クライアントと同じ規則が必要です。

**ZadigなしのWindows：usbipd-win。** 無料のプログラムusbipd-win(作者自身が配布、キットには含まれません)を入れると、デバイスは通常のWindowsドライバーのままで、Zadigも要りません。管理者として(PowerShellまたはターミナルで)一度だけ：`winget install usbipd`でインストールし、`usbipd bind --busid <busid>`でそのデバイスを共有します(busidは`usbipd list`で表示されます)。デバイスはこのコンピューターでいつも通り使えます。セッションで貸し出している間だけ取り上げられ、切断すると戻ります。usbipd-winが入っていれば、RDP Kit Clientは自動でそれを使います。⚠️ **usbipd-winでは、ローカルネットワーク上のほかのコンピューターが共有中のデバイスを取れてしまいます。**RDP Kit Clientには不要なので、ファイアウォールの規則をオフにしてください：`Disable-NetFirewallRule -DisplayName usbipd`。WSLでもusbipd-winを使う場合は規則を残し、共有するつもりのデバイスだけを共有してください。機器にチェックを入れると、RDP Kit Client が自分で手順を進め、各手順の前に確認します：usbipd-win のインストール、このコンピューターだけへの制限、機器の共有です。Windows が管理者権限を求めます。デバイスは`usbipd unbind --busid <busid>`を実行するまで共有されたままです。

**UDP（任意）：** RDP Kit Clientで「サーバーが対応していればUDPを使う」にチェックを入れるか、`/multitransport:udp` を加えると、直接接続でUDPを提供するサーバー(Windows自身のリモートデスクトップ、または `--enable-udp` 付きでインストールした私たちのサーバー)にRDPのUDP転送を使います。既定では、クライアントはTCPだけを使います。

コンピューター自身の画面(Windows、Linux、Mac)を共有するには、`freerdp-host-*` アーカイブを入手してください。
[シャドウサーバー](#シャドウサーバー-このコンピューターの画面そのものを共有する)を参照してください。

## シャドウサーバー: このコンピューターの画面そのものを共有する

このキットの最初の製品で、最もよくテストされています。FreeRDPのシャドウサーバーは、
コンピューターがすでに表示している画面、つまりその前にいる人のデスクトップを、任意のRDPクライアントと共有します。
クライアントには、このキットのFreeRDPクライアントとRDP Kit Client、ブラウザー上のFreeRDP Web、
Windows標準のリモートデスクトップ接続が使えます。VNCやリモートアシスタンスのように動作しますが、RDPで通信します。
映像はAV1 4:2:0で、AV1エンコーダーを備えたグラフィックスカードではそのカード上でエンコードされます。
Linuxでは、セッションマネージャーがユーザーごとにデスクトップを起動することもできます。[セッションマネージャー](install.md#the-session-manager-runs-as-root)を参照してください。

| | Windows(最初) | Linux | macOS(Apple Silicon) |
|---|---|---|---|
| ファイル | `freerdp-host-<version>-windows-x86_64.zip`、`-windows-aarch64.zip` | `freerdp-host-<version>-linux-x86_64.tar.xz`、`-linux-aarch64.tar.xz` | `freerdp-host-<version>-macos-arm64.zip` |
| 実行形態 | Windowsサービス `freerdp-shadow-service`。コンソールセッション上でSYSTEMとしてサーバーを実行し、ログオン画面やロック画面、UACプロンプト、Ctrl+Alt+Delにも対応します | [セッションマネージャー](install.md#the-session-manager-runs-as-root) `freerdp-shadow-sesman`。rootのシステムサービスで、各ユーザーを本人のGNOMEセッション(Mutter、WaylandまたはX11)のシャドウサーバーに引き渡し、GNOMEセッションのないユーザーにはヘッドレスのGNOMEを起動します。rootなしの場合は、今いるデスクトップセッション内のsystemd[ユーザーユニット](install.md#the-user-unit-your-own-desktop-no-root) `freerdp-shadow.service`(GNOME、または任意のX11デスクトップ) | rootのLaunchDaemon `io.github.congzhangzh.freerdp-shadow.daemon` と、コンソールのセッションで動くエージェント(`freerdp-shadow-agent`)。ログインウィンドウからデスクトップまで、1つの接続のまま使えます。rootなしの場合は、ログインセッション内のLaunchAgent(`FreeRDP-Shadow.app`) |
| AV1 4:2:0 | AV1エンコーダーがあればMedia Foundation経由でグラフィックスカード上、なければlibaom(テスト済み: NVIDIAのノートPC用GPU) | VA-API経由でグラフィックスカード上(実際のGPUでは未検証)、なければlibaom | libaom(AV1をエンコードするAppleチップはありません) |
| その他 | AV2(libavm)、AV1非対応クライアント向けにMedia FoundationのH.264 AVC420、PCの音声 | AV2、セッションの音声(PipeWire)、libei経由のキー入力 | AV2、VideoToolboxのH.264とHEVC(HEVC: サーバー `/gfx-hevc:i420`、クライアントはFreeRDP Webの追加オプション `/gfx:HEVC:i420,AVC420`)、Macの音声 |
| ログイン | Windowsアカウント(ネットワークレベル認証) | 自分のアカウント(PAM、TLS経由)。セッションマネージャーは本人のGNOMEに引き渡し、ユーザーユニットはデスクトップの所有者だけを受け入れます | ローカルのmacOSアカウント(PAM、TLS経由)。デーモンでは、ログインウィンドウではroot以外の任意のローカルユーザー(その後、Macの前と同じようにログインウィンドウでログインします)、またはコンソールのユーザー。LaunchAgentは本人のユーザーだけを受け入れます |
| カメラ | カメラ（Windows）：接続中のクライアントのカメラは、Windowsのアプリに「FreeRDP Camera」として表示されます。Windows 11またはWindows Server 2025（ビルド22000以降）が必要で、Windows Server 2022には仮想カメラがありません。使えるカメラは一度に1台で、最初に共有したクライアントのものです。閲覧専用のクライアントは共有できません。クライアントのカメラは、アプリが仮想カメラを読んでいる間だけオンになります。サーバー上のアプリにカメラが見えない場合は、「設定 > プライバシーとセキュリティ > カメラ」で「カメラへのアクセス」と「デスクトップアプリがカメラにアクセスできるようにする」をオンにしてください。 | カメラ（Linuxサーバー）：接続中のクライアントのカメラは、このコンピューターのアプリに「FreeRDP Camera」として表示されます。ディストリビューションのv4l2loopbackモジュールを、この名前で読み込む必要があります。コマンドはアーカイブのREADME.txtにあります。クライアントのカメラは、アプリが読んでいる間だけオンになります（v4l2loopback 0.13以降。Ubuntu 24.04の0.12.7では、クライアントの接続中ずっとオンです）。使えるカメラは一度に1台で、閲覧専用のクライアントは共有できません。 | カメラ（macOSサーバー）：署名済みビルドが必要ですが、まだリリースされていません。このビルドのサーバーにはカメラがありません。macOSクライアントのカメラは使えます。 |
| ドライブ | 未対応 | クライアントが共有したフォルダーは、接続中 `~/RemoteDrives/<名前>` に現れます(プレビュー、`fuse3` が必要) | 未対応 |
| リリースごとにCIでテスト | Windows Server 2025(x86_64)とWindows 11 on ARM: AV1、Windowsログイン、Ctrl+Alt+Del、ロック画面、2台のモニター(x86_64)、FreeRDP Web | x86_64とARM64上のGNOMEヘッドレスとXfce: セッションマネージャー(ログイン済みとヘッドレスのGNOME)、ユーザーユニット、AV1、AV2、キー入力、音声、別アカウントの拒否 | GitHubのmacOSランナー: LaunchAgentに対するAV1とAV2のセッション、および下記の手順でインストールしたデーモン(ランナーはログインウィンドウを表示できません) |

`<version>` はリリース自体の番号です（例：20261128.3）。同じリリースのダウンロードはすべてこの番号を持ち、FreeRDP 自体のバージョンは中の MANIFEST に書かれています。

### インストール

**Windows**: 管理者のPowerShellで、展開したフォルダー内で実行します:

```powershell
.\freerdp-shadow-service.exe install --allow-sas -- /bind-address:127.0.0.1 /port:3388 /gfx-av1 /gfx-av2 -gfx-avc444
```

すぐに起動し、Windowsの起動時にも自動で起動します。ポートは3388です。シャドウサーバーはどのOSでも3388で待ち受けるので、
3389はWindows標準のリモートデスクトップのために空いたままです。AV1のみにする場合は、`/gfx-av2` の代わりに `/gfx-av2:off` を指定します。
`--allow-sas` は、サービスがCtrl+Alt+Delを送信できるようにします(ポリシー SoftwareSASGeneration)。
不要な場合は付けないでください。削除は `.\freerdp-shadow-service.exe uninstall` で行います。
このときポリシーも、インストール時に見つけた状態に戻ります。サービスを使わず、ログオン中のユーザーのデスクトップだけを対象にする場合:
`.\freerdp-shadow-cli.exe /bind-address:127.0.0.1 /port:3388 /gfx-av1 /gfx-av2`。

**Linux**(GNOME)、rootで: セッションマネージャー。コンピューターのすべてのユーザー向けの1つのサービスで、誰かがログインする前から動いています。
GNOMEセッションのないユーザーにはヘッドレスのGNOMEを用意できます(詳細は[セッションマネージャー](install.md#the-session-manager-runs-as-root)):

```sh
sudo tar -xJf freerdp-host-*-linux-$(uname -m).tar.xz -C /opt
sudo mv /opt/freerdp-host-*-linux-$(uname -m) /opt/freerdp-host
sudo chown -R root:root /opt/freerdp-host
sudo cp /opt/freerdp-host/freerdp-shadow-sesman.service /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now freerdp-shadow-sesman.service
```

rootなしの場合、または他のX11デスクトップの場合: ユーザーユニット。自分のユーザーで、共有したいデスクトップセッション内で実行します
(詳細は[ユーザーユニット](install.md#the-user-unit-your-own-desktop-no-root)):

```sh
tar -xJf freerdp-host-*-linux-$(uname -m).tar.xz
mkdir -p ~/.local/opt ~/.config/systemd/user
mv freerdp-host-*-linux-$(uname -m) ~/.local/opt/freerdp-host
cp ~/.local/opt/freerdp-host/freerdp-shadow.service ~/.config/systemd/user/
systemctl --user daemon-reload && systemctl --user enable --now freerdp-shadow.service
```

どちらも3388で待ち受けるので、どちらか一方だけをインストールしてください。

**ロックされたデスクトップ：**GNOMEまたはKDE Plasmaのデスクトップがロックされていても、自分のアカウントのパスワードでRDPからログインするとロックが解除されるので、パスワードは一度だけ入力すれば済みます。このとき、このコンピューター自体の画面にもロック解除されたデスクトップが表示されます。その前にいる人は誰でも見たり操作したりできます。切断すると再びロックされます。

**GNOME 51：ロックされたデスクトップにログインしたあと、文字が入力できない。** 入力する前にウィンドウを一度クリックしてください。アクティビティ画面が開いたら、もう一度クリックします。GNOME 51の既知の不具合です。

**サーバー上の画面：**GNOME の仮想画面では、セッションの画面をどうするかを接続ごとに選べます：自動、新しい画面を作る、サーバーの画面をそのまま使う（`/screens-on-server:auto|make|keep`、RDP Kit Client では「サーバー上の画面」）。新しい画面を作ると余分な画面は取り除かれ、そのウィンドウは残る画面に移ります。画面は作った端末のものです。最初の端末が接続している間、2台目の端末は画面を変更しません。

**デスクトップを選ぶ：**セッションマネージャーが始めるセッションは、別のものを選ばない限りGNOMEです。ファイル `~/.config/freerdp/sesman/desktop` に `plasma`、`sway`(または `gnome`)と書くと(`mkdir -p ~/.config/freerdp/sesman && echo plasma > ~/.config/freerdp/sesman/desktop`)、次の新しいセッションから使われます。**KDE Plasma**(KWin 6.8以降)では、画面、キーとポインター、サイズ変更と複数のモニター、クリップボード(双方向のテキストと、自分のコンピューターからのファイル)、音、共有したドライブ、同じセッションへの再接続が使えます。KDEでは、メインのモニターのデスクトップがウィンドウより少し小さくなることがあり(幅が最大7ピクセル、高さが1ピクセル)、その細い縁は黒いままです。GPUがない場合、KWinは `/dev/udmabuf` を使ってソフトウェアで描画するため、自分のアカウントがそれを開ける必要があります。`ls -l /dev/udmabuf` でグループ(多くは `kvm`)を確認し、`sudo usermod -aG kvm $USER`(そのグループ名で)で自分を加えてから、サインアウトしてもう一度サインインしてください。

**sway**(1.12以降)：同じファイルに `sway` と書きます。画面、キーとポインター、サイズ変更と複数のモニター、クリップボード(双方向のテキストと、自分のコンピューターからのファイル)、音、共有したドライブ、同じセッションへの再接続が使えます。マウスポインターはGNOMEやKDEと同じく自分のコンピューターが描くので、くっきりしていて、手の動きにすぐついてきます。wlrootsを使うほかのコンポジターでも動くかもしれませんが、モニターは1つだけで、テストしているのはswayだけです。まだできないこと：RDPのログインでロックされたデスクトップを解除すること。

**自分のPlasmaまたはsway：**このコンピューターでKDE Plasmaまたはswayにすでにログインしている場合、セッションマネージャーはそのデスクトップをそのまま共有します。そのデスクトップ自身のモニターを使い、クライアントが拡大縮小します。このコンピューター自体の画面には操作がすべて表示されるので、その前にいる人は誰でも見たり操作したりできます。そのデスクトップがロックされている場合、PlasmaはRDPのログインでロックが解除されます。swayではロック画面が表示されるので、そこでパスワードを入力します。切断すると、接続したときにロックされていたKDEのデスクトップは再びロックされます。swayのデスクトップは自動ではロックされないので、コンピューターの前に誰かがいるかもしれない場合は、切断する前に自分でロックしてください。

**macOS**: 展開後、管理者として実行します。デーモン方式です。誰かがログインする前から動くMac全体で1つのサーバーで、
ログインウィンドウを表示し、同じ接続のままデスクトップまで続きます:

```sh
sudo bash ./install-daemon.sh
```

アプリを /Applications に、サーバーをrootのLaunchDaemonとして127.0.0.1:3388に、そのエージェントを
ログインウィンドウと各セッションのLaunchAgentとしてインストールします。次に、システム設定 > プライバシーとセキュリティで、
「画面とシステムオーディオの録画」と「アクセシビリティ」の両方で `freerdp-shadow-agent`
(/Applications/FreeRDP-Shadow.app/Contents/MacOS 内)を許可し、sudoなしの自分のユーザーでエージェントを再起動してください:
`launchctl kickstart -k gui/$(id -u)/io.github.congzhangzh.freerdp-shadow.agent`。この許可はログインウィンドウでも有効です。
ログ: /var/log/freerdp-shadow/。削除は
`sudo bash /Applications/FreeRDP-Shadow.app/Contents/Resources/uninstall-daemon.sh`
で行います(`--app` でアプリも、`--logs` でログも削除)。

rootなしで、自分のセッションだけを共有する場合: LaunchAgentアプリ。

```sh
cp -R FreeRDP-Shadow.app /Applications/
cp io.github.congzhangzh.freerdp-shadow.plist ~/Library/LaunchAgents/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/io.github.congzhangzh.freerdp-shadow.plist
```

次に、システム設定 > プライバシーとセキュリティで、「画面とシステムオーディオの録画」と「アクセシビリティ」の両方で
FreeRDP Shadowを許可し、再起動してください: `launchctl kickstart -k gui/$(id -u)/io.github.congzhangzh.freerdp-shadow`。

どちらも3388で待ち受けるので、どちらか一方だけをインストールしてください(アプリが待ち受けている間は `install-daemon.sh` が
拒否します。`launchctl bootout gui/$(id -u)/io.github.congzhangzh.freerdp-shadow` で止められます)。
どちらも私たちのDeveloper IDで署名され、Appleの公証を受けています。署名のない以前のリリースから更新すると、署名とともにサーバーの名前が変わったため、2つの許可をもう一度求めます。古いFreeRDP Shadowの項目を削除し(マイナスボタン)、新しいものを許可してください。同じ署名の以降の更新では、許可が保持されるはずです。

以前のリリースのLaunchAgentをすでに使っていますか？古い名前のまま動き続けます。新しい名前に移すには、古いものを止めて削除してから、上の`cp`と`bootstrap`の行を実行します: `launchctl bootout gui/$(id -u)/org.freerdp.shadow`、`rm ~/Library/LaunchAgents/org.freerdp.shadow.plist`。

各アーカイブの `README.txt` に、そのプラットフォームについてのすべてが書かれています。ログ、オプション、削除方法などです。

### 接続

3つとも127.0.0.1:3388でのみ待ち受けます。そのままにしておき、SSH経由でサーバーに接続してください
([サーバーの配備](#サーバーの配備-rdpをインターネットに公開しない)を参照):

```sh
ssh -N -L 13388:127.0.0.1:3388 user@host &
sdl-freerdp /v:127.0.0.1:13388 /u:user
```

RDP Kit Clientで127.0.0.1:13388を指定して接続することもできます。FreeRDP Webの場合、
`uvx rdp-kit-server install` で入れたLinuxホストにはWebゲートウェイが付いています。代わりに3390を転送してください
(`ssh -N -L 13390:127.0.0.1:3390 user@host`、ページのゲートウェイは127.0.0.1:13390)。WindowsとmacOSでは、
ホスト上で起動します(`websockify 127.0.0.1:3390 127.0.0.1:3388`)。
`freerdp-shadow-cli /codec-list` で、そのコンピューターにあるエンコーダーが表示され、
`/codec-first:software` または `/codec-first:hardware:<id>` で1つを選べます。使用中のエンコーダーはログに記録されます。例:
`AV1 encoder: Media Foundation 0 NVIDIA AV1 Encoder MFT (hardware, …), libaom as fallback`。

**AV2の画面：**クライアントがAV2を最初に求めたときだけAV2が使われます。そのときサーバーはQモード、qp 120でエンコードします(このリリースから。以前はqp 100のCQモードで、ぼやけて見えました)。フレームの種類ごとに画質が違うので、ほどほどのビットレートでも画面はくっきりしますが、変わったばかりの部分は、次のくっきりしたフレームまで数秒ぼやけて見えることがあります。どのフレームも同じ画質にするには(後からくっきりすることはなくなり、場面の切り替わりが少し柔らかくなります)、サーバーの `~/.config/freerdp/shadow/shadow.conf` に `FREERDP_SHADOW_CODEC=av2:fixed-qp:on` と書くか、`/codec:av2:fixed-qp:on` を付けて起動します。

**サーバーからのHEVC：**サーバーを `/gfx-hevc:i444`(または `i420`)で起動します。HEVCを最初に求めるクライアントがそれを受け取ります。RDP Kit Clientでは「グラフィックコーデック」をHEVC:i444,AV1(またはHEVC:i420,AV1)にします。SDLクライアントでは `/gfx:HEVC:i444` です。10ビットをデコードできるクライアント(このリリース以降の私たちのクライアント)には10ビット、それ以外には8ビットで、ソフトウェア(Kvazaar)でエンコードします。Macでは、4:2:0の8ビットはMac自身のハードウェアを使います。サーバーの `~/.config/freerdp/shadow/shadow.conf` に `FREERDP_SHADOW_CODEC=hevc:bit-depth:8` と書くと、すべてのクライアントに8ビットで送ります。

### できないこと

- **画面そのもののサイズのままです。** モニター、その解像度、スケールは、コンピューターの設定のままで、
  クライアントのウィンドウにはその画面が表示されます(ウィンドウのほうが小さければ縮小されます)。
  クライアント側の `/dynamic-resolution`、`/multimon` のレイアウト、HiDPIスケールは、ここでは何も変えません。
  これは誰かの自分のデスクトップの場合です。セッションマネージャーが始めるヘッドレスのセッションはクライアントに追従します(下記)。
- **モニターごとのウィンドウはSDLクライアントだけです。** Windowsは既定ですべてのモニターを共有します(`/monitors:<N>` で1つだけを共有。0がメインのモニター)。Macは1つのモニターを共有します。Linuxは既定で1つです。X11では `/monitors:all` ですべてを共有でき、GNOME(Mutter)のデスクトップは1つを共有し、ヘッドレスのGNOMEセッションはクライアントのモニターごとに1つずつ持ちます。サーバーが複数のモニターを共有しているとき、SDLクライアントは `/multimon` で各モニターをクライアントの画面ごとに別のウィンドウに表示します(サイズが違うときは上下または左右に黒い帯が付きます)。`/multimon` なしのとき、またFreeRDP WebとRDP Kit Clientでは、1つのウィンドウに並べて表示します。
- **FileVaultを有効にしたMacを再起動すると**、macOSの起動前にディスクのロック解除画面が出ます。これはどのRDPサーバーでも
  表示できません(計画的な再起動には `sudo fdesetup authrestart`)。LaunchAgentアプリはログイン後に起動し、
  デーモンはログインウィンドウを表示します。

**クライアントに追従するセッション：**GNOMEのLinuxでは、セッションマネージャーのヘッドレスのセッションがそうです。クライアントが送るモニターごとに1つずつ(最大16)、クライアントのウィンドウの大きさでモニターを持ち、ウィンドウの大きさを変えると追従します。GNOME 50以降では、クライアントの拡大率も使います(それより前は1.0)。接続中にモニターを抜き差しするとセッションも追従し、なくなったモニター上のウィンドウはほかのモニターへ移ります。セッションマネージャーは、KDE Plasmaとswayも起動できます(「デスクトップを選ぶ」を参照)。Windowsでは、独自のセッションはWindows標準のリモートデスクトップの機能で、Proエディションが必要です。

**LinuxサーバーでのUSB(プレビュー、実際のデバイスではまだ未確認。既定ではオフ)：** 接続中の利用者はUSBデバイスをこのコンピューターに貸し出せます。デバイスは、ここに挿したのと同じように現れます。許可するには、rootで次のコマンドを一度実行します。サーバーがカーネルの仮想USBホスト(vhci-hcd)を使えるようになります。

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

受け取るのは`FREERDP_SHADOW_USB_ALLOW`に書いたデバイスだけです(それぞれ`vid:pid`、16進数4桁ずつ、カンマ区切り)。「すべて」という指定はありません。表示専用の接続にはUSBはありません。Webカメラと音声デバイスはまだこの方法では使えません。サーバーの環境にある同じ名前の変数が、このファイルより優先されます。

## ビルド内容

| 成果物 | チャネル | 動作環境 |
|---|---|---|
| `sdl-freerdp`(FreeRDPのSDL3クライアント)。AV1(dav1d)とOpus対応。[RDP Kit Client](https://github.com/congzhangzh/rdp-kit-client)(`rdp-kit-client`、旧名freerdp-tk)とそのPythonも含みます | プレビュー: 当方のFreeRDPプレビュー版で、Webクライアントと同じものです(下記のピン留めを参照) | glibc 2.34以上とPulseAudioの `libpulse.so.0` を備えたLinux x86_64 / aarch64: RHEL/Rocky/Alma 9、Debian 12、Ubuntu 22.04、Fedora 35以降 |
| `sdl-freerdp.exe`。同じクライアントのWindows版で、RDP Kit ClientとそのPythonを含みます | プレビュー、同上 | Windows 10および11、x86_64とARM64 |
| `sdl-freerdp`。同じクライアントのmacOS版で、RDP Kit ClientとそのPythonを含みます | プレビュー、同上 | macOS 12以降、Apple Silicon(arm64)。Intel Macはもう対象外です(最後のリリース: 20261122.6) |
| FreeRDP Webクライアント(WebAssembly)と[freerdp-web](https://github.com/congzhangzh/freerdp-web)ページ | プレビュー: FreeRDPのmaster + オープン中のプルリクエスト(下記のピン留めを参照) | 最新のブラウザー(テスト済み: Chrome)。GitHub Pagesから配信されます |
| FreeRDPのシャドウサーバー(`freerdp-shadow-cli`)。Windowsには `freerdp-shadow-service`、Linuxにはセッションマネージャーまたはsystemdユーザーユニット、macOSにはLaunchDaemonとそのエージェント、またはLaunchAgentアプリが付きます: AV1(GPUまたはlibaom)、AV2、WindowsとmacOSではH.264、LinuxではVA-API対応のグラフィックカードによるH.264、音声 | プレビュー、同じFreeRDP | Windows 10および11のx86_64とARM64。glibc 2.34以上のLinux x86_64 / aarch64(GNOME、または任意のX11デスクトップ)。Apple SiliconのmacOS |
| xrdp + xorgxrdpのネイティブパッケージ(.deb / .rpm) | 安定版 | x86_64とARM64: Debian testing、13、12。Ubuntu 26.10、26.04、24.04。Fedora 45、44、43 |

## その他

このREADMEの残りの部分は、リリースのたびに変わるため、英語のみです:
ビルドとテスト([Build](build.md#build))、ピン留め([The pins at a glance](build.md#the-pins-at-a-glance))、
[Windowsクライアント](build.md#windows-client)、[Webクライアント](build.md#web-client-preview)、
[Linuxホストの詳細](install.md#linux-host)とその[セッションマネージャー](install.md#the-session-manager-runs-as-root)、
[xrdpパッケージ](install.md#xrdp-packages)、[性能](build.md#performance-on-different-hardware)。

## サーバーの配備: RDPをインターネットに公開しない

RDPサーバーは攻撃の標的になりやすく、特にxrdpは変更が速いです。
RDPのポート(3389、またはシャドウサーバーの3388)をネットワークに公開しないでください。サーバーはループバックインターフェースだけで待ち受けさせ、
SSH経由で接続します。SSHは、認証、鍵、ブルートフォース対策をすでに備えています:

```ini
; /etc/xrdp/xrdp.ini
port=tcp://.:3389          ; 127.0.0.1:3389 のみ
```

```sh
# クライアント側で
ssh -N -L 3389:127.0.0.1:3389 user@server &
sdl-freerdp /v:127.0.0.1:3389 /u:user
```

gnome-remote-desktopやその他のRDPサーバーにも、同じことが当てはまります。

## ライセンス

キット本体(スクリプト、ワークフロー、ドキュメント)は、Apache License 2.0でライセンスされています:
[LICENSE](../LICENSE)と[NOTICE](../NOTICE)を参照してください。

クライアントは、FreeRDP(Apache-2.0)、SDL3とSDL3_ttf(zlib)、FreeType(FTL)、OpenSSL(Apache-2.0)、
Opusとdav1d(BSD)、zlibとjansson(MIT系)を組み合わせています。各ライセンス文は、各アーカイブの
`licenses/` に入っています。

HEVCは特許の対象です。LinuxとWindowsのクライアントはFFmpeg(LGPL)でHEVCをソフトウェアでデコードします。それ以外では、HEVCはGPUまたはOSのコーデックを使います。商用で使う場合は、HEVCのライセンスをご自身で確認してください。

**GPL版のホスト(Linux x86_64)：**`freerdp-host-<version>-linux-x86_64-gpl.tar.xz` は同じサーバーにx265を加えたもので、x265は二つ目のHEVCエンコーダーとして、あれば優先して使われます。x265がGPLなので、このアーカイブは全体としてGPL-3.0です(中にLICENSE.GPL-3.0があります)。そのソースは同じリリースにあります(`gpl-source-*` のファイル)。通常のホストにGPLのコードはありません。x265を使いたいときだけ、こちらを選んでください。
