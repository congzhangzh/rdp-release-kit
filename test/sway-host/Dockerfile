# The wlroots shadow subsystem (FreeRDP's server/shadow/Wlroots, WITH_SHADOW_WLROOTS) against a
# headless sway: a test bed of CI, nothing of it is shipped. sway runs on wlroots' headless
# backend with the pixman renderer, so it needs no GPU and no device. Its user's systemd needs
# systemd as PID 1:
#
#   podman run --systemd=always --cap-add SYS_ADMIN,SYS_NICE ...
#
# Arch Linux, for a current sway (wlroots 0.19 brought ext-image-copy-capture and
# ext-data-control). The build stage compiles FreeRDP's shadow server (the wlroots subsystem,
# with KWin and Mutter beside it as in the kit's host, so the server really probes; AV1 through
# Arch's libaom) from freerdp.tar, the commit test/sway-host.sh archived.
# Everything in it is synthetic: user tester, password kit-test-pw, the server's own
# self-signed certificate.
#
# Build context: this directory and freerdp.tar.
FROM docker.io/library/archlinux:base-devel AS build
RUN pacman -Syu --noconfirm --needed cmake ninja pkgconf openssl pam wayland \
        wayland-protocols plasma-wayland-protocols libxkbcommon pipewire aom opus fuse3 zlib \
        systemd-libs libei > /dev/null
COPY freerdp.tar /tmp/freerdp.tar
COPY clip-tool.c /tmp/clip-tool.c
RUN mkdir /src && tar -xf /tmp/freerdp.tar -C /src --strip-components=1 \
    && cmake -G Ninja -S /src -B /build -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX=/opt/sway-shadow -DBUILD_SHARED_LIBS=OFF -DBUILD_TESTING=OFF \
        -DWITH_CLIENT=OFF -DWITH_CLIENT_COMMON=OFF -DWITH_CLIENT_CHANNELS=OFF \
        -DWITH_SERVER=ON -DWITH_SHADOW=ON -DWITH_SHADOW_X11=OFF -DWITH_SHADOW_MUTTER=ON \
        -DWITH_SHADOW_KWIN=ON -DWITH_SHADOW_WLROOTS=ON -DWITH_SHADOW_SESMAN=ON -DWITH_PROXY=OFF \
        -DWITH_PLATFORM_SERVER=OFF -DWITH_SAMPLE=OFF \
        -DWITH_X11=OFF -DWITH_WAYLAND=OFF -DWITH_PULSE=OFF -DWITH_ALSA=OFF -DWITH_OSS=OFF \
        -DWITH_CUPS=OFF -DWITH_PCSC=OFF -DWITH_KRB5=OFF -DWITH_FUSE=OFF -DWITH_SYSTEMD=OFF \
        -DWITH_FFMPEG=OFF -DWITH_VIDEO_FFMPEG=OFF -DWITH_DSP_FFMPEG=OFF -DWITH_SWSCALE=OFF \
        -DWITH_GFX_AZURE=OFF -DWITH_OPENH264=OFF -DWITH_GFX_AV1=ON -DWITH_AOM=ON \
        -DWITH_DAV1D=OFF -DWITH_AV1_VAAPI=OFF -DWITH_GFX_AV2=OFF -DWITH_OPUS=ON -DWITH_SOXR=OFF \
        -DWITH_UNICODE_BUILTIN=ON -DWITH_INTERNAL_MD4=ON -DWITH_INTERNAL_RC4=ON \
        -DWITH_SHADOW_DRIVE=ON -DCHANNEL_RDPDR_SERVER=ON -DCHANNEL_URBDRC=OFF -DWITH_MANPAGES=OFF > /build.log 2>&1 \
    && cmake --build /build >> /build.log 2>&1 \
    && cmake --install /build >> /build.log 2>&1 \
    || { tail -40 /build.log; exit 1; }
# the clipboard checks' program of the session (clip-tool.c): ext_data_control_v1, as the server
RUN x=/usr/share/wayland-protocols/staging/ext-data-control/ext-data-control-v1.xml \
    && cd /tmp && wayland-scanner client-header $x ext-data-control-v1-client-protocol.h \
    && wayland-scanner private-code $x ext-data-control-v1-protocol.c \
    && cc -std=c11 -D_DEFAULT_SOURCE -O2 -Wall -Werror -I. -o /opt/sway-shadow/bin/clip-tool \
        clip-tool.c ext-data-control-v1-protocol.c -lwayland-client

FROM docker.io/library/archlinux:base
# sway, a terminal, PipeWire;
# the client's X server and tools; what the server links against
RUN pacman -Syu --noconfirm --needed systemd polkit procps-ng psmisc iproute2 \
        sway swaylock foot noto-fonts wayland-utils pipewire pipewire-audio wireplumber \
        xorg-server-xvfb xorg-xauth xdotool xclip imagemagick \
        libxcursor libxi libxrandr libxss libxkbcommon libxdamage libxinerama libxtst \
        libxfixes libxext libpulse \
        openssl pam aom opus wayland zlib xz fuse3 libei > /dev/null \
    && pacman -Scc --noconfirm > /dev/null
COPY --from=build /opt/sway-shadow /opt/sway-shadow
RUN /opt/sway-shadow/bin/freerdp-shadow-cli /help > /dev/null 2>&1 || true; \
    test -x /opt/sway-shadow/bin/freerdp-shadow-cli
# what a container has no use for; udev's coldplug would replay the host's device events
RUN systemctl mask systemd-udev-trigger.service systemd-udevd.service systemd-oomd.service \
        systemd-oomd.socket systemd-resolved.service systemd-networkd.service \
        systemd-homed.service rtkit-daemon.service systemd-firstboot.service > /dev/null 2>&1; \
    useradd -m -u 1000 -s /bin/bash tester
# systemd sizes its task limits from the container's: the user's slice would get a third
# (see test/xrdp-gnome/Dockerfile)
RUN mkdir -p /etc/systemd/system/user-.slice.d /etc/systemd/user.conf.d \
    && printf '[Slice]\nTasksMax=infinity\n' > /etc/systemd/system/user-.slice.d/10-tasks.conf \
    && printf '[Manager]\nDefaultTasksMax=infinity\n' > /etc/systemd/user.conf.d/10-tasks.conf
CMD ["/usr/lib/systemd/systemd"]
