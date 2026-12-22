#!/bin/bash
# Docker Hub's own images (docker.io/library/…) from mirrors first, Docker Hub last, for podman on a CI runner.
#
#   sudo build/ci-mirror.sh [file]
#
# Docker Hub limits anonymous pulls per address, and GitHub's runners share theirs: in the round of
# 2026-12-22 a demo failed with "toomanyrequests" before our code ran. Both mirrors carry the same
# images; podman falls back to the next one by itself, and to Docker Hub when neither has a tag.
set -euo pipefail
f=${1:-/etc/containers/registries.conf.d/50-kit-mirror.conf}
mkdir -p "$(dirname "$f")"
cat > "$f" << 'EOF'
[[registry]]
prefix = "docker.io/library"
location = "docker.io/library"
[[registry.mirror]]
location = "public.ecr.aws/docker/library"
[[registry.mirror]]
location = "mirror.gcr.io/library"
EOF
echo "ci-mirror: docker.io/library from public.ecr.aws, then mirror.gcr.io, then Docker Hub ($f)"
