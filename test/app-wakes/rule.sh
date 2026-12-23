#!/bin/bash
# rule.sh: builds FreeRDP's TestQuic twice from APP_SHA, with the rule of before (old-rule.py) and as it is: the first must fail, the second must pass. Also the USB/IP client's test. Results: rule/
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); O=$PWD/rule; mkdir -p "$O" src build
git -C src init -q; git -C src fetch -q --depth 1 https://github.com/congzhangzh/FreeRDP.git "$APP_SHA"; git -C src checkout -q FETCH_HEAD; git -C src rev-parse HEAD | tee "$O/commit.txt"
OFF=(); for x in SERVER CLIENT_SDL X11 WAYLAND SAMPLE MANPAGES FFMPEG SWSCALE CAIRO ALSA PULSE OSS CUPS PCSC KRB5 FUSE OPENH264 OPUS GFX_AV1 WEBVIEW AAD WINPR_JSON LIBSYSTEMD PKCS11 PLATFORM_SERVER PROXY SHADOW CCACHE; do OFF+=("-DWITH_$x=OFF"); done
cmake -S src -B build -G Ninja -DCMAKE_BUILD_TYPE=Debug -DBUILD_SHARED_LIBS=OFF -DBUILD_TESTING=ON -DBUILD_TESTING_INTERNAL=ON -DWITH_QUIC=ON -DWITH_RDPEUDP=ON -DWITH_CLIENT=ON -DWITH_CLIENT_COMMON=ON -DWITH_CLIENT_CHANNELS=ON -DCHANNEL_URBDRC=ON -DWITH_UNICODE_BUILTIN=ON "${OFF[@]}" > "$O/cmake.txt" 2>&1 || { tail -40 "$O/cmake.txt"; exit 1; }
one() { # <name> <program> <test>
  ninja -C build "$2" > "$O/build-$1.txt" 2>&1 || { grep -E 'error|FAILED' "$O/build-$1.txt" | head -30; return 9; }
  local rc=0; timeout 900 "build/Testing/$2" "$3" > "$O/$1.txt" 2>&1 || rc=$?
  echo "== $1: $3 ended with $rc"; grep -aE 'stopped|asleep|FAILED' "$O/$1.txt" || true; return "$rc"; }
new=0; usbip=0; old=0
one repaired TestCore TestQuic || new=$?
one usbip TestUrbdrcUsbip TestUsbipClient || usbip=$?
python3 -I "$HERE/old-rule.py" src/libfreerdp/core/quic.c
one before TestCore TestQuic || old=$?
{ echo "rule of before: $old (must fail, not 9), as it is: $new (must be 0), USB/IP client: $usbip (must be 0)"; echo '```'; grep -haE '^stopped .*FAILED' "$O/before.txt" || true; echo '```'; } | tee -a "$GITHUB_STEP_SUMMARY"
[ "$new" = 0 ] && [ "$usbip" = 0 ] && [ "$old" != 0 ] && [ "$old" != 9 ] && grep -qaE '^stopped .*FAILED' "$O/before.txt"
