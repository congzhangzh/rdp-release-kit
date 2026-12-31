#!/bin/bash
# The demo groups' one server (demo-groups.v5: How it connects, Devices, Clipboard, Codecs and
# stats): the kit's FreeRDP shadow server on GNOME Shell headless, Wayland, on port 3388, in a
# throwaway container of its own (test/demo-groups/Dockerfile, systemd as PID 1, its own user
# manager, its own /dev). Nothing is published on the host: a client container joins its network
# namespace (podman run --network container:<BED_NAME>-server), where the server is 127.0.0.1:3388
# on TCP, RDP-UDP (+multitransport), QUIC (/quic) and WebTransport (/quic-web), one port for all.
#
#   bed.sh up <host archive> [out dir]   build the images, start GNOME and the server; the
#                                        server's lines go to <out dir>/server.log at down
#   bed.sh down [out dir]                the server's journal and the session's logs to <out dir>,
#                                        then the container removed
#   bed.sh as '<command>'                runs a command as the desktop's user (tester, home
#                                        /home/tester) in the GNOME session (its bus, Wayland)
#   bed.sh journal                       the server's lines so far (journalctl --user -u freerdp-shadow)
#   bed.sh eval '<js>'                   GNOME Shell's Eval (window places, the overview), for the drivers
#   bed.sh ask '<json>'                  asks Soul (BED_DESKTOP=soul) through its door, e.g. '{"do": "windows"}'
#   bed.sh camera                        (devices on) waits for PipeWire to list the FreeRDP Camera (up
#                                        primed it, as rdp-kit-server does); prints what udev and PipeWire
#                                        see, and WirePlumber's last lines when it is missing (exit 1)
#   bed.sh scene                         the same moving content for every entry, (re)started: Big
#                                        Buck Bunny looping in mpv (test/demo-assets.sh's clip, no
#                                        sound) and a text in Text Editor beside it, GNOME's
#                                        overview closed (the shell starts in it); DEMO_MEDIA=<dir>
#                                        another folder with bunny.webm
#
# BED_NAME=<prefix> (default demo-bed) names the container, <prefix>-server, so two runs never
# collide. QUIC_WEB_ORIGIN=<origin>[,<origin>...] the pages that may connect over WebTransport
# (default http://127.0.0.1:8199,http://localhost:8199). DEMO_DEVICES=on (CI only, never a
# developer's machine: v4l2loopback and vhci-hcd are the host kernel's, shared with its desktop)
# passes the host's /dev/video* and the vhci-hcd sysfs into the server for the camera and USB
# entries; off (the default) runs the server with its camera sink off
# (FREERDP_SHADOW_CAMERA_SINK=off), and the camera and USB entries cannot run. MONITOR=<WxH> the
# GNOME screen (default 1600x900). PODMAN=<command> another podman (CI: a rootful one).
# SERVER_RUN_OPTS=<options> adds options to the server's container (CI: --security-opt
# apparmor=unconfined: Ubuntu's rootful podman puts its own AppArmor profile on the container, which
# forbids the mounts systemd makes as PID 1, and the container exits at once; aa-teardown does not
# help, podman loads that profile again for each container). If the container stops, its own log
# (podman logs) and state go to <out dir>/container.log.
#
# BED_DESKTOP=soul: the desktop is Soul (https://github.com/congzhangzh/soul-desktop, the newest package on PyPI,
# or SOUL_WHEEL=<file>) instead of GNOME Shell; the same server, port and arguments, its wlroots subsystem.
# BED_SESMAN=on (with soul): no desktop runs; the session manager listens on 3388 and starts one at the first login.
# BED_PACKAGE=on (with GNOME): the server is the newest rdp-kit-server on PyPI, installed with its own command, as a
# user does (the hub's film, hub.sh); the archive isn't used. BED_HOSTNAME=<name> the computer's name.
#
# The user tester's password: kit-test-pw (synthetic, as the test bed's). The WebTransport
# certificate hashes the server keeps are copied to <out dir>/webtransport-hashes.json at up.
set -uo pipefail
KIT=$(cd "$(dirname "$0")/../.." && pwd)
HERE=$KIT/test/demo-groups
PODMAN=${PODMAN:-podman}
NAME=${BED_NAME:-demo-bed}-server
MONITOR=${MONITOR:-1600x900}
ORIGINS=${QUIC_WEB_ORIGIN:-http://127.0.0.1:8199,http://localhost:8199}
DEVICES=${DEMO_DEVICES:-off}
DESKTOP=${BED_DESKTOP:-gnome}
SESMAN=${BED_SESMAN:-off}
PACKAGE=${BED_PACKAGE:-off}
IMAGE=kit-demo-groups-server
PW=kit-test-pw
read -r -a RUN_OPTS <<< "${SERVER_RUN_OPTS:-}"
RUN=/run/user/1000

as() {
    $PODMAN exec -i "$NAME" su tester -s /bin/bash -c "export XDG_RUNTIME_DIR=$RUN \
        DBUS_SESSION_BUS_ADDRESS=unix:path=$RUN/bus WAYLAND_DISPLAY=$([ "$DESKTOP" = soul ] && echo wayland-soul || echo wayland-0) \
        SOUL_PYTHON=/usr/bin/python3 HOME=/home/tester; cd; $*"
}
journal() {
    if [ "$SESMAN" = on ] || [ "$PACKAGE" = on ]; then $PODMAN exec "$NAME" journalctl -u freerdp-shadow-sesman -o cat --no-pager 2> /dev/null
    else as "journalctl --user -u freerdp-shadow -o cat --no-pager" 2> /dev/null; fi
}
die() { echo "bed.sh: $*" >&2; exit 1; }

# up's desktop (out is up's): GNOME Shell headless
gnome_up() {
    # the desktop: no lock, no blank screen, no animations (a recording shows the work, not a fade)
    as "gsettings set org.gnome.desktop.session idle-delay 0; gsettings set org.gnome.desktop.screensaver lock-enabled false; \
        gsettings set org.gnome.desktop.interface enable-animations false; \
        gsettings set org.gnome.desktop.interface enable-hot-corners false; \
        gsettings set org.gnome.desktop.notifications show-banners false" >> "$out/units.log" 2>&1
    as "systemd-run --user --unit=gnome-shell-demo --setenv=XDG_SESSION_TYPE=wayland \
        gnome-shell --headless --unsafe-mode --virtual-monitor $MONITOR" >> "$out/units.log" 2>&1
    local has=0
    for _ in $(seq 90); do
        as "gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
            --method org.freedesktop.DBus.NameHasOwner org.gnome.Mutter.RemoteDesktop" 2> /dev/null | grep -q true &&
            { has=1; break; }
        sleep 1
    done
    [ $has = 1 ] || die "GNOME Shell did not come up (no org.gnome.Mutter.RemoteDesktop)"
    # the shell holds its first DisplayConfig call for ~20 s after it starts (test/linux-host)
    for _ in $(seq 60); do
        local t0 t1
        t0=$(date +%s%N)
        as "gdbus call --session --dest org.gnome.Mutter.DisplayConfig --object-path /org/gnome/Mutter/DisplayConfig \
            --method org.gnome.Mutter.DisplayConfig.GetCurrentState" > /dev/null 2>&1
        t1=$(date +%s%N)
        [ $(((t1 - t0) / 1000000)) -lt 1000 ] && break
    done
}
# up's other desktop: Soul, unpacked from its package, as the session manager starts it ("soul desktop")
soul_up() {
    local whl=${SOUL_WHEEL:-$out/soul-desktop.whl} url
    if [ -z "${SOUL_WHEEL:-}" ]; then
        url=$(curl -fsS https://pypi.org/pypi/soul-desktop/json | python3 -I -c 'import json, sys
print(next(u["url"] for u in json.load(sys.stdin)["urls"] if u["filename"].endswith("x86_64.whl")))') &&
            curl -fsS -o "$whl" "$url" || die "no Soul from PyPI"
        echo "soul-desktop: ${url##*/}" > "$out/soul.log"
    fi
    $PODMAN cp "$whl" "$NAME:/tmp/soul.whl" &&
        as "python3 -I -m zipfile -e /tmp/soul.whl ~/.local/lib/soul" >> "$out/soul.log" 2>&1 || { cat "$out/soul.log"; die "Soul did not install"; }
    [ "$SESMAN" != on ] || return 0
    as "systemd-run --user --unit=soul-demo --setenv=SOUL_PYTHON=/usr/bin/python3 \
            bash ~/.local/lib/soul/soul_desktop/soul desktop" >> "$out/soul.log" 2>&1 || { cat "$out/soul.log"; die "Soul did not install"; }
    for _ in $(seq 60); do soul_ask '{"do": "windows"}' > /dev/null 2>&1 && return; sleep 0.5; done
    as "journalctl --user -u soul-demo -n 30 -o cat --no-pager"
    die "Soul did not come up"
}
# up's server with BED_SESMAN: the session manager as its README installs it, for a user nobody has logged in yet
sesman_up() {
    # the command uv tool install puts there; the bed's python is Debian's
    as "mkdir -p ~/.local/bin && printf '%s\n' '#!/bin/sh' 'SOUL_PYTHON=/usr/bin/python3 exec bash ~/.local/lib/soul/soul_desktop/soul \"\$@\"' > ~/.local/bin/soul && chmod +x ~/.local/bin/soul"
    $PODMAN exec "$NAME" bash -c 'tar -xJf /host.tar.xz -C /opt && mv /opt/freerdp-host-*-linux-* /opt/freerdp-host && chown -R root:root /opt/freerdp-host &&
        groupadd -f freerdp-headless && usermod -aG freerdp-headless tester &&
        sed "s| --headless-group| --headless-desktop soul --headless-group|" /opt/freerdp-host/freerdp-shadow-sesman.service > /etc/systemd/system/freerdp-shadow-sesman.service &&
        systemctl daemon-reload && systemctl enable --now freerdp-shadow-sesman.service' > "$out/install.log" 2>&1 || { cat "$out/install.log"; die "the session manager did not install"; }
    for _ in $(seq 60); do [[ $(journal) == *"listening on"* ]] && break; sleep 0.5; done
    [[ $(journal) == *"listening on"* ]] || { journal | tail -20; die "the session manager is not listening"; }
    $PODMAN exec "$NAME" cat /opt/freerdp-host/MANIFEST > "$out/MANIFEST" 2> /dev/null
    echo "== bed $NAME up: the session manager, nobody logged in; $(head -1 "$out/soul.log"), $(head -1 "$out/MANIFEST")"
}
# up's server with BED_PACKAGE: rdp-kit-server from PyPI, by its README's command (sudo asks nothing here)
package_up() {
    "$HERE/hub/cache-in.sh" "$out/uv" "$NAME" /home/tester/.uv && $PODMAN exec "$NAME" bash -c 'chown -R tester: /home/tester/.uv
        echo "tester ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/tester && chmod 440 /etc/sudoers.d/tester' &&
        as "UV_CACHE_DIR=\$HOME/.uv UV_OFFLINE=1 uvx rdp-kit-server install --enable-quic" > "$out/install.log" 2>&1 ||
        { cat "$out/install.log"; die "rdp-kit-server did not install"; }
    rm -rf "$out/uv"
    $PODMAN exec "$NAME" cat /opt/freerdp-host/MANIFEST > "$out/MANIFEST" 2> /dev/null
    echo "== bed $NAME up: $(as 'gnome-shell --version' 2> /dev/null), $(head -1 "$out/install.log")"
}
soul_ask() { as "bash ~/.local/lib/soul/soul_desktop/soul in desktop ask '$1'"; }

up() {
    local archive out
    # devices on passes this machine's /dev, privileged, and opens vhci-hcd's attach file to everyone: the host
    # kernel's devices, shared with its desktop. A CI runner only (on a developer's machine whose user may write
    # vhci-hcd's attach, a test USB device reached the desktop on 2026-12-12)
    if [ "$DEVICES" = on ] && [ "${GITHUB_ACTIONS:-}" != true ]; then
        local attach=/sys/devices/platform/vhci_hcd.0/attach
        die "DEMO_DEVICES=on is for a CI runner only (GITHUB_ACTIONS): it hands the host's /dev and USB to the bed$([ -w $attach ] && echo "; and here $USER may write $attach")"
    fi
    archive=$(realpath "${1:?bed.sh up <host archive> [out dir]}") || exit 1
    out=${2:-$KIT/dist/demo-groups/bed}
    mkdir -p "$out"
    out=$(realpath "$out")
    echo "== bed $NAME: images (test/linux-host, then test/demo-groups)"
    $PODMAN build -q -t kit-linux-host-test "$KIT/test/linux-host" > "$out/image-build.log" 2>&1 &&
        $PODMAN build -q -t kit-demo-groups-server --build-arg BASE=localhost/kit-linux-host-test "$HERE" \
            >> "$out/image-build.log" 2>&1 || { tail -20 "$out/image-build.log"; die "the images did not build"; }
    if [ "$PACKAGE" = on ]; then
        IMAGE=kit-demo-groups-hub-server
        { $PODMAN build -q -t $IMAGE --build-arg BASE=localhost/kit-demo-groups-server "$HERE/hub" &&
            "$HERE/hub/packages.sh" $IMAGE "$out/uv" rdp-kit-server; } >> "$out/image-build.log" 2>&1 ||
            { tail -20 "$out/image-build.log"; die "the image with the package did not build"; }
    fi
    local opts=(--systemd=always --hostname "${BED_HOSTNAME:-demo-server}" "${RUN_OPTS[@]}" -v "$archive":/host.tar.xz:ro)
    # the file copies of the clipboard group: FreeRDP's clipboard files go through FUSE
    [ -c /dev/fuse ] && opts+=(--device /dev/fuse --cap-add SYS_ADMIN)
    if [ "$DEVICES" = on ]; then
        local d
        for d in /dev/video*; do [ -c "$d" ] && opts+=(--device "$d"); done
        # urbdrc's server side plugs the client's device in through vhci-hcd's sysfs; the host's
        # /dev (devtmpfs), so a stick plugged in later has its block device here for udisks
        opts+=(--privileged -v /dev:/dev)
    fi
    $PODMAN rm -f "$NAME" > /dev/null 2>&1
    echo "== bed $NAME: podman run ${opts[*]}" > "$out/container.log"
    $PODMAN run -d --name "$NAME" "${opts[@]}" "$IMAGE" >> "$out/container.log" 2>&1 ||
        { cat "$out/container.log"; die "the container did not start"; }
    # a container that stops (systemd as PID 1 failed) says why in its own log: kept, then shown
    stopped() {
        [ "$($PODMAN inspect -f '{{.State.Running}}' "$NAME" 2> /dev/null)" = true ] && return 1
        { echo "== state: $($PODMAN inspect -f '{{.State.Status}} exit {{.State.ExitCode}} {{.State.Error}}' "$NAME" 2>&1)"
          echo "== podman logs"; $PODMAN logs "$NAME" 2>&1; } >> "$out/container.log"
        tail -25 "$out/container.log"
        die "the server's container stopped (its log: $out/container.log)"
    }
    for _ in $(seq 60); do
        stopped
        [[ $($PODMAN exec "$NAME" systemctl is-system-running 2> /dev/null) =~ running|degraded ]] && break
        sleep 1
    done
    # devices: the user in the video group before its user manager starts (linger), so the server and
    # PipeWire open the camera nodes (the host's root:video 0660, passed through as they are)
    local groups=:
    [ "$DEVICES" = on ] && groups="usermod -aG video tester"
    $PODMAN exec "$NAME" bash -c "echo tester:$PW | chpasswd && $groups && loginctl enable-linger tester" || die "no user"
    if [ "$DEVICES" = on ]; then
        # USB from the client: the server's user writes vhci-hcd's attach file (the README's udev
        # rule does it on a user's machine); udev, so udisks sees the stick and GNOME mounts it
        # the camera as rdp-kit-server install --enable-camera sets it up on a user's machine, with that
        # tool's own code (the newest release on PyPI, pure Python): "FreeRDP Camera" primed (camera_prime:
        # a camera from the start, not only once the server writes), and WirePlumber's drop-in (its camera
        # monitor without a seat: an RDP session has none; formats read anew). udev looks after the priming:
        # the bed's own udevd stands for the boot's coldplug, so PipeWire's camera monitor finds a camera
        local whl=$out/rdp-kit-server.whl url
        url=$(curl -fsS https://pypi.org/pypi/rdp-kit-server/json | python3 -I -c 'import json, sys
# a release made without a Mac has no "any" wheel: then the one for this machine, the same Python files inside
print([u["url"] for urls in [json.load(sys.stdin)["urls"]] for end in ("-py3-none-any.whl", "_" + sys.argv[1] + ".whl") for u in urls if u["filename"].endswith(end)][0])' "$(uname -m)") &&
            curl -fsS -o "$whl" "$url" && $PODMAN cp "$whl" "$NAME:/tmp/rdp-kit-server.whl" && echo "rdp-kit-server: ${url##*/}" > "$out/devices.log"
        $PODMAN exec "$NAME" bash -c 'V=/sys/devices/platform/vhci_hcd.0
            if [ -d $V ]; then chmod 666 $V/attach $V/detach && echo "vhci-hcd: attach open to the user"; else echo "no vhci-hcd"; fi
            [ -c /dev/video41 ] && python3 -I -c "import sys; sys.path.insert(0, \"/tmp/rdp-kit-server.whl\")
from rdp_kit_server import camera, camera_prime
camera.WP_DROPIN.parent.mkdir(parents=True, exist_ok=True); camera.WP_DROPIN.write_text(camera.WP_TEXT, encoding=\"utf-8\")
print(\"wireplumber:\", camera.WP_DROPIN)
try: print(\"prime:\", camera_prime.prime(\"/dev/video41\", *camera.PRIME_SIZE))
except OSError as e: print(\"prime failed:\", e)"
            systemctl start systemd-udevd && udevadm trigger --subsystem-match=video4linux --action=add && udevadm settle -t 10
            udevadm info -q property /dev/video41 2> /dev/null | grep -E "ID_V4L_(PRODUCT|CAPABILITIES)"
            ls -l /dev/video* 2> /dev/null; id tester' >> "$out/devices.log" 2>&1 || true
    fi
    for _ in $(seq 60); do $PODMAN exec "$NAME" test -S $RUN/bus && break; sleep 1; done
    as "systemctl --user start pipewire.socket pipewire.service wireplumber.service" > "$out/units.log" 2>&1
    # the camera's WirePlumber drop-in takes effect at its next start: install --enable-camera restarts
    # people's WirePlumber the same way (rdp_kit_server.camera.restart_wireplumbers)
    [ "$DEVICES" = on ] && as "systemctl --user restart wireplumber.service" >> "$out/units.log" 2>&1
    # the camera portal's answer, given once as a person gives it at Snapshot's first start ("Allow"): nobody
    # clicks a dialog in a recording (kit run 48983152023: Snapshot waited on the portal's access dialog and
    # never opened the camera). Its table "devices", entry "camera", for an app without an id (a host app
    # started by systemd-run) and for Snapshot's own id
    if [ "$DEVICES" = on ]; then
        local app
        for app in "" org.gnome.Snapshot; do
            as "gdbus call --session --dest org.freedesktop.impl.portal.PermissionStore \
                --object-path /org/freedesktop/impl/portal/PermissionStore \
                --method org.freedesktop.impl.portal.PermissionStore.SetPermission devices true camera '$app' \"['yes']\""
        done >> "$out/devices.log" 2>&1
        as "gdbus call --session --dest org.freedesktop.impl.portal.PermissionStore \
            --object-path /org/freedesktop/impl/portal/PermissionStore \
            --method org.freedesktop.impl.portal.PermissionStore.Lookup devices camera" >> "$out/devices.log" 2>&1
    fi
    if [ "$DESKTOP" = soul ]; then soul_up; else gnome_up; fi
    [ "$SESMAN" != on ] || { sesman_up; return; }
    [ "$PACKAGE" != on ] || { package_up; return; }
    # the server, installed as its README says, as the package's user unit; the demo's
    # arguments in a drop-in: every way to connect on 3388, every codec, the stats socket
    # devices on: the camera sink (the runner's v4l2loopback "FreeRDP Camera") and USB from the
    # client for the CI's two devices (1d6b:0104 the kit's HID device, 0525:a4a5 the USB stick)
    local camera="Environment=FREERDP_SHADOW_USB=on FREERDP_SHADOW_USB_ALLOW=1d6b:0104,0525:a4a5"
    [ "$DEVICES" = on ] || camera="Environment=FREERDP_SHADOW_CAMERA_SINK=off"
    local subsystem=
    [ "$DESKTOP" = soul ] && subsystem=/subsystem:wlroots camera+=" FREERDP_SHADOW_HEADLESS=1 WAYLAND_DISPLAY=wayland-soul"
    as "tar -xJf /host.tar.xz -C /tmp && mkdir -p ~/.local/opt ~/.config/systemd/user/freerdp-shadow.service.d \
        && rm -rf ~/.local/opt/freerdp-host && mv /tmp/freerdp-host-*-linux-* ~/.local/opt/freerdp-host \
        && cp ~/.local/opt/freerdp-host/freerdp-shadow.service ~/.config/systemd/user/ \
        && printf '%s\n' '[Service]' 'ExecStart=' \
            'ExecStart=%h/.local/opt/freerdp-host/bin/freerdp-shadow-cli $subsystem /bind-address:127.0.0.1 /port:3388 /sec:tls /gfx-av1 /gfx-av2 /gfx-hevc +multitransport /quic /quic-web:$ORIGINS /stats-ipc /gfx-stats-period:5' \
            '$camera' > ~/.config/systemd/user/freerdp-shadow.service.d/demo.conf \
        && systemctl --user daemon-reload && systemctl --user enable --now freerdp-shadow.service" \
        > "$out/install.log" 2>&1 || { cat "$out/install.log"; die "the server did not install"; }
    # (a whole read, then the match: under pipefail, grep -q stopping early fails the pipe)
    listening() { [[ $(journal) == *"Listening on"* ]]; }
    for _ in $(seq 60); do listening && break; sleep 1; done
    listening || { journal | tail -20; die "the server is not listening"; }
    as "cat ~/.local/opt/freerdp-host/MANIFEST" > "$out/MANIFEST" 2> /dev/null
    as "cat ~/.config/freerdp/shadow/webtransport/hashes.json" > "$out/webtransport-hashes.json" 2> /dev/null
    echo "== bed $NAME up: $([ "$DESKTOP" = soul ] && head -1 "$out/soul.log" || as 'gnome-shell --version' 2> /dev/null), $(head -1 "$out/MANIFEST")"
    journal | grep -E "Listening on|QUIC|WebTransport|camera|subsystem" | sed -n 1,12p
}

down() {
    local out=${1:-$KIT/dist/demo-groups/bed}
    # a second down (record.sh's exit trap after its own down) must not write empty logs over the first's
    $PODMAN container exists "$NAME" || { echo "== bed $NAME: already down"; return 0; }
    mkdir -p "$out"
    journal > "$out/server.log" 2> /dev/null
    as "journalctl --user -o short-monotonic --no-pager" > "$out/session.log" 2> /dev/null
    $PODMAN rm -f "$NAME" > /dev/null 2>&1
    echo "== bed $NAME down (server log: $out/server.log)"
}

# eval_js <js>: GNOME Shell's Eval (the bed runs the shell with --unsafe-mode); prints (true, '<result>')
eval_js() {
    as "gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell --method org.gnome.Shell.Eval \"$1\""
}
scene() {
    local media=${DEMO_MEDIA:-$("$KIT/test/demo-assets.sh")} tmp
    tmp=$(mktemp -d)
    printf '%s\n' "The same desktop in every part: this text, and the video beside it." "" \
        "Sharp text tells 4:4:4 from 4:2:0: red on blue, blue on red, thin lines." "" \
        "The quick brown fox jumps over the lazy dog. 0123456789" > "$tmp/sample.txt"
    $PODMAN cp "$media/bunny.webm" "$NAME:/home/tester/bunny.webm" &&
        $PODMAN cp "$tmp/sample.txt" "$NAME:/home/tester/sample.txt" &&
        $PODMAN exec "$NAME" chown tester: /home/tester/bunny.webm /home/tester/sample.txt || die "no media"
    rm -rf "$tmp"
    if [ "$DESKTOP" = soul ]; then      # Soul: the video alone, the hand opens the rest
        soul_ask '{"do": "launch", "command": "mpv --loop=inf --no-audio --no-input-default-bindings --geometry=880x495 --title=\"Big Buck Bunny\" ~/bunny.webm"}' > /dev/null || die "the scene did not start"
        echo "== bed $NAME: scene playing (mpv on Soul)"
        return
    fi
    # Text Editor opens only this file (it would bring back the last run's tabs and drafts); a
    # picture opens in Image Viewer, a text in Text Editor (the test bed has ImageMagick's display)
    as "gsettings set org.gnome.TextEditor restore-session false; pkill -x gnome-text-editor; rm -rf ~/.local/share/org.gnome.TextEditor ~/.local/state/org.gnome.TextEditor; \
        xdg-mime default org.gnome.Loupe.desktop image/png image/jpeg; \
        xdg-mime default org.gnome.TextEditor.desktop text/plain" > /dev/null 2>&1
    as "systemctl --user stop demo-video demo-text 2> /dev/null; systemctl --user reset-failed demo-video demo-text 2> /dev/null; \
        systemd-run --user --unit=demo-video mpv --loop=inf --no-audio --no-input-default-bindings --geometry=880x495+60+80 \
            --title='Big Buck Bunny' ~/bunny.webm; systemd-run --user --unit=demo-text gnome-text-editor ~/sample.txt" \
        > /dev/null 2>&1
    sleep 3
    # the same places every time: the video at the left, the text at the right, both 495 high;
    # below them the room for Files (the clipboard entries)
    eval_js "global.get_window_actors().forEach(a => { const w = a.meta_window; const t = w.get_title(); \
        if (t === 'Big Buck Bunny') w.move_resize_frame(true, 30, 60, 880, 495); \
        else if (t.includes('Text Editor')) w.move_resize_frame(true, 930, 60, 640, 495); }); 'placed'" > /dev/null
    local v
    for _ in $(seq 10); do
        v=$(eval_js "Main.overview.hide(); Main.overview.visible" 2> /dev/null)
        [[ $v == *"'false'"* ]] && break
        sleep 1
    done
    as "systemctl --user is-active --quiet demo-video demo-text" || die "the scene did not start"
    echo "== bed $NAME: scene playing (mpv + Text Editor), overview ${v:-?}"
}

# camera: the check before an app opens the camera; it changes nothing (the product's setup is up's)
camera() {
    $PODMAN exec "$NAME" bash -c 'udevadm info -q property /dev/video41 | grep -E "ID_V4L|DEVNAME"' 2>&1
    local v found=0
    for _ in $(seq 20); do
        v=$(as "wpctl status 2> /dev/null | sed -n '/^Video/,/^Settings/p'" 2> /dev/null)
        [[ $v == *"FreeRDP Camera"* ]] && { found=1; break; }
        sleep 0.5
    done
    echo "$v"
    [ $found = 1 ] && { echo "== PipeWire has the FreeRDP Camera"; return 0; }
    echo "== PipeWire has no FreeRDP Camera; WirePlumber's last lines:"
    as "journalctl --user -u wireplumber -n 25 -o cat --no-pager" 2>&1
    return 1
}

case ${1:-} in
    up) shift; up "$@" ;;
    camera) camera ;;
    down) shift; down "$@" ;;
    as) shift; as "$@" ;;
    journal) journal ;;
    scene) scene ;;
    eval) shift; eval_js "$1" ;;
    ask) shift; soul_ask "$1" ;;
    *) sed -n '2,30p' "$0" >&2; exit 2 ;;
esac
