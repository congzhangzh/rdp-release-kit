#!/bin/bash
# The corresponding source of the LGPL code in the Linux host, as a release asset beside it:
#
#   build/lgpl-sources.sh <out dir>
#
# The Linux host's server (freerdp-shadow-cli, FreeRDP's KWin subsystem) contains code that
# wayland-scanner generates from two protocol files of KDE's plasma-wayland-protocols,
# fake-input.xml and zkde-screencast-unstable-v1.xml, which are LGPL-2.1-or-later; it is linked
# into the static server. So whoever downloads the Linux host finds, in the same release, that
# source: lgpl_source_names (build/lib.sh) names it, build-sdl3-client.sh writes the name into
# the host archive's NOTICE.
#
#   lgpl-source-plasma-wayland-protocols-<version>.tar.xz   KDE's release tarball, unchanged:
#                                                           the file fetch checked against its
#                                                           SHA-256 in sources.lock
#
# The rest of the server's source is the pinned FreeRDP commit (the archive's MANIFEST) and the
# kit's scripts, both public, so the server can be rebuilt against a changed library. Old
# lgpl-source-*.tar.xz in <out dir> are replaced.
set -euo pipefail
OUTDIR=${1:?usage: lgpl-sources.sh <out dir>}
KIT=$(cd "$(dirname "$0")/.." && pwd)
SOURCES=${SOURCES:-$HOME/.cache/rdp-release-kit/sources}
WORK=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-$HOME/tmp}}/lgpl-sources.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
unset CCACHE_DIR   # lib.sh would reset a ccache's statistics
export KIT SOURCES WORK
# shellcheck source=build/lib.sh
. "$KIT/build/lib.sh"

mkdir -p "$OUTDIR"
rm -f "$OUTDIR"/lgpl-source-*.tar.xz
name=$(lgpl_source_names)
file=$(fetch plasma-wayland-protocols)
[[ $file == *.tar.xz ]] || { echo "lgpl-sources.sh: $file is no .tar.xz" >&2; exit 1; }
cp "$file" "$OUTDIR/$name"
# the asset is the pinned tarball itself
echo "${SHA[plasma-wayland-protocols]}  $OUTDIR/$name" | sha256sum -c --quiet
echo "lgpl-sources.sh: $OUTDIR/$name ($(stat -c %s "$OUTDIR/$name") bytes)"
