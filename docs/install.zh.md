# 手动安装与全部细节

[English](install.md) · [日本語](install.ja.md) · [Français](install.fr.md) · **中文**

**大多数人不需要这一页。**`uvx rdp-kit-server@latest install` 和 `uvx rdp-kit-client@latest` 会取来合适的文件并设置好，[手册](https://congzhangzh.github.io/freerdp-web/manual.html)里有说明。这一页写给没有网络的电脑、需要文件本身的人，以及想确切知道装了什么的人。

<a id="what-runs-where"></a>
## 哪里能运行什么

| 系统 | 连接到它（服务器） | 服务器能显示的桌面 | 从它连接出去（应用） | 状态 |
|---|---|---|---|---|
| **Linux**，x86_64 和 ARM64，glibc 2.34 或更新 | ✅ `uvx rdp-kit-server` | Wayland：GNOME 45、KDE Plasma（KWin 6.8）、sway 1.12 或更新，以及我们自己的 [Soul](https://congzhangzh.github.io/freerdp-web/soul.html)。X11：任何桌面 | ✅ `uvx rdp-kit-client` | 每次发布都有；x86_64 必须通过全部测试 |
| **Windows** 10、11 和 Server，x86_64 和 ARM64 | ✅ `uvx rdp-kit-server` | 电脑自己的桌面，包括登录界面 | ✅ `uvx rdp-kit-client` | 每次发布都有；在 Server 2025 和 ARM 版 Windows 11 上测试过 |
| **Mac**，Apple 芯片 | ✅ macOS 13 或更新 | 电脑自己的桌面，包括登录窗口 | ✅ macOS 12 或更新 | 有空闲的 Mac 构建机时发布；否则保留最近一次的文件 |
| **GNU/Hurd**，Debian，amd64 | ✅ shadow server，按[下面的步骤](#on-the-hurd)；会话管理器：还没有 | [Soul](https://congzhangzh.github.io/freerdp-web/soul.html)，一个用户、一个桌面 | 没试过 | 实验阶段：从源码编译，不在发布的文件里 |
| **iPhone、iPad** | – | – | 🧪 用我们的 FreeRDP 自己编译应用 | 不在 App Store 里 |
| **浏览器** | – | – | ✅ [网页](https://congzhangzh.github.io/freerdp-web/)，不用安装 | 用 Chrome 测试过；[其他浏览器缺什么](https://github.com/congzhangzh/freerdp-web/blob/main/docs/browsers.md)（英文） |

<a id="on-the-hurd"></a>
**在 Hurd 上，一步一步来。** 服务器和 Soul 在 Hurd 上能用，只需从源码编译一次。

1. 启动一台 Hurd 机器：[四种方法](https://github.com/congzhangzh/soul-os/blob/main/hurd/start/README.md)，每种只要一条命令。
2. 在里面编译 Wayland、wlroots、GTK 和 Soul Desktop：[清单](https://github.com/congzhangzh/soul-os/blob/main/hurd/README.md)。
3. 编译我们的服务器：给我们的 FreeRDP `release-20270101.6`（在那里试过的版本）打上两个 `freerdp-…` [补丁](https://github.com/congzhangzh/soul-os/tree/main/hurd/patches)，再运行 [`rdp/build.sh`](https://github.com/congzhangzh/soul-os/blob/main/hurd/rdp/build.sh)。
4. 建一个有密码的用户（这里叫 `soul`），用 `rdp/soul-rdp start` 启动该用户的桌面和服务器。
5. 用我们的应用或任何 RDP 客户端，以该用户连接 3388 端口。

```
# on a Linux computer with KVM and Docker or Podman: a Hurd machine
git clone https://github.com/congzhangzh/soul-os && cd soul-os/hurd/start && ./run.sh debootstrap
ssh -i out/key -p 2226 root@127.0.0.1
# in the Hurd, when everything is built (step 2 and 3), as root, for the user "soul"
rdp/soul-rdp start
# on the Linux computer, and leave it open: port 3388 of the Hurd; then connect to 127.0.0.1:3388
ssh -i out/key -p 2226 -N -L 3388:127.0.0.1:3388 root@127.0.0.1
```

你能得到：用密码登录、桌面、键盘输入、AV1 或 RemoteFX 画面，以及 PipeWire 运行时的声音。目前的限制：会话管理器在那里还不能运行，所以只有事先选定的一个用户、一个桌面；没有 H.264 和 AV2，没有文件和 USB；画面是 1280x720，按你的屏幕缩放。请用一台丢了也没关系的机器：它的内核在高负载下停过一次，磁盘也卡住过一次。（链接的页面是英文。）

## 下载

不需要手动下载任何东西：上面的两条命令会取来合适的文件。

- **服务器**：`uvx rdp-kit-server@latest install`。详见 [Shadow server](#shadow-server共享这台电脑自己的屏幕)和[会话管理器](install.md#the-session-manager-runs-as-root)。
- **网页**：[打开它](https://congzhangzh.github.io/freerdp-web/)。连接方法见 [freerdp-web](https://github.com/congzhangzh/freerdp-web#connect)（英文）。
- **应用**：`uvx rdp-kit-client@latest`。
- **文件本身**：[最新发布版](https://github.com/congzhangzh/rdp-release-kit/releases/latest)，其中有每个系统的表格、校验和，以及核实文件来源的方法。
- **xrdp**，Linux 上的另一种方式：[xrdp 软件包](install.md#xrdp-packages)。

**直接使用下载的文件**：
解压适合你平台的客户端，然后启动 `rdp-kit-client`（Windows：双击 `rdp-kit-client.cmd`；
macOS：双击解压后文件夹里的 `RDP Kit Client.app`，并让它留在那个文件夹里；macOS 会问一次是否打开从互联网下载的应用），即 RDP Kit Client，一个用来保存和打开连接的窗口；
它自带 Python 和 Tk，无需安装任何东西。旧名 `freerdp-tk`（`freerdp-tk.cmd`、`freerdp-tk.command`）仍然可用：
它会提示新名字，然后启动 `rdp-kit-client`。在 macOS 上，请在终端里运行 `.command` 文件：双击它们会被拒绝。也可以直接运行客户端：
`bin/sdl-freerdp /v:server /u:user`（Windows：`sdl-freerdp.exe`）。
发布说明中有每个平台的表格、校验和，以及如何验证文件来源。

<!-- camera-client -->
摄像头（客户端）：要共享这台电脑的摄像头，在 RDP Kit Client 中勾选“摄像头”，或在命令行加上 /dvc:rdpecam。需要 20261128.2 或更新版本的客户端：旧版客户端遇到这个选项会拒绝连接。
<!-- /camera-client -->

**USB 设备（预览，尚未在真实设备上试过）：** 连接期间，Linux、macOS 和 Windows 客户端可以把一个 USB 设备借给远程电脑使用：在 RDP Kit Client 的“USB 设备（预览）”列表里勾选它，或在命令行加上 `/usb:id:<vid>:<pid>`（`lsusb` 会显示这两个编号）。你不选择，就什么都不共享。在 Linux 上，客户端需要对这个设备的写权限：以 root 身份为这一个设备加一条规则（只需一次），然后重新插拔设备：`echo 'SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="<vid>", ATTR{idProduct}=="<pid>", TAG+="uaccess"' | sudo tee /etc/udev/rules.d/70-freerdp-usb-<vid>-<pid>.rules && sudo udevadm control --reload`。在 Mac 上，macOS 自己正在用的设备（比如 U 盘）需要连接以管理员身份运行。RDP Kit Client 会先问你，然后 macOS 会要你输入密码；这个连接期间，整个客户端都以管理员（root）身份运行。在终端里，在解压后的文件夹中：`sudo bin/sdl-freerdp /v:<server> /u:<user> /usb:id:<vid>:<pid>`（只有这个连接以 root 运行，RDP Kit Client 窗口不是）。**在 Windows 上**，要先用免费工具 Zadig（https://zadig.akeo.ie）给这个设备装上 WinUSB 驱动（每个设备只需一次），客户端才能使用它：插入设备，运行 Zadig（它会请求管理员权限），选择 Options → List All Devices，选中你的设备（确认“USB ID”显示的是它的 `<vid> <pid>`），驱动选 WinUSB，然后点击 Replace Driver。⚠️ **之后这个设备就不再使用它原来的 Windows 驱动：**在这台电脑上，U 盘不再显示为磁盘，打印机或手机也不能再用它们自己的软件，直到你把驱动换回来。Zadig 会列出所有设备，所以千万不要选你的键盘、鼠标、集线器，或者 Windows 所在的磁盘。换回驱动的方法：打开“设备管理器”，右键点击这个设备（在“通用串行总线设备”下），选择“卸载设备”，勾选“尝试删除此设备的驱动程序”，然后拔下设备再重新插入；Windows 会装回它自己的驱动。请在连接之前插入设备：Windows 客户端看不到会话期间才插入的设备。Windows 自带的远程桌面可以接收 USB；我们的 Linux 服务器也可以，需要它的管理员打开（见“Linux 服务器上的 USB”）。**在浏览器里：**在 Chrome 或 Edge 中，网页也可以共享 USB 设备：连接之前点击“共享 USB 设备（预览）”，然后在浏览器的列表里选择它。网页不能共享 U 盘、键盘、鼠标、安全密钥、摄像头或声音设备；串口适配器、开发板和打印机可以。在 Windows 上，设备需要 WinUSB（Zadig，见上文）；在 Linux 上，需要和客户端相同的规则。

**Windows 上不用 Zadig：usbipd-win。** 如果你安装免费程序 usbipd-win（由它自己的作者提供，不属于本 kit），设备会保留它原来的 Windows 驱动，也不需要 Zadig。以管理员身份（在 PowerShell 或终端里）做一次：用 `winget install usbipd` 安装它，然后用 `usbipd bind --busid <busid>` 共享这个设备（`usbipd list` 会显示 busid）。这个设备在这台电脑上照常可用；只有在会话中借出时才会被取走，断开后就会回来。安装了 usbipd-win 时，RDP Kit Client 会自动使用它。⚠️ **usbipd-win 会让本地网络上的其他电脑取走已共享的设备**，所以请关闭它的防火墙规则；RDP Kit Client 不需要这条规则：`Disable-NetFirewallRule -DisplayName usbipd`。如果你也在 WSL 中使用 usbipd-win，请保留这条规则，并且只共享你确实要共享的设备。勾选设备后，RDP Kit Client 会自己完成这些步骤，每一步之前都先问你：安装 usbipd-win、限制为只有这台电脑、共享设备。Windows 会要求管理员权限。设备会一直保持共享，直到运行 `usbipd unbind --busid <busid>`。

**UDP（可选）：** 在 RDP Kit Client 里勾选“服务器支持时使用 UDP”，或加上 `/multitransport:udp`，就能在直接连接时对提供 UDP 的服务器使用 RDP 的 UDP 传输（Windows 自带的远程桌面，或用 `--enable-udp` 安装的我们的服务器）。客户端默认只用 TCP。

如果要共享一台电脑自己的屏幕（Windows、Linux 或 Mac），请下载它的
`freerdp-host-*` 压缩包：见 [Shadow server：共享这台电脑自己的屏幕](#shadow-server共享这台电脑自己的屏幕)。

## Shadow server：共享这台电脑自己的屏幕

这是本套件的第一个产品，也是测试最充分的一个。FreeRDP 的 shadow server 会共享电脑当前已经显示的屏幕，
也就是正在使用它的人的桌面，任何 RDP 客户端都可以连接：
本套件的 FreeRDP 客户端和 RDP Kit Client、浏览器中的 FreeRDP Web，或 Windows 自带的远程桌面连接。
它的用法类似 VNC 或远程协助，但走的是 RDP，画面采用 AV1 4:2:0，
如果显卡带有 AV1 编码器，就在显卡上编码。在 Linux 上，
会话管理器还可以为每个用户启动一个桌面，见[会话管理器](install.md#the-session-manager-runs-as-root)。

| | Windows（优先） | Linux | macOS（Apple Silicon） |
|---|---|---|---|
| 文件 | `freerdp-host-<version>-windows-x86_64.zip`、`-windows-aarch64.zip` | `freerdp-host-<version>-linux-x86_64.tar.xz`、`-linux-aarch64.tar.xz` | `freerdp-host-<version>-macos-arm64.zip` |
| 运行方式 | Windows 服务 `freerdp-shadow-service`，以 SYSTEM 身份在控制台会话中运行服务器：登录界面和锁屏界面、UAC 提示以及 Ctrl+Alt+Del 也能共享 | [会话管理器](install.md#the-session-manager-runs-as-root) `freerdp-shadow-sesman`：以 root 身份运行的系统服务，把每个用户交给其自己 GNOME 会话（Mutter，Wayland 或 X11）里的 shadow server，并为没有 GNOME 会话的用户启动一个无显示器的 GNOME；不用 root 时，也可以用你所在桌面会话里的 systemd [用户单元](install.md#the-user-unit-your-own-desktop-no-root) `freerdp-shadow.service`：GNOME，或任何其他 X11 桌面 | 以 root 运行的 LaunchDaemon `io.github.congzhangzh.freerdp-shadow.daemon`，加上在控制台会话里运行的代理（`freerdp-shadow-agent`）：先是登录窗口，然后是你的桌面，始终是同一个连接；不用 root 时，也可以用在你的登录会话中运行的 LaunchAgent（`FreeRDP-Shadow.app`） |
| AV1 4:2:0 | 显卡带有 AV1 编码器时，通过 Media Foundation 在显卡上编码（已测试：NVIDIA 笔记本 GPU），否则使用 libaom | 通过 VA-API 在显卡上编码（尚未在真实 GPU 上验证），否则使用 libaom | libaom（没有 Apple 芯片能编码 AV1） |
| 其他 | AV2（libavm）、Media Foundation 提供的 H.264 AVC420（供不支持 AV1 的客户端使用）、电脑的声音 | AV2、会话的声音（PipeWire）、通过 libei 输入按键 | AV2、VideoToolbox 提供的 H.264 和 HEVC（HEVC：服务器 `/gfx-hevc:i420`；客户端为 FreeRDP Web，在额外选项中填 `/gfx:HEVC:i420,AVC420`）、Mac 的声音 |
| 登录 | Windows 账户（网络级别身份验证） | 你自己的账户（PAM，通过 TLS）：会话管理器把你交给你自己的 GNOME；用户单元只接受桌面的所有者 | 本机的 macOS 账户（PAM，通过 TLS）：通过守护进程时，在登录窗口可以是除 root 以外的任何本机用户（之后像坐在 Mac 前一样在登录窗口登录），或者是控制台上的用户；LaunchAgent 只接受它自己的用户 |
| 摄像头 | 摄像头（Windows）：已连接客户端的摄像头会以“FreeRDP Camera”出现在 Windows 应用中。需要 Windows 11 或 Windows Server 2025（版本号 22000 或更高）；Windows Server 2022 不支持虚拟摄像头。同一时间只用一个客户端的摄像头，即最先共享的那个；只读客户端不能共享。只有应用在读取虚拟摄像头时，客户端的摄像头才会开启。如果服务器上的应用看不到摄像头，请在“设置 > 隐私和安全性 > 摄像头”中打开“摄像头访问”和“允许桌面应用访问你的摄像头”。 | 摄像头（Linux 服务器）：已连接客户端的摄像头会以“FreeRDP Camera”出现在这台电脑的应用中。需要你的发行版提供的 v4l2loopback 模块，并以这个名字加载；命令见压缩包里的 README.txt。只有应用在读取时，客户端的摄像头才会开启（需要 v4l2loopback 0.13 或更高；使用 Ubuntu 24.04 的 0.12.7 时，客户端连接期间摄像头一直开启）。同一时间只用一个客户端的摄像头；只读客户端不能共享。 | 摄像头（macOS 服务器）：需要签名版本，目前尚未发布；此版本的服务器没有摄像头。macOS 客户端的摄像头可以使用。 |
| 驱动器 | 暂不支持 | 客户端共享的文件夹在连接期间出现在 `~/RemoteDrives/<名字>`（预览；需要 `fuse3`） | 暂不支持 |
| 每次发布都在 CI 中测试 | Windows Server 2025（x86_64）和 Windows 11 on ARM：AV1、Windows 登录、Ctrl+Alt+Del、锁屏界面、双显示器（x86_64）、FreeRDP Web | x86_64 和 ARM64 上的 GNOME 无显示器会话和 Xfce：会话管理器（已登录的和无显示器的 GNOME）、用户单元、AV1、AV2、按键、声音、拒绝其他账户 | GitHub 的 macOS runner：针对 LaunchAgent 的一次 AV1 会话和一次 AV2 会话，以及按下文安装的守护进程（runner 无法显示登录窗口） |

`<version>` 是这个发布自己的编号（例如 20261128.3）：同一发布里的每个下载都带这个编号，FreeRDP 自己的版本写在包内的 MANIFEST 里。

### 安装

**Windows**，在管理员的 PowerShell 中，在解压后的文件夹里：

```powershell
.\freerdp-shadow-service.exe install --allow-sas -- /bind-address:127.0.0.1 /port:3388 /gfx-av1 /gfx-av2 -gfx-avc444
```

它会立即启动，并随 Windows 一起启动，端口为 3388：shadow server 在所有系统上都监听 3388，
因此 3389 留给 Windows 自带的远程桌面。只用 AV1：用 `/gfx-av2:off` 代替 `/gfx-av2`。
`--allow-sas` 让服务可以发送 Ctrl+Alt+Del（即策略 SoftwareSASGeneration）；
如果不想要这个功能，就不要加它。用 `.\freerdp-shadow-service.exe uninstall` 卸载，
同时会把该策略恢复成安装时的状态。不使用服务、只共享已登录用户的桌面：
`.\freerdp-shadow-cli.exe /bind-address:127.0.0.1 /port:3388 /gfx-av1 /gfx-av2`。

**Linux**（GNOME），以 root 身份：会话管理器。一个服务为这台电脑的所有用户服务，在任何人登录之前就已运行；
没有 GNOME 会话的用户可以得到一个无显示器的 GNOME（详情见 [The session manager](install.md#the-session-manager-runs-as-root)）：

```sh
sudo tar -xJf freerdp-host-*-linux-$(uname -m).tar.xz -C /opt
sudo mv /opt/freerdp-host-*-linux-$(uname -m) /opt/freerdp-host
sudo chown -R root:root /opt/freerdp-host
sudo cp /opt/freerdp-host/freerdp-shadow-sesman.service /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now freerdp-shadow-sesman.service
```

不用 root，或在其他 X11 桌面上：用户单元，以你自己的身份，在你想共享的桌面会话中（详情见
[The user unit](install.md#the-user-unit-your-own-desktop-no-root)）：

```sh
tar -xJf freerdp-host-*-linux-$(uname -m).tar.xz
mkdir -p ~/.local/opt ~/.config/systemd/user
mv freerdp-host-*-linux-$(uname -m) ~/.local/opt/freerdp-host
cp ~/.local/opt/freerdp-host/freerdp-shadow.service ~/.config/systemd/user/
systemctl --user daemon-reload && systemctl --user enable --now freerdp-shadow.service
```

两者都监听 3388：二选一安装。

**已锁定的桌面：**如果你的 GNOME 或 KDE Plasma 桌面已锁定，用你账户的密码通过 RDP 登录会把它解锁，你只需要输入一次密码。这时这台电脑自己的屏幕也会显示解锁后的桌面：坐在它前面的任何人都能看到并使用它。断开连接后它会重新锁定。

**GNOME 51：登录到已锁定的桌面后，打字没有反应。** 打字前先在窗口里点一下；如果“活动概览”打开了，再点一下。这是 GNOME 51 的已知问题。

**服务器上的屏幕：**在 GNOME 的虚拟屏幕上，每个连接可以选择如何处理会话的屏幕：自动、新建屏幕，或保留服务器的屏幕（`/screens-on-server:auto|make|keep`；在 RDP Kit Client 中是“服务器上的屏幕”）。新建屏幕会移除多余的屏幕，上面的窗口会移到留下的屏幕。屏幕属于创建它们的设备：第一台设备还连着时，第二台设备不会改动它们。

**选择你的桌面：**会话管理器为你启动的会话默认是 GNOME，除非你选择别的：在文件 `~/.config/freerdp/sesman/desktop` 中写入 `plasma`、`sway`（或 `gnome`）（`mkdir -p ~/.config/freerdp/sesman && echo plasma > ~/.config/freerdp/sesman/desktop`），你的下一个新会话就会使用它。**KDE Plasma**（KWin 6.8 或更新）支持画面、键盘和鼠标、调整大小和多个显示器、剪贴板（双向文字；用我们的 Linux 客户端还可以双向复制文件，以及复制会话里的图片）、声音、你共享的驱动器，以及重新连接到同一个会话。使用 KDE 时，主显示器的桌面可能比你的窗口略小：最多窄 7 个像素、矮 1 个像素，那条细边保持黑色。没有 GPU 时，KWin 通过 `/dev/udmabuf` 用软件绘制，你的账户必须能打开它：`ls -l /dev/udmabuf` 会显示它的用户组（通常是 `kvm`）；用 `sudo usermod -aG kvm $USER`（换成那个组的名字）把自己加进去，然后注销再重新登录。

**sway**（1.12 或更新）：在同一个文件里写 `sway`。它支持画面、键盘和鼠标、调整大小和多个显示器、剪贴板（双向文字；用我们的 Linux 客户端还可以双向复制文件，以及复制会话里的图片）、声音、你共享的驱动器，以及重新连接到同一个会话。鼠标指针由你自己的电脑来画，和 GNOME、KDE 上一样，所以它清晰、跟手；用较旧的 sway 时，它可能是画面的一部分。其他基于 wlroots 的合成器也许也能用，但只有一个显示器，而且只有 sway 经过测试。暂时还不支持：用 RDP 登录解锁已锁定的桌面。

**你自己的 Plasma 或 sway：**如果你已经在这台电脑上登录了 KDE Plasma 或 sway，会话管理器会按原样共享那个桌面：用它自己的显示器，由你的客户端缩放。这台电脑自己的屏幕会显示你做的一切，坐在它前面的任何人都能看到并使用。如果那个桌面已锁定，RDP 登录会解锁 Plasma；在 sway 上，你会看到它的锁屏，并在那里输入密码。断开连接时，连接时已锁定的 KDE 桌面会重新锁定。sway 桌面不会替你锁定，所以如果可能有人在那台电脑前，请在断开之前自己锁定它。

**macOS**，解压之后，以管理员身份：守护进程方式。整台 Mac 一个服务器，在任何人登录之前就已运行：
它显示登录窗口，并在同一个连接里跟着你进入桌面：

```sh
sudo bash ./install-daemon.sh
```

它把应用装到 /Applications，把服务器作为 root 的 LaunchDaemon 运行在 127.0.0.1:3388，
并把它的代理作为 LaunchAgent 运行在登录窗口和每个会话中。然后在“系统设置 > 隐私与安全性”中，同时在
“屏幕与系统音频录制”和“辅助功能”下允许 `freerdp-shadow-agent`（在 /Applications/FreeRDP-Shadow.app/Contents/MacOS 中），
然后以你自己的身份（不用 sudo）重启代理：`launchctl kickstart -k gui/$(id -u)/io.github.congzhangzh.freerdp-shadow.agent`。这个授权在登录窗口也有效。日志：/var/log/freerdp-shadow/。用
`sudo bash /Applications/FreeRDP-Shadow.app/Contents/Resources/uninstall-daemon.sh`
卸载
（`--app` 同时删除应用，`--logs` 删除日志）。

不用 root、只共享你自己的会话：LaunchAgent 应用。

```sh
cp -R FreeRDP-Shadow.app /Applications/
cp io.github.congzhangzh.freerdp-shadow.plist ~/Library/LaunchAgents/
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/io.github.congzhangzh.freerdp-shadow.plist
```

然后在“系统设置 > 隐私与安全性”中，同时在“屏幕与系统音频录制”和“辅助功能”下允许 FreeRDP Shadow，并重启它：
`launchctl kickstart -k gui/$(id -u)/io.github.congzhangzh.freerdp-shadow`。

两者都监听 3388：二选一安装（应用在监听时 `install-daemon.sh` 会拒绝；
`launchctl bootout gui/$(id -u)/io.github.congzhangzh.freerdp-shadow` 可以停掉它）。两者都用我们的 Developer ID 签名，并经过 Apple 公证。从较早的未签名版本更新时，会再询问一次这两项权限，因为服务器的名字随签名改变了：先删除旧的 FreeRDP Shadow 条目（减号按钮），再允许新的。之后以同样方式签名的更新应当会保留它们。

已经在用较早版本的 LaunchAgent？它会以旧名字继续工作。要换成新的，先停止并删除旧的，再运行上面的 `cp` 和 `bootstrap` 两行：`launchctl bootout gui/$(id -u)/org.freerdp.shadow` 和 `rm ~/Library/LaunchAgents/org.freerdp.shadow.plist`。

每个压缩包里的 `README.txt` 都有该平台的完整说明：日志、选项、卸载。

### 连接

三者都只监听 127.0.0.1:3388。请保持这样，并通过 SSH 访问服务器（见
[部署服务器：不要让 RDP 暴露在互联网上](#部署服务器不要让-rdp-暴露在互联网上)）：

```sh
ssh -N -L 13388:127.0.0.1:3388 user@host &
sdl-freerdp /v:127.0.0.1:13388 /u:user
```

或者在 RDP Kit Client 中使用 127.0.0.1:13388。对于 FreeRDP Web，用
`uvx rdp-kit-server install` 安装的 Linux 主机自带网页网关：改为转发 3390
（`ssh -N -L 13390:127.0.0.1:3390 user@host`，页面里的网关填 127.0.0.1:13390）。在 Windows 和 macOS 上，
请在主机上启动一个（`websockify 127.0.0.1:3390 127.0.0.1:3388`）。
`freerdp-shadow-cli /codec-list` 会列出这台电脑拥有的编码器，
`/codec-first:software` 或 `/codec-first:hardware:<id>` 可以选定其中一个。日志会写出正在使用的编码器，
例如 `AV1 encoder: Media Foundation 0 NVIDIA AV1 Encoder MFT (hardware, …), libaom as fallback`。

**AV2 的画面：**只有客户端把 AV2 放在第一位时才会用 AV2。这时服务器用 Q 模式、qp 120 编码（从这个版本起；以前是 qp 100 的 CQ 模式，看起来比较模糊）。每种帧有各自的画质：在适中的码率下画面保持清晰，但刚变化的区域可能会模糊几秒，直到下一个更清晰的帧。如果想让每一帧画质相同（不会过一会儿才变清楚；画面切换时稍微软一点），请在服务器的 `~/.config/freerdp/shadow/shadow.conf` 里写 `FREERDP_SHADOW_CODEC=av2:fixed-qp:on`，或者用 `/codec:av2:fixed-qp:on` 启动它。

**服务器发送 HEVC：**用 `/gfx-hevc:i444`（或 `i420`）启动服务器。把 HEVC 放在第一位的客户端就会收到它：在 RDP Kit Client 里把“图形编解码器”设为 HEVC:i444,AV1（或 HEVC:i420,AV1）；在 SDL 客户端里用 `/gfx:HEVC:i444`。能解码 10 位的客户端（从这个版本起我们自己的客户端都可以）收到 10 位，其他客户端收到 8 位，用软件（Kvazaar）编码；在 Mac 上，4:2:0 8 位使用 Mac 自己的硬件。在服务器的 `~/.config/freerdp/shadow/shadow.conf` 里写 `FREERDP_SHADOW_CODEC=hevc:bit-depth:8`，就对所有客户端都发 8 位。

### 它不做什么

- **保持屏幕自身的大小。** 显示器、它们的分辨率和缩放比例都保持电脑原样，
  客户端的窗口显示的就是那块屏幕，如果窗口较小则会缩小显示。
  客户端的 `/dynamic-resolution`、`/multimon` 布局和 HiDPI 缩放在这里都不起作用。
  这里说的是某人自己的桌面；会话管理器启动的无头会话会跟随客户端（见下文）。
- **每个显示器一个窗口，只有 SDL 客户端支持。** Windows 默认共享所有显示器（`/monitors:<N>` 只共享其中一个，0 是主显示器）。Mac 只共享一个显示器。Linux 默认共享一个：在 X11 上用 `/monitors:all` 可以全部共享，GNOME（Mutter）桌面只共享一个，无头 GNOME 会话则每个客户端显示器各有一个。服务器共享多个显示器时，SDL 客户端加 `/multimon` 会把每个显示器放进客户端一个屏幕上的单独窗口（尺寸不同时加黑边）；不加 `/multimon`，以及在 FreeRDP Web 和 RDP Kit Client 里，它们在一个窗口里并排显示。
- **开启了 FileVault 的 Mac 重启后**，会在 macOS 启动之前显示磁盘解锁界面：任何 RDP 服务器都无法显示它
  （计划内的重启用 `sudo fdesetup authrestart`）。LaunchAgent 应用要在你登录之后才启动；守护进程会显示登录窗口。

**跟随客户端的会话：**在装有 GNOME 的 Linux 上，会话管理器的无头会话就是这样。客户端发来几个显示器，它就有几个（最多 16 个），大小跟客户端的窗口一致，调整窗口大小时也会跟着变；在 GNOME 50 及更新版本上还会使用客户端的缩放比例（更早的版本为 1.0）。连接期间拔掉或插上显示器，会话会跟着变化；被拔掉的显示器上的窗口会移到其他显示器上。会话管理器也能启动 KDE Plasma 和 sway（见“选择你的桌面”）。在 Windows 上，独立的会话由 Windows 自带的远程桌面提供，需要 Pro 版。

**Linux 服务器上的 USB（预览，尚未在真实设备上试过；默认关闭）：** 已连接的用户可以把一个 USB 设备借给这台电脑，它会像插在本机上一样出现。要允许它，请以 root 身份运行一次下面的命令：它让服务器可以使用内核的虚拟 USB 主机（vhci-hcd）。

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

只接收 `FREERDP_SHADOW_USB_ALLOW` 里列出的设备（每个是 `vid:pid`，各四位十六进制，用逗号分隔）；没有“全部”这个选项。仅查看的连接没有 USB。摄像头和声音设备暂时还不能这样使用。服务器环境里的同名变量优先于这个文件。

## 构建内容

| 产物 | 渠道 | 运行平台 |
|---|---|---|
| `sdl-freerdp`（FreeRDP 的 SDL3 客户端），带 AV1（dav1d）和 Opus，另有 [RDP Kit Client](https://github.com/congzhangzh/rdp-kit-client)（`rdp-kit-client`，原名 freerdp-tk）及其 Python | 预览版：我们的 FreeRDP 预览版，与网页客户端相同（见下面的版本固定） | Linux x86_64 / aarch64，glibc ≥ 2.34 且有 PulseAudio 的 `libpulse.so.0`：RHEL/Rocky/Alma 9、Debian 12、Ubuntu 22.04、Fedora 35 及更新版本 |
| `sdl-freerdp.exe`，Windows 版的同一个客户端，带 RDP Kit Client 及其 Python | 预览版，同上 | Windows 10 和 11，x86_64 和 ARM64 |
| `sdl-freerdp`，macOS 版的同一个客户端，带 RDP Kit Client 及其 Python | 预览版，同上 | macOS 12 及更新版本，Apple Silicon（arm64）；不再支持 Intel Mac（最后一个版本：20261122.6） |
| FreeRDP 网页客户端（WebAssembly），带 [freerdp-web](https://github.com/congzhangzh/freerdp-web) 页面 | 预览版：FreeRDP master + 尚未合并的 pull request（见下面的版本固定） | 较新的浏览器（已测试：Chrome）；由 GitHub Pages 提供 |
| FreeRDP 的 shadow server（`freerdp-shadow-cli`），Windows 上带 `freerdp-shadow-service`，Linux 上是会话管理器或 systemd 用户单元，macOS 上是 LaunchDaemon 及其代理，或 LaunchAgent 应用：AV1（GPU 或 libaom）、AV2、Windows 和 macOS 上的 H.264，Linux 上由支持 VA-API 的显卡提供的 H.264、声音 | 预览版，同样的 FreeRDP | Windows 10 和 11 x86_64 和 ARM64；Linux x86_64 / aarch64，glibc ≥ 2.34（GNOME，或任何 X11 桌面）；Apple Silicon 上的 macOS |
| xrdp + xorgxrdp 原生软件包（.deb / .rpm） | 稳定版 | x86_64 和 ARM64：Debian testing、13、12；Ubuntu 26.10、26.04、24.04；Fedora 45、44、43 |

## 更多

本 README 的其余部分只有英文，因为它每次发布都会变化：
构建与测试（[Build](build.md#build)）、版本固定（[The pins at a glance](build.md#the-pins-at-a-glance)）、
[Windows 客户端](build.md#windows-client)、[网页客户端](build.md#web-client-preview)、
[Linux 主机详解](install.md#linux-host)及其[会话管理器](install.md#the-session-manager-runs-as-root)、
[xrdp 软件包](install.md#xrdp-packages)和[不同硬件上的性能](build.md#performance-on-different-hardware)。

## 部署服务器：不要让 RDP 暴露在互联网上

RDP 服务器经常成为攻击目标，尤其是 xrdp 变化很快。
不要把 RDP 端口（3389，或 shadow server 的 3388）暴露到网络上。让服务器只监听环回接口，
并通过 SSH 访问它，SSH 本身已经处理了身份验证、密钥和暴力破解防护：

```ini
; /etc/xrdp/xrdp.ini
port=tcp://.:3389          ; 仅 127.0.0.1:3389
```

```sh
# 在客户端上
ssh -N -L 3389:127.0.0.1:3389 user@server &
sdl-freerdp /v:127.0.0.1:3389 /u:user
```

gnome-remote-desktop 和任何其他 RDP 服务器也是同样的做法。

## 许可证

本套件本身（它的脚本、工作流和文档）采用 Apache License 2.0 授权：
见 [LICENSE](../LICENSE) 和 [NOTICE](../NOTICE)。

客户端组合了 FreeRDP（Apache-2.0）、SDL3 和 SDL3_ttf（zlib）、
FreeType（FTL）、OpenSSL（Apache-2.0）、Opus 和 dav1d（BSD）、zlib 和
jansson（MIT 风格）。它们的许可证文本在每个压缩包的
`licenses/` 目录下。

HEVC 受专利保护。Linux 和 Windows 客户端用 FFmpeg（LGPL）以软件方式解码 HEVC；其他情况下，HEVC 使用你的显卡或操作系统自带的编解码器。商业用户请自行确认 HEVC 的授权。

**GPL 版服务器（Linux x86_64）：**`freerdp-host-<version>-linux-x86_64-gpl.tar.xz` 是同一个服务器，多了 x265，这是第二个 HEVC 编码器，有它时优先使用。因为 x265 是 GPL，这个压缩包整体使用 GPL-3.0（里面有 LICENSE.GPL-3.0），它的源码在同一个版本里（`gpl-source-*` 文件）。普通的服务器不含 GPL 代码；只有想用 x265 时才选这个。
