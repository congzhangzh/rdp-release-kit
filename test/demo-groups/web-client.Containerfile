# The web demos' client computer (test/demo-groups/web-demo.sh): headless Chromium, Node 24 for the
# CDP driver (Node's WebSocket), ffmpeg for the MP4, websockify for the "How it connects" gateway entry,
# Xvfb for the one entry that needs a headed browser (WebUSB).
# It joins the shadow server's network namespace (--network container:<server>), so the page reaches
# the server at 127.0.0.1:3388, as on the server itself, and nothing is published on the host.
FROM docker.io/library/node:24-trixie-slim AS node
FROM docker.io/library/debian:13
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      chromium ffmpeg websockify python3 openssl ca-certificates fonts-dejavu-core fonts-noto-cjk \
      procps iproute2 xvfb \
    && rm -rf /var/lib/apt/lists/*
COPY --from=node /usr/local/bin/node /usr/local/bin/node
RUN useradd -m -s /bin/bash viewer
USER viewer
WORKDIR /home/viewer
