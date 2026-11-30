#!/usr/bin/env bash
# build-kvazaar.sh <dir>: Kvazaar at $KVAZAAR_SHA (full SHA) from $KVAZAAR_REPO, CMake + Ninja,
# Release, static, the default bit depths (KVZ_BIT_DEPTHS "8;10;12", a multilib binary).
# Prints the binary's path on the last line of stdout. Works in bash on Linux, macOS and MSYS2.
set -euxo pipefail
dir=$1
: "${KVAZAAR_REPO:?}" "${KVAZAAR_SHA:?}"
test ${#KVAZAAR_SHA} -eq 40
rm -rf "$dir" "$dir.git-meta" "$dir-build"
git init -q "$dir"
git -C "$dir" fetch -q --depth 1 "$KVAZAAR_REPO" "$KVAZAAR_SHA"
git -C "$dir" checkout -q FETCH_HEAD
test "$(git -C "$dir" rev-parse HEAD)" = "$KVAZAAR_SHA"
git -C "$dir" log -1 --format='kvazaar %H %cI %s' >&2
# The CMakeLists runs `git submodule update` and `git name-rev` when .git exists; the probe does
# not need either (tests off), so hide .git from it: the version string is then the CMake one,
# and SOURCE_COMMIT records the SHA.
mv "$dir/.git" "$dir.git-meta"
cmake -G Ninja -S "$dir" -B "$dir-build" -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=OFF -DBUILD_TESTS=OFF >&2
cmake --build "$dir-build" >&2
# Not MSVC: the binary lands in <src>/src (RUNTIME_OUTPUT_DIRECTORY in CMakeLists.txt)
for bin in "$dir/src/kvazaar" "$dir/src/kvazaar.exe" "$dir-build/kvazaar" "$dir-build/kvazaar.exe"; do
  if [ -x "$bin" ]; then
    "$bin" --version >&2 || true
    echo "$bin"
    exit 0
  fi
done
echo "kvazaar binary not found" >&2
find "$dir" "$dir-build" -name 'kvazaar*' -type f >&2 || true
exit 1
