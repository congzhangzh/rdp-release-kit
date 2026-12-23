#!/bin/bash
# rdp-kit-server's wheels with hosts that are in no kit release (.github/workflows/server-hosts-branch.yml):
#
#   test/server-hosts-wheels.sh <a checkout of rdp-kit-server> <folder with freerdp-host-*.zip> <a kit release>
#
# The wheels go to <checkout>/dist, one for each host in the folder. The checkout's server.lock is rewritten to
# pin these files (after the wheel is built: its version comes from git, a changed file would show in it). The
# release's name stands in the wheel only because it needs one: the hosts are not that release's.
set -euo pipefail
SERVER=$(cd "$1" && pwd); HOSTS=$(cd "$2" && pwd); KIT=$3
cd "$SERVER"
uv build --quiet
{ sed '/^$/,$d' server.lock; echo; echo "# release $KIT"; (cd "$HOSTS" && sha256sum freerdp-host-*); } > server.lock.new
mv server.lock.new server.lock
cat server.lock
only=()
for pair in win_amd64:windows-x86_64.zip win_arm64:windows-aarch64.zip macosx_13_0_arm64:macos-arm64.zip; do
    ls "$HOSTS"/freerdp-host-*-"${pair#*:}" > /dev/null 2>&1 && only+=(--only "${pair%%:*}")
done
[ ${#only[@]} -gt 0 ] || { echo "no host in $HOSTS"; exit 1; }
uv run --no-project python -X warn_default_encoding scripts/bundle_server.py --from "$HOSTS" "${only[@]}" dist/*-any.whl
ls -l dist
