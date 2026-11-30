#!/bin/sh
# A headless KDE Plasma session for the KWin shadow test (test/kwin-host/inside.sh), as a unit of
# the user's systemd instance. From xrdp wlup's startplasma.sh (the same author, Apache-2.0).
#
# Plasma normally starts KWin itself, as a systemd user unit drawing on the DRM devices of a
# seat. This session has no seat: KWin runs on its virtual backend, at the size given, starts
# Plasma's classic boot (systemdBoot=false) and exits with it (--exit-with-session).
#
# KWIN_WAYLAND_NO_PERMISSION_CHECKS is NOT set: KWin 6.8 lets every program that is not
# sandboxed cast the screen and send input, and the test proves the server needs nothing more.
export XDG_SESSION_TYPE=wayland
export XDG_CURRENT_DESKTOP=KDE
export XDG_SESSION_DESKTOP=KDE
export DESKTOP_SESSION=plasma
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"

# the classic boot, through a configuration directory of this session only
conf="$XDG_RUNTIME_DIR/kit-plasma"
mkdir -p "$conf"
printf '[General]\nsystemdBoot=false\n' > "$conf/startkderc"
export XDG_CONFIG_DIRS="$conf:${XDG_CONFIG_DIRS:-/etc/xdg}"

echo "start-plasma.sh: $(kwin_wayland --version 2>&1 | head -1), udmabuf: $(ls -l /dev/udmabuf 2>&1)"
exec kwin_wayland_wrapper --xwayland --virtual \
    --width "${PLASMA_WIDTH:-1280}" --height "${PLASMA_HEIGHT:-800}" \
    --exit-with-session=startplasma-wayland
