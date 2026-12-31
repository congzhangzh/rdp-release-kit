# A computer of the hub's film (test/demo-groups/hub.sh): one of the demo groups' two images, passed as BASE,
# with uv, as the README's commands need it, the system's Python, and xterm: each of the three computers shows
# its own terminal on the display that is recorded.
ARG BASE=localhost/kit-demo-groups-desktop
FROM ${BASE}
COPY --from=ghcr.io/astral-sh/uv:0.11.6 /uv /uvx /usr/local/bin/
RUN apt-get update -qq \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends xterm python3 sudo fonts-dejavu-core \
    && rm -rf /var/lib/apt/lists/*
ENV UV_PYTHON=/usr/bin/python3 UV_PYTHON_DOWNLOADS=never UV_NO_PROGRESS=1
