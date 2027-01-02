<p align="center"><img src="docs/media/logo.png" width="96" alt=""></p>
<h1 align="center">rdp-release-kit</h1>
<p align="center"><b>你在这里，也在云端：同一个桌面。</b></p>

[English](README.md) · [日本語](README.ja.md) · [Français](README.fr.md) · **中文**

📖 **[手册](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.zh.pdf)**：一本小册子，写给用户和管理员，也讲安全和性能。其他语言：[English](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.en.pdf) · [日本語](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.ja.pdf) · [français](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.fr.pdf)。

🧭 **[方案 1：我家里的电脑](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.zh.pdf)**：用笔记本或手机连接自己家里的电脑，一步一步来。其他语言：[繁體中文](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.zh-Hant.pdf) · [English](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.en.pdf) · [日本語](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.ja.pdf) · [français](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.fr.pdf)。

**自己的电脑，触手可及：一套完整的 FreeRDP 方案，从服务器到浏览器**。免费、开源，各部分配合使用：

- **Shadow server** 运行在你想连接的电脑上：Linux、Windows 或 Mac。它共享那台电脑自己的桌面，带声音。
- **会话管理器**（sesman）让一台 Linux 电脑可以供它的每个用户使用：只用一个端口，每个人都进入自己的桌面。如果你愿意，没有人登录时它也能启动一个桌面：GNOME、KDE Plasma、sway，或我们自己的 [Soul](https://congzhangzh.github.io/freerdp-web/soul.html)。
- **网页** [FreeRDP Web](https://congzhangzh.github.io/freerdp-web/) 就是在你的浏览器里运行的 FreeRDP。你这边什么都不用安装。它可以直接连接我们的 Linux 服务器；连接 Windows 和 Mac 时，需要一个小网关。
- **应用 RDP Kit Client** 用于 Linux、Windows 和 Mac：把你保存的连接放在一个窗口里。

这是一个独立的社区项目。它基于 [FreeRDP](https://github.com/FreeRDP/FreeRDP) 构建，但不是 FreeRDP 或 xrdp 的官方项目。我们的 FreeRDP 来自[我们的分支](https://github.com/congzhangzh/FreeRDP)，其中的修改正在陆续提交给上游。每个版本都公开构建，每个文件的来源都可以核实。

## 看看实际效果

<table>
<tr>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#web-soul"><img src="docs/media/web-soul.webp" alt="浏览器里的 Soul，我们自己的 Linux 桌面"></a><br><b>浏览器里的 Soul，我们自己的 Linux 桌面</b></td>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#web-sesman-soul"><img src="docs/media/web-sesman-soul.webp" alt="会话管理器：你的桌面一直等着你"></a><br><b>会话管理器：你的桌面一直等着你</b></td>
</tr>
<tr>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#windows-host"><img src="docs/media/windows-host.webp" alt="Shadow server 共享的 Windows"></a><br><b>Shadow server 共享的 Windows</b></td>
<td width="50%"><img src="docs/media/mac-host.webp" alt="Mac 自己的屏幕"><br><b>Mac 自己的屏幕</b></td>
</tr>
</table>

点击片段观看完整影片；[全部影片](https://congzhangzh.github.io/freerdp-web/#intro)。它们由脚本录制，画面来自真实的程序。Big Buck Bunny © Blender Foundation，CC BY 3.0；WebGL Aquarium © Google，BSD。

## 开始

只需要 [uv](https://docs.astral.sh/uv/)，一个小巧的程序安装工具。它会为你的系统取来合适的文件。

在你想连接的电脑上：

```sh
uvx rdp-kit-server@latest install     # 安装并设置；doctor 检查，uninstall 卸载
uvx rdp-kit-server@latest link        # 给浏览器用的链接
```

在你面前的电脑上，用应用（或者直接在浏览器里打开那个链接）：

```sh
uvx rdp-kit-client@latest
```

安装后，服务器只在它自己的电脑上监听，你通过 SSH 进来。绝不要把它放到互联网上。各种连接方式、多个用户、更新和你自己的 hub，手册里都有。在 Mac 上，某个版本可能暂时没有 Mac 文件，这时 `@latest` 什么也找不到；`uv tool install --upgrade rdp-kit-server` 和 `uv tool install --upgrade rdp-kit-client` 会取来最新的、带 Mac 文件的版本。

## 需要别的？

- **支持哪些系统和桌面：**[哪里能运行什么](docs/install.zh.md#what-runs-where)，也包括 GNU/Hurd。
- **没有网络的电脑，或者需要文件本身**：[最新发布版](https://github.com/congzhangzh/rdp-release-kit/releases/latest)，以及[手动安装](docs/install.zh.md)。
- **服务器的全部细节**：[Shadow server](docs/install.zh.md#shadow-server共享这台电脑自己的屏幕)、[会话管理器](docs/install.md#the-session-manager-runs-as-root)（英文）、[不用 root](docs/install.md#the-user-unit-your-own-desktop-no-root)（英文）。
- **xrdp**，Linux 上的另一种方式，有自己的登录界面：[xrdp 软件包](docs/install.md#xrdp-packages)（英文）。
- **怎样构建和测试**（英文）：[构建、版本固定、测试](docs/build.md)，[发布](docs/RELEASE.md)，[变更](CHANGELOG.md)。
- **有问题或发现故障**：[issues](https://github.com/congzhangzh/rdp-release-kit/issues)。

## 许可证

本套件本身采用 Apache License 2.0 授权：见 [LICENSE](LICENSE) 和 [NOTICE](NOTICE)。它带来的各个部分、HEVC 的专利和 GPL 版：[许可证](docs/install.zh.md#许可证)。
