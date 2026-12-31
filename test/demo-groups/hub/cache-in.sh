#!/bin/bash
# cache-in.sh <dir> <container> <path>: uv's cache into a container. Not with `podman cp`: uv links its files hard, and
# Ubuntu 24.04's podman 4.9 then looks for the link's other end under the old folder name ("no such file or directory")
set -euo pipefail
tar --hard-dereference -C "$1" -cf - . | ${PODMAN:-podman} exec -i "$2" bash -c 'mkdir -p "$1" && tar -C "$1" -xf -' _ "$3"
