<p align="center"><img src="docs/media/logo.png" width="96" alt=""></p>
<h1 align="center">rdp-release-kit</h1>
<p align="center"><b>ここにいるあなた、クラウドにいるあなた：ひとつのデスクトップ。</b></p>

[English](README.md) · **日本語** · [Français](README.fr.md) · [中文](README.zh.md)

📖 **[マニュアル](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.ja.pdf)**: ユーザーと管理者のための一冊の小冊子。セキュリティと性能も扱います。ほかの言語: [English](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.en.pdf) · [中文](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.zh.pdf) · [français](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.fr.pdf)。

🧭 **[解決 1：自宅のコンピューター](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.ja.pdf)**: ノートパソコンやスマートフォンから自宅の自分のコンピューターへ、一歩ずつ。ほかの言語: [English](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.en.pdf) · [中文](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.zh.pdf) · [繁體中文](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.zh-Hant.pdf) · [français](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.fr.pdf)。

**自分のコンピューターを、いつでも手元に: サーバーからブラウザーまで、1つのFreeRDPソリューション。** 無料でオープンソース、すべてが組み合わせて使えるように作られています:

- **シャドウサーバー**は、接続したいコンピューター(Linux、Windows、Mac)で動きます。そのコンピューター自身のデスクトップを、音声付きで共有します。
- **セッションマネージャー**(sesman)は、1台のLinuxコンピューターを、それを使う全員が接続できるようにします。ポートは1つで、それぞれが自分のデスクトップに入ります。希望すれば、誰もログインしていないときにデスクトップを起動することもできます(GNOME、KDE Plasma、sway、または私たちの[Soul](https://congzhangzh.github.io/freerdp-web/soul.html))。
- **Webページ**の[FreeRDP Web](https://congzhangzh.github.io/freerdp-web/)は、ブラウザーの中で動くFreeRDPそのものです。手元のコンピューターには何もインストールしません。私たちのLinuxサーバーには直接つながります。WindowsとMacには、小さなゲートウェイが必要です。
- **アプリのRDP Kit Client**は、Linux、Windows、Mac用です。保存した接続を1つのウィンドウにまとめます。

これは独立したコミュニティのプロジェクトです。[FreeRDP](https://github.com/FreeRDP/FreeRDP)をもとに作られていますが、FreeRDPやxrdpの公式プロジェクトではありません。私たちのFreeRDPは[私たちのブランチ](https://github.com/congzhangzh/FreeRDP)からのもので、その変更は順次アップストリームに提案しています。どのバージョンも公開の場でビルドされ、各ファイルの出所を確認できます。

## 動く様子

<table>
<tr>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#web-soul"><img src="docs/media/web-soul.webp" alt="ブラウザーの中のSoul、私たちのLinuxデスクトップ"></a><br><b>ブラウザーの中のSoul、私たちのLinuxデスクトップ</b></td>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#web-sesman-soul"><img src="docs/media/web-sesman-soul.webp" alt="セッションマネージャー: デスクトップが待っていてくれる"></a><br><b>セッションマネージャー: デスクトップが待っていてくれる</b></td>
</tr>
<tr>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#windows-host"><img src="docs/media/windows-host.webp" alt="シャドウサーバーが共有するWindows"></a><br><b>シャドウサーバーが共有するWindows</b></td>
<td width="50%"><img src="docs/media/mac-host.webp" alt="Mac自身の画面"><br><b>Mac自身の画面</b></td>
</tr>
</table>

クリップをクリックすると全編が見られます。[すべての動画](https://congzhangzh.github.io/freerdp-web/#intro)。実際のプログラムをスクリプトが録画したものです。Big Buck Bunny © Blender Foundation、CC BY 3.0。WebGL Aquarium © Google、BSD。

## はじめる

必要なのは、小さなインストールツールの[uv](https://docs.astral.sh/uv/)だけです。お使いのシステムに合ったファイルを取得します。

接続したいコンピューターで:

```sh
uvx rdp-kit-server@latest install     # 設定します。doctor で確認、uninstall で削除
uvx rdp-kit-server@latest link        # ブラウザー用のリンク
```

手元のコンピューターで、アプリを使います(または、そのリンクをブラウザーで開くだけです):

```sh
uvx rdp-kit-client@latest
```

インストールしたままの状態では、サーバーは自分のコンピューターの中だけで待ち受け、SSHを通って接続します。決してインターネットに公開しないでください。接続のしかた、複数のユーザー、更新、自分のハブは、マニュアルで説明しています。Macでは、リリースにMac用のファイルがしばらく無いことがあり、そのとき `@latest` では何も見つかりません。`uv tool install --upgrade rdp-kit-server` と `uv tool install --upgrade rdp-kit-client` は、Mac用のファイルがある最新のものを取得します。

## ほかのことをしたいとき

- **対応するシステムとデスクトップ:** [どこで何が動くか](docs/install.ja.md#what-runs-where)(GNU/Hurdも)。
- **インターネットにつながらないコンピューター、またはファイルそのもの:** [最新リリース](https://github.com/congzhangzh/rdp-release-kit/releases/latest)と[手作業でのインストール](docs/install.ja.md)。
- **サーバーのすべての詳細:** [シャドウサーバー](docs/install.ja.md#シャドウサーバー-このコンピューターの画面そのものを共有する)、[セッションマネージャー](docs/install.md#the-session-manager-runs-as-root)(英語)、[rootなし](docs/install.md#the-user-unit-your-own-desktop-no-root)(英語)。
- **xrdp**(Linux向けのもう1つの方法。独自のログイン画面があります): [xrdpパッケージ](docs/install.md#xrdp-packages)(英語)。
- **ビルドとテスト**(英語): [ビルド、固定したバージョン、テスト](docs/build.md)、[リリース](docs/RELEASE.md)、[変更点](CHANGELOG.md)。
- **質問や不具合:** [issues](https://github.com/congzhangzh/rdp-release-kit/issues)。

## ライセンス

キット自体はApache License 2.0です。[LICENSE](LICENSE)と[NOTICE](NOTICE)をご覧ください。含まれる各部分、HEVCの特許、GPL版については[ライセンス](docs/install.ja.md#ライセンス)にあります。
