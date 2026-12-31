#!/bin/bash
# packages.sh <image> <dir> <package>...: fills <dir> with uv's cache of the newest releases on PyPI, so that
# `uvx <package>` runs in a container without a network (UV_CACHE_DIR, UV_OFFLINE=1)
set -euo pipefail
image=$1 dir=$2; shift 2
rm -rf "$dir"; mkdir -p "$dir"
${PODMAN:-podman} run --rm --network host -v "$dir":/cache -e UV_CACHE_DIR=/cache "$image" \
    bash -c 'for p in "$@"; do uvx "$p" --version; done; chmod -R a+rwX /cache' _ "$@"
