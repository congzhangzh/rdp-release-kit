# The demo groups' server (test/demo-groups/bed.sh): the Linux host's test bed (GNOME Shell
# headless on Wayland, systemd as PID 1; test/linux-host/Dockerfile, built first as BASE) with
# the apps the demos show on the remote desktop: Files (nautilus), Text Editor, Image Viewer
# (loupe), the camera app (snapshot), a video player (mpv; Debian testing's ffmpeg 9.1 has no ffplay) for the moving content, and
# wl-clipboard to read the session's clipboard in the logs, usbutils for the USB entries' check (lsusb
# lists the server's copy of the device), and what Soul needs (its README's list). Everything in it is synthetic: the
# user tester and its password are the test bed's.
ARG BASE=localhost/kit-linux-host-test
FROM ${BASE}
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        nautilus gnome-text-editor loupe snapshot mpv wl-clipboard gvfs usbutils \
        python3-gi-cairo python3-cairo gir1.2-gtk4layershell-1.0 libgtk4-layer-shell0 dbus-daemon dconf-cli grim wtype \
        fonts-cantarell librsvg2-common \
    && rm -rf /var/lib/apt/lists/*
# the USB entries: the desktop's user mounts a stick without a password (its session is not a seat's active one,
# which udisks2 asks for); this throwaway test bed only
RUN printf '%s\n' 'polkit.addRule(function (action, subject) {' \
        '    if (subject.user == "tester" && action.id.indexOf("org.freedesktop.udisks2.") == 0) return polkit.Result.YES;' \
        '});' > /etc/polkit-1/rules.d/50-demo-bed.rules
