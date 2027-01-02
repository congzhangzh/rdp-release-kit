<p align="center"><img src="docs/media/logo.png" width="96" alt=""></p>
<h1 align="center">rdp-release-kit</h1>
<p align="center"><b>Vous ici, vous dans le nuage : un seul bureau.</b></p>

[English](README.md) · [日本語](README.ja.md) · **Français** · [中文](README.zh.md)

📖 **[Le manuel](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.fr.pdf)** : un seul livret pour les utilisateurs et les administrateurs, avec la sécurité et les performances. Aussi en [English](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.en.pdf) · [中文](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.zh.pdf) · [日本語](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-manual.ja.pdf).

🧭 **[Solution 1 : l’ordinateur de la maison](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.fr.pdf)** : atteindre son propre ordinateur, chez soi, depuis un portable ou un téléphone, étape par étape. Aussi en [English](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.en.pdf) · [中文](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.zh.pdf) · [繁體中文](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.zh-Hant.pdf) · [日本語](https://github.com/congzhangzh/freerdp-web/blob/main/web/manual/freerdp-all-in-one-solution-home.ja.pdf)

**Vos propres ordinateurs, à portée de main : une seule solution FreeRDP, du serveur au navigateur.** Gratuite, open source, et dont les éléments sont faits pour fonctionner ensemble :

- **Le serveur shadow** tourne sur l'ordinateur que vous voulez joindre : Linux, Windows ou Mac. Il montre le bureau de cet ordinateur, avec le son.
- **Le gestionnaire de sessions (sesman)** ouvre un ordinateur Linux à tous ceux qui l'utilisent : un seul port, et chacun arrive sur son propre bureau. Si vous le souhaitez, il en démarre un quand personne n'est connecté : GNOME, KDE Plasma, sway ou [Soul](https://congzhangzh.github.io/freerdp-web/soul.html), le nôtre.
- **La page web, [FreeRDP Web](https://congzhangzh.github.io/freerdp-web/),** c'est FreeRDP lui-même, qui tourne dans votre navigateur. Rien à installer là où vous êtes. Elle peut parler directement à notre serveur Linux ; pour Windows et Mac, il lui faut une petite passerelle.
- **L'application, RDP Kit Client,** pour Linux, Windows et Mac : vos connexions enregistrées dans une seule fenêtre.

Ceci est un projet communautaire indépendant. Il est construit sur [FreeRDP](https://github.com/FreeRDP/FreeRDP), mais ce n'est pas un projet officiel de FreeRDP ni de xrdp. Notre FreeRDP vient de [notre branche](https://github.com/congzhangzh/FreeRDP), dont les modifications sont en cours de proposition en amont. Chaque version est compilée publiquement, et l'origine de chaque fichier peut être vérifiée.

## En action

<table>
<tr>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#web-soul"><img src="docs/media/web-soul.webp" alt="Soul, notre propre bureau Linux, dans un navigateur"></a><br><b>Soul, notre propre bureau Linux, dans un navigateur</b></td>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#web-sesman-soul"><img src="docs/media/web-sesman-soul.webp" alt="Le gestionnaire de sessions : votre bureau vous attend"></a><br><b>Le gestionnaire de sessions : votre bureau vous attend</b></td>
</tr>
<tr>
<td width="50%"><a href="https://congzhangzh.github.io/freerdp-web/#windows-host"><img src="docs/media/windows-host.webp" alt="Windows, partagé par le serveur shadow"></a><br><b>Windows, partagé par le serveur shadow</b></td>
<td width="50%"><img src="docs/media/mac-host.webp" alt="L'écran d'un Mac"><br><b>L'écran d'un Mac</b></td>
</tr>
</table>

Cliquez sur un extrait pour voir tout le film ; [tous les films](https://congzhangzh.github.io/freerdp-web/#intro). Un script les enregistre, à partir des vrais programmes. Big Buck Bunny © Blender Foundation, CC BY 3.0 ; WebGL Aquarium © Google, BSD.

## Commencer

Il vous faut seulement [uv](https://docs.astral.sh/uv/), un petit installateur de programmes. Il apporte les bons fichiers pour votre système.

Sur l'ordinateur à joindre :

```sh
uvx rdp-kit-server@latest install     # installe et règle ; doctor vérifie, uninstall retire
uvx rdp-kit-server@latest link        # un lien pour votre navigateur
```

Là où vous êtes, l'application (ou ouvrez simplement le lien dans votre navigateur) :

```sh
uvx rdp-kit-client@latest
```

Tel qu'il est installé, le serveur n'écoute que sur son propre ordinateur, et vous entrez par SSH. Ne l'exposez jamais sur Internet. Le manuel montre les chemins d'accès, plusieurs utilisateurs, les mises à jour et votre propre hub. Sur un Mac, une version peut rester un moment sans fichiers pour Mac, et `@latest` ne trouve alors rien ; `uv tool install --upgrade rdp-kit-server` et `uv tool install --upgrade rdp-kit-client` prennent la plus récente qui en a.

## Autre chose ?

- **Quels systèmes, quels bureaux :** [ce qui fonctionne, et où](docs/install.fr.md#what-runs-where), GNU/Hurd compris.
- **Un ordinateur sans Internet, ou les fichiers eux-mêmes :** [la dernière version](https://github.com/congzhangzh/rdp-release-kit/releases/latest), et [Installer à la main](docs/install.fr.md).
- **Tous les détails des serveurs :** [serveur shadow](docs/install.fr.md#serveur-shadow--partager-lécran-de-cet-ordinateur), [gestionnaire de sessions](docs/install.md#the-session-manager-runs-as-root) (en anglais), [sans root](docs/install.md#the-user-unit-your-own-desktop-no-root) (en anglais).
- **xrdp,** une autre solution sous Linux, avec son propre écran de connexion : [les paquets xrdp](docs/install.md#xrdp-packages) (en anglais).
- **Comment le kit est construit et testé** (en anglais) : [compilation, versions épinglées, tests](docs/build.md), [versions](docs/RELEASE.md), [changements](CHANGELOG.md).
- **Une question ou un défaut :** [issues](https://github.com/congzhangzh/rdp-release-kit/issues).

## Licences

Le kit lui-même est sous licence Apache 2.0 : voir [LICENSE](LICENSE) et [NOTICE](NOTICE). Les éléments qu'il apporte, les brevets de HEVC et la version GPL : [Licences](docs/install.fr.md#licences).
