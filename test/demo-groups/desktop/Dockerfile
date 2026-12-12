# The desktop client's computer in the demo groups (test/demo-groups/desktop.sh): Debian 13 with
# an X display of its own (Xvfb), a plain window manager (Openbox), a terminal where the
# client's command is typed, xdotool for the pointer and the keys, xclip to put text, a picture
# or a file on this computer's clipboard and read them back, feh to show a picture, FUSE for
# the client's clipboard files, PulseAudio for the client's sound, ffmpeg to record the display.
# The kit's Linux client is unpacked into it at run time. Everything in it is synthetic: the
# user demo, the host name laptop.
FROM docker.io/library/debian:13
RUN apt-get update -qq \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
        xvfb openbox xterm x11-xserver-utils x11-utils xdotool xclip feh ffmpeg fuse3 socat \
        dbus dbus-x11 pulseaudio libpulse0 xz-utils ca-certificates fonts-dejavu-core procps jq \
    && rm -rf /var/lib/apt/lists/* \
    && useradd -m -s /bin/bash demo
