#!/bin/bash
# ci.sh <built|released> "<rounds>": fetches the programs and runs vm.sh on GitHub's runner. built: the server and the app of the job "build"; released: the released server.
set -euo pipefail
gh release download "$RELEASED" --repo "$GITHUB_REPOSITORY" --pattern 'freerdp-host-*-linux-x86_64.tar.xz' --pattern 'sdl3-freerdp-*-linux-x86_64.tar.xz' --dir dl
rm -f dl/*-gpl-*
mkdir -p app server next
tar -C app --strip-components=1 -xJf "$(ls dl/sdl3-freerdp-*.tar.xz | head -1)"
if [ "$1" = built ]; then
    tar -C server --strip-components=1 -xJf built/server/server.tar.xz
    tar -C next --strip-components=1 -xJf built/app/app.tar.xz
else
    tar -C server --strip-components=1 -xJf "$(ls dl/freerdp-host-*.tar.xz | head -1)"
    cp -a app/. next/
fi
sudo chmod 666 /dev/kvm
mkdir -p "$RUNNER_TEMP/vm"
# shellcheck disable=SC2086  # the words of the rounds
TMPDIR="$RUNNER_TEMP/vm" ENGINE=docker VM_MB=2048 CLIENT_NEXT=next test/app-wakes/vm.sh out 3000 app server=server -- $2 || true
{ echo '```'; grep -E '^(PASS|FAIL|VOID|wakes)' out/console.txt || tail -30 out/serial.txt; echo '```'; } >> "$GITHUB_STEP_SUMMARY"
# red when a round failed, broke, or never ran
python3 -I - out/result.json <<'P'
import json, sys
rows = json.load(open(sys.argv[1], encoding="utf-8"))
bad = [r["round"] for r in rows if r.get("void") or r.get("fails")]
print(len(rows), "rounds, not passed:", ", ".join(bad) or "none")
sys.exit(bool(bad) or not rows)
P
