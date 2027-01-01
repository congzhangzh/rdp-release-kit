#!/bin/bash
# Builds the portable SDL3 FreeRDP client inside the build container:
#
#   build-sdl3-client.sh <kit dir> <sources dir> <output dir>
#
# Each source in sources.lock is checked against its SHA-256, built as a
# static library into /work/deps, and FreeRDP's SDL3 client is linked against
# them. The result is <output dir>/sdl3-freerdp-<version>-linux-<arch>.tar.xz
# with the client, the licences of everything inside it and a manifest.
# It redirects the local camera (MS-RDPECAM, the rdpecam channel with its V4L2 backend).
#
# HOST=1 builds the Linux host instead: FreeRDP's shadow server
# (freerdp-shadow-cli) from freerdp_linux_host, with two subsystems, Mutter
# (GNOME, X11 or Wayland: Mutter's ScreenCast and RemoteDesktop APIs, PipeWire,
# libei) and X11 (any other X11 desktop); the server takes, at start, the first
# that finds a monitor. AV1 with libaom, AV2 with libavm, Opus sound; the
# session's clipboard (Mutter), its sound and a microphone (PipeWire, both
# subsystems); a client's camera as a v4l2loopback device (with a decoder-only LGPL FFmpeg:
# h264, mjpeg); logins through PAM. FreeRDP and every codec are linked statically; from the host it
# needs glibc, libgcc_s, PAM, libsystemd, PipeWire and the X11 libraries a
# desktop has (build/check-portable.sh checks that list). The result is
# <output dir>/freerdp-host-<version>-linux-<arch>.tar.xz, with a systemd user
# unit and a README (build/linux/). Also in it, off unless installed: the
# session manager freerdp-shadow-sesman (WITH_SHADOW_SESMAN), a root system
# unit on a port of its own that hands each connection to the shadow server of
# the GNOME session of the user it names. And freerdp-web-gateway (WITH_WEB_GATEWAY),
# the WebSocket for a web page that reaches the server through SSH only.
set -Eeuo pipefail

KIT=$1
SOURCES=$2
OUT=$3
WORK=/work
STAGE=$WORK/stage
# shellcheck source=build/lib.sh
. "$KIT/build/lib.sh"
# shellcheck source=build/quic.sh
. "$KIT/build/quic.sh"
# QUIC in the Linux host and client (build/quic.sh)
quic_setup on
# the session hub (freerdp-session-hub, connect by ID): one program beside the
# server's and the app's, in both archives. It needs ngtcp2, so it goes with QUIC. Nothing starts it
[ -z "$QUIC" ] || QUIC_OPTS+=(-DWITH_SESSION_HUB=ON)
# add_session_hub <package dir> <libraries it may need besides glibc>: from the build into bin/
add_session_hub() {
    local f
    [ -n "$QUIC" ] || return 0
    f=$(find "$STAGE" -type f -name freerdp-session-hub -perm -u+x | head -1)
    [ -n "$f" ] || { echo "no freerdp-session-hub in the build (WITH_SESSION_HUB, log/freerdp.log)" >&2; return 1; }
    cp "$f" "$1/bin/"
    strip --strip-debug "$1/bin/freerdp-session-hub"
    "$KIT/build/check-portable.sh" "$1/bin/freerdp-session-hub" 2.34 "$2"
    grep -a -q -F "freerdp-session-hub join <folder>" "$1/bin/freerdp-session-hub" ||
        { echo "freerdp-session-hub: no join in it" >&2; return 1; }
}
# add_web_gateway <package dir>: freerdp-web-gateway (the Linux host only), FreeRDP's own WebSocket in front of
# the server, for a web page without a direct way. It needs glibc and nothing else, and it says its options
add_web_gateway() {
    local f bin=$1/bin/freerdp-web-gateway said
    f=$(find "$STAGE" -type f -name freerdp-web-gateway -perm -u+x | head -1)
    [ -n "$f" ] || { echo "no freerdp-web-gateway in the build (WITH_WEB_GATEWAY, log/freerdp.log)" >&2; return 1; }
    cp "$f" "$bin"
    strip --strip-debug "$bin"
    "$KIT/build/check-portable.sh" "$bin" 2.34
    said=$("$bin" --help)
    for f in --origins --listen --server --from; do
        [[ $said == *"$f "* ]] || { echo "freerdp-web-gateway --help has no $f" >&2; return 1; }
    done
}
export PKG_CONFIG_PATH=$DEPS/lib/pkgconfig:$DEPS/lib64/pkgconfig
export CFLAGS="-O2 -fPIC"
export CXXFLAGS="-O2 -fPIC"
mkdir -p "$OUT"

if ! built zlib; then
    src=$(unpack zlib)
    (cd "$src" && ./configure --static --prefix="$DEPS" && make -j"$JOBS" install) \
        > "$WORK/log/zlib.log" 2>&1
    stamp zlib
fi

# The configuration and the CA certificates are the host's: /etc/ssl is
# where Debian, Ubuntu, Arch and SUSE keep them, and Fedora/RHEL link
# /etc/ssl/certs to theirs
if ! built openssl; then
    src=$(unpack openssl)
    (cd "$src" && ./Configure no-shared no-tests no-docs no-apps --prefix="$DEPS" --libdir=lib \
         --openssldir=/etc/ssl -fPIC && make -j"$JOBS" && make install_sw) \
        > "$WORK/log/openssl.log" 2>&1
    stamp openssl
fi
quic_ngtcp2

cmake_dep opus -DOPUS_BUILD_PROGRAMS=OFF -DOPUS_BUILD_TESTING=OFF
cmake_dep jansson -DJANSSON_BUILD_DOCS=OFF -DJANSSON_WITHOUT_TESTS=ON -DJANSSON_EXAMPLES=OFF
# libavm, AV2's reference (FreeRDP#13925 decodes with it), with the AVM
# release kit's options: its two ML encoder experiments off, which also keeps
# TensorFlow Lite and what it would download out of the build
cmake_dep avm -DENABLE_TESTS=0 -DENABLE_EXAMPLES=0 -DENABLE_DOCS=0 -DENABLE_TOOLS=0 \
    -DCONFIG_ML_PART_SPLIT=0 -DCONFIG_DIP_EXT_PRUNING=0

if ! built dav1d; then
    src=$(unpack dav1d)
    rm -rf "$WORK/build/dav1d"
    meson setup "$WORK/build/dav1d" "$src" --prefix="$DEPS" --libdir=lib --buildtype=release \
        --default-library=static -Denable_tools=false -Denable_tests=false \
        > "$WORK/log/dav1d.log" 2>&1
    meson install -C "$WORK/build/dav1d" >> "$WORK/log/dav1d.log" 2>&1
    stamp dav1d
fi

# libfuse, for the client's paste of a server's files and the host's shared drives
# (WITH_SHADOW_DRIVE): the library alone. Symbol versions off: a
# static library has no version script to resolve them. fusermount3 comes from the
# host: libfuse tries its bindir, then the PATH (--bindir, so no build path of ours
# is run on a user's machine); with none, or no /dev/fuse, the client logs it and
# offers no files, and the host logs it and mounts no drive. Static on the host too: a
# libfuse3.so of the build image (.so.3) would keep the server from starting where a
# distribution has another soname (.so.4 since fuse 3.17)
if ! built libfuse; then
    src=$(unpack libfuse)
    rm -rf "$WORK/build/libfuse"
    {
        meson setup "$WORK/build/libfuse" "$src" --prefix="$DEPS" --libdir=lib --bindir=/usr/bin \
            --buildtype=release \
            --default-library=static -Dutils=false -Dexamples=false -Dtests=false \
            -Denable-io-uring=false -Ddisable-libc-symbol-version=true
        ninja -C "$WORK/build/libfuse" -j"$JOBS" install
    } > "$WORK/log/libfuse.log" 2>&1
    stamp libfuse
fi

# libva for FFmpeg's VA-API code (the client's decoders, the host's H.264 encoder), loaded at run
# time: build/linux/va-shim/va-shim.c defines the
# va* functions FFmpeg calls and forwards them to libva.so.2 and libva-drm.so.2 through dlopen,
# so the client still starts where libva is not installed (no libva in its NEEDED). Its
# libva.pc and libva-drm.pc in $DEPS come first in PKG_CONFIG_PATH: FFmpeg's configure links its
# checks against the shim, never the image's libva.so (the build stops otherwise, below); the
# headers are the image's (libva-devel). Rebuilt when the file or the compiler changes
VASHIM_ID="$(sha256sum < "$KIT/build/linux/va-shim/va-shim.c" | cut -c1-16) $(toolchain_id)"
if [ "$(cat "$WORK/stamp/va-shim" 2> /dev/null)" != "$VASHIM_ID" ]; then
    echo "== va-shim"
    mkdir -p "$WORK/build/va-shim" "$DEPS/lib/pkgconfig"
    # shellcheck disable=SC2086 # CFLAGS: several options
    "${CC:-cc}" $CFLAGS -Wall -Wextra -Werror -c "$KIT/build/linux/va-shim/va-shim.c" \
        -o "$WORK/build/va-shim/va-shim.o"
    rm -f "$DEPS/lib/libvashim.a"
    ar rcs "$DEPS/lib/libvashim.a" "$WORK/build/va-shim/va-shim.o"
    VA_API=$(sed -n 's/^#define VA_VERSION_S *"\(.*\)"$/\1/p' /usr/include/va/va_version.h)
    # the .pc's own ${libdir}, not the shell's
    # shellcheck disable=SC2016
    printf '%s\n' "libdir=$DEPS/lib" '' 'Name: libva' \
        'Description: libva loaded at run time (the kit'"'"'s va-shim)' "Version: $VA_API" \
        'Libs: -L${libdir} -l:libvashim.a' 'Libs.private: -ldl' 'Cflags:' > "$DEPS/lib/pkgconfig/libva.pc"
    printf '%s\n' 'Name: libva-drm' 'Description: libva-drm loaded at run time (the kit'"'"'s va-shim)' \
        "Version: $VA_API" 'Requires: libva' 'Libs:' 'Cflags:' > "$DEPS/lib/pkgconfig/libva-drm.pc"
    echo "$VASHIM_ID" > "$WORK/stamp/va-shim"
fi

# libpng, for the clipboard's images (WINPR_UTILS_IMAGE_PNG), in the host and the client: a
# desktop's applications copy and paste PNG, RDP carries a bitmap (CF_DIB). Without it the
# client could not turn a copied PNG into the bitmap a server asks for, and offered a picture
# from the server as BMP only, which browsers do not paste (demo groups, 2026-12-12)
cmake_dep libpng -DPNG_SHARED=OFF -DPNG_STATIC=ON -DPNG_TESTS=OFF -DPNG_TOOLS=OFF

# --- HOST=1: the shadow server, its package; then done
if [ -n "${HOST:-}" ]; then
    # libaom, the AV1 encoder (its decoder stays: FreeRDP's av1.c includes
    # aom_decoder.h whenever libaom is there; dav1d still decodes), as the
    # Windows and macOS hosts build it
    cmake_dep aom -DENABLE_TESTS=OFF -DENABLE_EXAMPLES=OFF -DENABLE_DOCS=OFF -DENABLE_TOOLS=OFF
    # Kvazaar (BSD-3-Clause): HEVC in software in all four modes (4:2:0 and 4:4:4, 8 and 10 bit,
    # one library for both depths), for a machine whose GPU has no HEVC encoder
    cmake_dep kvazaar -DBUILD_TESTS=OFF -DBUILD_KVAZAAR_BINARY=OFF
    # the "-gpl" host only (GPL_HOST=1): x265 (GPL-2.0-or-later) as the HEVC encoder; the default
    # host never has it (build/check-no-ffmpeg.sh fails any archive with x265 code that
    # build/gpl-allow.txt does not name)
    GPL_OPTS=()
    if [ -n "${GPL_HOST:-}" ]; then
        x265_dep
        GPL_OPTS=(-DWITH_X265=ON -DWITH_GPL_CODECS=ON)
    fi
    # libei, the input of the Mutter (RemoteDesktop.ConnectToEIS) and the KWin
    # subsystem (org.kde.KWin.EIS.RemoteDesktop): the client library alone,
    # static, since AlmaLinux 9 has none and a desktop without GNOME 45 or
    # Plasma 6.1 or newer may not have it either
    if ! built libei; then
        src=$(unpack libei)
        rm -rf "$WORK/build/libei"
        meson setup "$WORK/build/libei" "$src" --prefix="$DEPS" --libdir=lib --buildtype=release \
            --default-library=static -Dlibei=enabled -Dlibeis=disabled -Dliboeffis=disabled \
            -Dtests=disabled > "$WORK/log/libei.log" 2>&1
        meson install -C "$WORK/build/libei" >> "$WORK/log/libei.log" 2>&1
        stamp libei
    fi

    # The shadow server's virtual camera (WITH_SHADOW_CAMERA, FreeRDP's server/shadow/camera): a
    # client's camera (MS-RDPECAM) written to a v4l2loopback device. It decodes H.264 with
    # FreeRDP's H.264 decoder and MJPG with freerdp_video_sample_convert, both through a static
    # FFmpeg of its own, with the client's guards: LGPL 2.1, the h264 and mjpeg decoders and the
    # h264 parser, avcodec, avutil and swscale, no programs. Its one encoder is h264_vaapi, H.264
    # on the GPU (PO, rdp-product-plan BACKLOG 54cfbda): VA-API through the kit's va-shim (above),
    # so the host starts without libva and then offers no H.264, as before; no software H.264
    # encoder (OpenH264 stays off), and FreeRDP offers H.264 only when its start-up probe opened
    # the GPU's encoder (freerdp_codec_supported(), then the quality floor). A WORK whose FFmpeg
    # was built with other options (the stamp knows the source only) builds it again
    # shellcheck disable=SC2054 # the commas are configure's
    HOST_FFOPTS=(--enable-static --disable-shared --enable-pic
        --disable-gpl --disable-nonfree --disable-version3
        --disable-autodetect --enable-pthreads --disable-everything
        --disable-programs --disable-doc --disable-network
        --disable-avformat --disable-avdevice --disable-avfilter --disable-swresample
        --enable-avcodec --enable-avutil --enable-swscale
        --enable-decoder=h264,mjpeg --enable-parser=h264
        --enable-vaapi --enable-encoder=h264_vaapi)
    HOST_FFOPTS_ID=$(printf '%s\n' "${HOST_FFOPTS[@]}" | sha256sum | cut -c1-16)
    [ "$(cat "$WORK/stamp/ffmpeg.options" 2> /dev/null)" = "$HOST_FFOPTS_ID" ] || rm -f "$WORK/stamp/ffmpeg"
    if ! built ffmpeg; then
        src=$(unpack ffmpeg)
        rm -rf "$WORK/build/ffmpeg"
        mkdir -p "$WORK/build/ffmpeg"
        FFCC=()
        [ ${#LAUNCHER[@]} = 0 ] || FFCC=(--cc="ccache ${CC:-gcc}")
        (cd "$WORK/build/ffmpeg" && "$src/configure" --prefix="$DEPS" --libdir="$DEPS/lib" "${FFCC[@]}" \
            "${HOST_FFOPTS[@]}") > "$WORK/log/ffmpeg.log" 2>&1
        ffcheck() {  # ffcheck <what> <ERE that a line of configure's summary must match>
            grep -q -E "$2" "$WORK/log/ffmpeg.log" ||
                { echo "ffmpeg: configure does not say $1 (log/ffmpeg.log)" >&2; exit 1; }
        }
        ffcheck "LGPL 2.1" '^License: LGPL version 2\.1 or later$'
        ffcheck pthreads '^threading support +pthreads$'
        case $(uname -m) in
            x86_64) ffcheck "nasm" '^x86 assembler +nasm$' ;;
            aarch64) ffcheck "NEON" '^NEON enabled +yes$' ;;
        esac
        ffsection() { sed -n "/^Enabled $1:\$/,/^\$/p" "$WORK/log/ffmpeg.log" | sed 1d | xargs; }
        [ "$(ffsection decoders)" = "h264 mjpeg" ] ||
            { echo "ffmpeg: decoders: '$(ffsection decoders)', not h264 and mjpeg alone (log/ffmpeg.log)" >&2; exit 1; }
        [ "$(ffsection parsers)" = "h264" ] ||
            { echo "ffmpeg: parsers: '$(ffsection parsers)', not h264 alone (log/ffmpeg.log)" >&2; exit 1; }
        [ "$(ffsection encoders)" = "h264_vaapi" ] ||
            { echo "ffmpeg: encoders: '$(ffsection encoders)', not h264_vaapi alone (log/ffmpeg.log)" >&2; exit 1; }
        [ "$(sed -n '/^External libraries providing hardware acceleration:$/,/^$/p' "$WORK/log/ffmpeg.log" | sed 1d | xargs)" = "vaapi" ] ||
            { echo "ffmpeg: hardware acceleration is not VA-API alone (log/ffmpeg.log)" >&2; exit 1; }
        # VA-API through the shim, as the client: configure's libva checks linked
        # $DEPS/lib/libvashim.a, and the libraries FFmpeg records name no libva.so
        if ! grep -q -F -e "-l:libvashim.a" "$WORK/build/ffmpeg/ffbuild/config.mak" ||
            grep -E '^EXTRALIBS.*-lva(-drm)?( |$)' "$WORK/build/ffmpeg/ffbuild/config.mak"; then
            echo "ffmpeg: its VA-API libraries are not the kit's va-shim (ffbuild/config.mak)" >&2
            exit 1
        fi
        echo "== ffmpeg (camera, H.264 on the GPU): LGPL 2.1, decoders $(ffsection decoders), parsers $(ffsection parsers), encoders $(ffsection encoders), VA-API through the va-shim"
        make -C "$WORK/build/ffmpeg" -j"$JOBS" install >> "$WORK/log/ffmpeg.log" 2>&1
        stamp ffmpeg
        echo "$HOST_FFOPTS_ID" > "$WORK/stamp/ffmpeg.options"
    fi
    # as the client: libavutil.a after libswscale.a, and libm, at the end of every link line
    FFLIBS="$DEPS/lib/libavutil.a $DEPS/lib/libvashim.a -ldl -lm -pthread"
    CAMERA_OPTS=(-DCMAKE_C_STANDARD_LIBRARIES="$FFLIBS" -DCMAKE_CXX_STANDARD_LIBRARIES="$FFLIBS"
        -DWITH_SHADOW_CAMERA=ON -DCHANNEL_RDPECAM=ON -DCHANNEL_RDPECAM_SERVER=ON
        -DWITH_FFMPEG=ON -DWITH_VIDEO_FFMPEG=ON -DWITH_SWSCALE=ON -DWITH_SWSCALE_LOADING=OFF
        -DWITH_DSP_FFMPEG=OFF -DWITH_FFMPEG_HWACCEL=ON)

    FREERDP=freerdp_linux_host
    host_source "$FREERDP"
    if overridden "$FREERDP"; then
        echo "== $FREERDP (local)"
    else
        echo "== $FREERDP ${VERSION[$FREERDP]}"
    fi
    src=$(unpack "$FREERDP")
    rm -rf "$STAGE"
    overridden "$FREERDP" || rm -rf "$WORK/build/$FREERDP"
    DEV=()
    if overridden "$FREERDP"; then
        if [ "${LTO:-}" = off ]; then
            DEV=(-DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF)
        else
            DEV=(-UCMAKE_INTERPROCEDURAL_OPTIMIZATION)
        fi
    fi
    # KDE Plasma (the KWin subsystem): the protocol files, compiled in with wayland-scanner
    PLASMA_WP=$(unpack plasma-wayland-protocols)
    WAYLAND_P=$(unpack wayland-protocols)
    # pkg-config sees /deps first, then the host's PipeWire and libsystemd
    # (sd-bus, and the journal for WLog's journald appender, WITH_SYSTEMD);
    # every other library FreeRDP could pick up from the image is turned off
    # below. The deprecated 3.x API is left out, as on Windows.
    configure "$WORK/build/$FREERDP" \
        env PKG_CONFIG_LIBDIR="$DEPS/lib/pkgconfig:/usr/lib64/pkgconfig:/usr/share/pkgconfig" \
        cmake -G Ninja -S "$src" -B "$WORK/build/$FREERDP" -DCMAKE_BUILD_TYPE=Release "${LAUNCHER[@]}" \
        -DCMAKE_INSTALL_PREFIX=/opt/freerdp -DCMAKE_PREFIX_PATH=$DEPS \
        -DCMAKE_SKIP_RPATH=ON -DBUILD_SHARED_LIBS=OFF -DBUILD_TESTING=OFF \
        -DCMAKE_EXE_LINKER_FLAGS="-static-libstdc++" \
        -DOPENSSL_ROOT_DIR=$DEPS -DOPENSSL_USE_STATIC_LIBS=ON \
        -DWITH_CLIENT=OFF -DWITH_CLIENT_COMMON=OFF -DWITH_CLIENT_CHANNELS=OFF \
        -DWITH_SERVER=ON -DWITH_SHADOW=ON -DWITH_SHADOW_X11=ON -DWITH_SHADOW_MUTTER=ON \
        -DWITH_SHADOW_SESMAN=ON -DWITH_SHADOW_PIPEWIRE=ON -DWINPR_UTILS_IMAGE_PNG=ON \
        -DWITH_WEB_GATEWAY=ON \
        -DWITH_SHADOW_KWIN=ON -DPLASMA_WAYLAND_PROTOCOLS_DIR="$PLASMA_WP/src/protocols" \
        -DWITH_SHADOW_WLROOTS=ON \
        -DWAYLAND_PROTOCOLS_DIR="$WAYLAND_P" \
        -DWITH_PROXY=OFF -DWITH_PLATFORM_SERVER=OFF -DWITH_SAMPLE=OFF -DWITH_WINPR_TOOLS=ON \
        -DWITH_X11=ON -DWITH_WAYLAND=OFF -DWITH_XCURSOR=OFF -DWITH_XRANDR=OFF \
        -DWITH_PULSE=OFF -DWITH_ALSA=OFF -DWITH_OSS=OFF -DWITH_CUPS=OFF -DWITH_PCSC=OFF \
        -DWITH_KRB5=OFF -DWITH_FUSE=OFF -DWITH_SOXR=OFF \
        -DWITH_OPENH264=OFF -DWITH_GFX_AV1=ON -DWITH_AOM=ON -DWITH_AOM_INTRABC_DV_FIX=ON -DWITH_DAV1D=ON -DWITH_AV1_VAAPI=ON -DWITH_OPUS=ON \
        -DWITH_GFX_AV2=ON -DWITH_AVM=ON -DWITH_SIMD=ON \
        -DWITH_GFX_AZURE=ON -DWITH_KVAZAAR=ON "${GPL_OPTS[@]}" \
        -DWITH_SYSTEMD=ON -DWITH_UNICODE_BUILTIN=ON -DWITH_INTERNAL_MD4=ON \
        -DWITH_INTERNAL_RC4=ON -DWITH_SSO_MIB=OFF \
        -DCHANNEL_URBDRC=ON -DCHANNEL_URBDRC_CLIENT=OFF -DCHANNEL_URBDRC_SERVER=ON -DWITH_SHADOW_USB=ON \
        -DCHANNEL_RDPDR=ON -DCHANNEL_RDPDR_SERVER=ON -DWITH_SHADOW_DRIVE=ON \
        -DWITHOUT_WINPR_3x_DEPRECATED=ON -DWITHOUT_FREERDP_3x_DEPRECATED=ON \
        -DWITH_RDPEUDP=ON -DWITH_RDPEUDP_SERVER=ON -DWITH_RDPEUDP_DEFAULT=OFF \
        -DWITH_MANPAGES=OFF "${CAMERA_OPTS[@]}" "${DEV[@]}" "${QUIC_OPTS[@]}" > "$WORK/log/freerdp.log" 2>&1
    quic_cache_check "$WORK/build/$FREERDP"
    # RDP's UDP (MS-RDPEMT reliable tunnel, FreeRDP's experimental WITH_RDPEUDP_SERVER, needs the
    # OpenSSL this host has): built in, offered only with /multitransport, which the unit has only
    # after `rdp-kit-server install --udp`. The server opens a UDP socket only when a client that
    # asked for UDP connects, on that connection's own address and port (a mesh address given by
    # --bind); through the session manager (a unix socket) it offers none and stays on TCP.
    for found in "WITH_RDPEUDP:BOOL=ON" "WITH_RDPEUDP_SERVER:BOOL=ON"; do
        grep -q -x -F "$found" "$WORK/build/$FREERDP/CMakeCache.txt" ||
            { echo "HOST=1: no $found in the CMake cache, no UDP (log/freerdp.log)" >&2; exit 1; }
    done
    # USB from a client (MS-RDPEUSB's server side, the bridge to the kernel's vhci-hcd): built in,
    # off at run time unless the host's admin turns it on (FREERDP_SHADOW_USB=on and an allow list:
    # README); no libusb here, the host only receives devices
    for found in "CHANNEL_URBDRC_SERVER:BOOL=ON" "WITH_SHADOW_USB:BOOL=ON" "CHANNEL_URBDRC_CLIENT:BOOL=OFF"; do
        grep -q -x -F "$found" "$WORK/build/$FREERDP/CMakeCache.txt" ||
            { echo "HOST=1: no $found in the CMake cache, no USB (log/freerdp.log)" >&2; exit 1; }
    done
    # a client's shared drives (MS-RDPEFS server side) at ~/RemoteDrives/<name>, with our static
    # libfuse: on at run time (FREERDP_SHADOW_DRIVE=off turns it off); the host's fusermount3 mounts
    for found in "CHANNEL_RDPDR_SERVER:BOOL=ON" "WITH_SHADOW_DRIVE:BOOL=ON"; do
        grep -q -x -F "$found" "$WORK/build/$FREERDP/CMakeCache.txt" ||
            { echo "HOST=1: no $found in the CMake cache, no shared drives (log/freerdp.log)" >&2; exit 1; }
    done
    grep -q -E "^FUSE3_(STATIC_)?LIBRARY_DIRS:INTERNAL=$DEPS/lib" "$WORK/build/$FREERDP/CMakeCache.txt" ||
        { echo "HOST=1: not our static libfuse (log/freerdp.log)" >&2; exit 1; }
    # the camera is in, with our static LGPL FFmpeg and never a library of the image
    for found in "WITH_SHADOW_CAMERA:BOOL=ON" "CHANNEL_RDPECAM_SERVER:BOOL=ON" \
        "WITH_SHADOW_MUTTER:BOOL=ON" "WITH_VIDEO_FFMPEG:BOOL=ON" "WITH_SWSCALE:BOOL=ON" \
        "AVCODEC_LIBRARIES:FILEPATH=$DEPS/lib/libavcodec.a" "AVUTIL_LIBRARIES:FILEPATH=$DEPS/lib/libavutil.a" \
        "SWSCALE_LIBRARIES:FILEPATH=$DEPS/lib/libswscale.a"; do
        grep -q -x -F "$found" "$WORK/build/$FREERDP/CMakeCache.txt" ||
            { echo "HOST=1: no $found in the CMake cache, no camera (log/freerdp.log)" >&2; exit 1; }
    done
    # H.264 on the GPU: FreeRDP's VA-API H.264 encoder through FFmpeg's h264_vaapi
    grep -q -x -F "WITH_FFMPEG_HWACCEL:BOOL=ON" "$WORK/build/$FREERDP/CMakeCache.txt" ||
        { echo "HOST=1: no WITH_FFMPEG_HWACCEL:BOOL=ON in the CMake cache, no H.264 on the GPU (log/freerdp.log)" >&2; exit 1; }
    # KDE Plasma: the KWin subsystem is in, with its clipboard (ext-data-control-v1 found)
    # sway: the wlroots subsystem is in (its wlr and virtual-keyboard protocol files are FreeRDP's
    # own, vendored; ext-image-copy-capture comes from the wayland-protocols pin)
    grep -q -x -F "WITH_SHADOW_WLROOTS:BOOL=ON" "$WORK/build/$FREERDP/CMakeCache.txt" ||
        { echo "HOST=1: no WITH_SHADOW_WLROOTS in the CMake cache, no sway (log/freerdp.log)" >&2; exit 1; }
    grep -q -x -F "WITH_SHADOW_KWIN:BOOL=ON" "$WORK/build/$FREERDP/CMakeCache.txt" ||
        { echo "HOST=1: no WITH_SHADOW_KWIN in the CMake cache, no KDE Plasma (log/freerdp.log)" >&2; exit 1; }
    if grep -q "no ext-data-control-v1.xml" "$WORK/log/freerdp.log"; then
        echo "HOST=1: the KWin subsystem has no clipboard (no ext-data-control-v1.xml)" >&2
        exit 1
    fi
    # HEVC through the GFX channel's Azure extension, Kvazaar its encoder in software
    for found in "WITH_GFX_AZURE:BOOL=ON" "WITH_KVAZAAR:BOOL=ON"; do
        grep -q -x -F "$found" "$WORK/build/$FREERDP/CMakeCache.txt" ||
            { echo "HOST=1: no $found in the CMake cache, no HEVC (log/freerdp.log)" >&2; exit 1; }
    done
    # x265 in the -gpl host, and never in the default one
    if [ -n "${GPL_HOST:-}" ]; then
        for found in "WITH_X265:BOOL=ON" "WITH_GPL_CODECS:BOOL=ON"; do
            grep -q -x -F "$found" "$WORK/build/$FREERDP/CMakeCache.txt" ||
                { echo "GPL_HOST=1: no $found in the CMake cache (log/freerdp.log)" >&2; exit 1; }
        done
    elif grep -q -x -F "WITH_X265:BOOL=ON" "$WORK/build/$FREERDP/CMakeCache.txt"; then
        echo "HOST=1: x265 in the default host" >&2
        exit 1
    fi
    # what the host must have found: both subsystems' libraries and the encoders
    for found in PIPEWIRE SYSTEMD LIBEI PC_AOM PC_AVM KVAZAAR; do
        grep -q "^${found}_FOUND:INTERNAL=1" "$WORK/build/$FREERDP/CMakeCache.txt" ||
            { echo "HOST=1: $found not found (log/freerdp.log)" >&2; exit 1; }
    done
    # AV1 4:2:0 encoded on the GPU through VA-API (libva loaded at run time), libaom as the fallback
    grep -q '^WITH_AV1_VAAPI:BOOL=ON' "$WORK/build/$FREERDP/CMakeCache.txt" ||
        { echo "HOST=1: WITH_AV1_VAAPI is not on (log/freerdp.log)" >&2; exit 1; }
    grep -q -E '^PAM_LIBRARY:FILEPATH=/' "$WORK/build/$FREERDP/CMakeCache.txt" ||
        { echo "HOST=1: PAM not found (log/freerdp.log)" >&2; exit 1; }
    grep -q -E "^PNG_LIBRARY[A-Z_]*:FILEPATH=$DEPS/" "$WORK/build/$FREERDP/CMakeCache.txt" ||
        { echo "HOST=1: not our static libpng (log/freerdp.log)" >&2; exit 1; }
    # the same pkg-config view as the configure: a CMakeLists change (a local SRC_freerdp) makes
    # ninja re-run CMake from this call's environment, and without it the host's own libraries
    # (wayland-client) would be found and the NEEDED check below would fail
    env PKG_CONFIG_LIBDIR="$DEPS/lib/pkgconfig:/usr/lib64/pkgconfig:/usr/share/pkgconfig" \
        cmake --build "$WORK/build/$FREERDP" >> "$WORK/log/freerdp.log" 2>&1
    DESTDIR=$STAGE cmake --install "$WORK/build/$FREERDP" >> "$WORK/log/freerdp.log" 2>&1
    ccache_stats

    ARCH=$(uname -m)
    # the -gpl host: "-gpl" last, so no glob for the default one (freerdp-host-*-linux-<arch>.tar.xz:
    # the README, test/demo-shadow-multimon.sh, the release's checksums) can take it
    NAME=freerdp-host-${VERSION[$FREERDP]}-linux-$ARCH${GPL_HOST:+-gpl}${OVERRIDES:+-local}
    PKG=$WORK/pkg/$NAME
    rm -rf "$WORK/pkg"
    mkdir -p "$PKG/bin" "$PKG/licenses"
    # what a desktop has: PAM, libsystemd (sd-bus, the journal), PipeWire, X11
    # and its extensions
    HOST_LIBS='libpam\.so\.0|libsystemd\.so\.0|libpipewire-0\.3\.so\.0|libwayland-client\.so\.0|libxkbcommon\.so\.0|libX11\.so\.6|libXext\.so\.6|libXdamage\.so\.1|libXfixes\.so\.3|libXinerama\.so\.1|libXtst\.so\.6'
    # the -gpl host: x265 is built with -ffast-math (its CMakeLists.txt:591), so GCC vectorises its
    # libm calls into libmvec, glibc's own vector maths on x86_64 since 2.22, in the same package as
    # libm on every distribution (next87 round 46554075064: the default hosts, Kvazaar included,
    # need no libmvec). Its symbols are still held to glibc 2.34 below
    [ -z "${GPL_HOST:-}" ] || HOST_LIBS+='|libmvec\.so\.1'
    # freerdp-shadow-sesman: its own README section and unit; the unit names the
    # shadow server's path (/opt/freerdp-host/bin), so its built-in default
    # (the install prefix) does not count
    for tool in freerdp-shadow-cli freerdp-shadow-sesman winpr-hash; do
        f=$(find "$STAGE" -type f -name "$tool*" -perm -u+x | head -1)
        [ -n "$f" ] || { echo "HOST=1: no $tool in the build" >&2; exit 1; }
        cp "$f" "$PKG/bin/$tool"
        strip --strip-debug "$PKG/bin/$tool"
        "$KIT/build/check-portable.sh" "$PKG/bin/$tool" 2.34 "$HOST_LIBS"
    done
    add_session_hub "$PKG" "$HOST_LIBS"
    add_web_gateway "$PKG"
    # the unit logs with WLOG_APPENDER=journald: WinPR's journald appender must be
    # in it (before FreeRDP#14029 WITH_SYSTEMD=ON left it out without a word).
    # -W: names not cut short; grep without -q reads it all (pipefail)
    readelf -W --dyn-syms "$PKG/bin/freerdp-shadow-cli" | grep ' sd_journal_stream_fd' > /dev/null ||
        { echo "HOST=1: no journald appender in freerdp-shadow-cli (sd_journal_stream_fd)" >&2; exit 1; }
    # the camera's code is in the server, the FFmpeg it links says LGPL 2.1, and its licence
    # goes with it (LICENSE.md and the LGPL 2.1 only, as the client's)
    grep -a -q -F "camera: no v4l2loopback device" "$PKG/bin/freerdp-shadow-cli" ||
        { echo "HOST=1: no camera in freerdp-shadow-cli" >&2; exit 1; }
    # the shared drives are in the server (their log tag), and libfuse3 is no library of the host's
    # (check-portable.sh above: only HOST_LIBS)
    grep -a -q -F "com.freerdp.server.shadow.drive" "$PKG/bin/freerdp-shadow-cli" ||
        { echo "HOST=1: no shared drives (com.freerdp.server.shadow.drive) in freerdp-shadow-cli" >&2; exit 1; }
    # UDP is in the server: its /multitransport switch, and the tunnel's own words
    grep -a -q -F "Offer clients the UDP multitransport tunnel" "$PKG/bin/freerdp-shadow-cli" &&
        grep -a -q -F "proposing a reliable UDP tunnel" "$PKG/bin/freerdp-shadow-cli" ||
        { echo "HOST=1: no UDP (/multitransport) in freerdp-shadow-cli" >&2; exit 1; }
    # and the session manager relays it (--udp): FreeRDP's UDP listener in freerdp-shadow-sesman
    grep -a -q -F "relayed to each user's shadow server" "$PKG/bin/freerdp-shadow-sesman" ||
        { echo "HOST=1: no UDP relay (--udp) in freerdp-shadow-sesman" >&2; exit 1; }
    # the USB bridge is in the server (its log tag)
    grep -a -q -F "com.freerdp.server.shadow.usb" "$PKG/bin/freerdp-shadow-cli" ||
        { echo "HOST=1: no USB bridge (com.freerdp.server.shadow.usb) in freerdp-shadow-cli" >&2; exit 1; }
    for lib in avcodec avutil swscale; do
        grep -a -q -F "lib$lib license: LGPL version 2.1 or later" "$DEPS/lib/lib$lib.a" ||
            { echo "ffmpeg: lib$lib.a does not say LGPL 2.1" >&2; exit 1; }
    done
    mkdir -p "$PKG/licenses/ffmpeg"
    cp "$WORK/src/ffmpeg/LICENSE.md" "$WORK/src/ffmpeg/COPYING.LGPLv2.1" "$PKG/licenses/ffmpeg/"
    cp "$KIT/build/linux/freerdp-shadow.service" "$KIT/build/linux/freerdp-shadow-sesman.service" "$PKG/"
    cp "$KIT/build/linux/host-README.txt" "$PKG/README.txt"
    licenses "$PKG/licenses" "$FREERDP" openssl ${QUIC:+ngtcp2} opus dav1d aom avm kvazaar libei libpng zlib jansson libfuse \
        plasma-wayland-protocols wayland-protocols
    # the two licences of the KDE protocol files compiled in (LICENSES/, which licenses() skips)
    cp "$PLASMA_WP/LICENSES/LGPL-2.1-or-later.txt" "$PLASMA_WP/LICENSES/MIT-CMU.txt" \
        "$PKG/licenses/plasma-wayland-protocols/"
    # where the LGPL source is: a release asset beside this archive (build/lgpl-sources.sh)
    cat > "$PKG/NOTICE" << NOTICE
freerdp-shadow-cli contains code generated by wayland-scanner from two protocol files of
KDE's plasma-wayland-protocols ${VERSION[plasma-wayland-protocols]}, dpms.xml and
zkde-screencast-unstable-v1.xml, licensed under the GNU Lesser General Public License 2.1
or later (licenses/plasma-wayland-protocols/LGPL-2.1-or-later.txt).

Their source is the release asset $(lgpl_source_names),
in the same release of rdp-release-kit as this archive: KDE's release tarball, unchanged
(SHA-256 ${SHA[plasma-wayland-protocols]}).

The rest of the server's source is the FreeRDP commit named in MANIFEST, and the kit's build
scripts are those of the kit commit it names, both public: the server can be rebuilt with a
changed copy of those files.
NOTICE
    # the KWin subsystem's code is in the server (its log tag)
    grep -a -q -F "com.freerdp.server.shadow.kwin" "$PKG/bin/freerdp-shadow-cli" ||
        { echo "HOST=1: no KWin subsystem (com.freerdp.server.shadow.kwin) in freerdp-shadow-cli" >&2; exit 1; }
    # and the wlroots subsystem's (sway)
    grep -a -q -F "com.freerdp.server.shadow.wlroots" "$PKG/bin/freerdp-shadow-cli" ||
        { echo "HOST=1: no wlroots subsystem (com.freerdp.server.shadow.wlroots) in freerdp-shadow-cli" >&2; exit 1; }
    # the protocol files FreeRDP vendors for it, compiled in: each carries its own notice (MIT:
    # virtual-keyboard, wlr-virtual-pointer; HPND-sell-variant: wlr-output-management)
    mkdir -p "$PKG/licenses/wlroots-protocols"
    cp "$src"/server/shadow/Wlroots/protocols/*.xml "$PKG/licenses/wlroots-protocols/"
    # the -gpl host: x265's licence, and where the corresponding source is
    if [ -n "${GPL_HOST:-}" ]; then
        licenses "$PKG/licenses" x265
        gpl_host_notice "$PKG"
    fi
    {
        echo "FreeRDP's shadow server for Linux ${VERSION[$FREERDP]}, $ARCH, built $(date -u +%F)"
        # shellcheck source=/dev/null
        echo "build environment: $(. /etc/os-release && echo "$PRETTY_NAME"), $(ldd --version | head -1)"
        override_manifest
        [ "${DEV[0]:-}" != -DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF ] || echo "LTO off (local build)"
        echo
        manifest_kit_line
        manifest_upstream_line
        echo "sources (sources.lock):"
        for name in "$FREERDP" openssl ${QUIC:+ngtcp2} opus dav1d aom avm kvazaar libei libpng zlib jansson libfuse ffmpeg \
            plasma-wayland-protocols wayland-protocols ${GPL_HOST:+x265}; do
            printf '  %-18s %-10s %s %s\n' "$name" "${VERSION[$name]}" "${SHA[$name]}" "$(manifest_url "$name")"
        done
        echo "vendored in FreeRDP (server/shadow/Wlroots/protocols, licenses/wlroots-protocols/):"
        echo "  virtual-keyboard-unstable-v1.xml (MIT), wlr-virtual-pointer-unstable-v1.xml (MIT),"
        echo "  wlr-output-management-unstable-v1.xml (HPND-sell-variant)"
        echo "ffmpeg configuration: $(sed -n 's/^#define FFMPEG_CONFIGURATION "\(.*\)"$/\1/p' "$WORK/build/ffmpeg/config.h")"
        echo
        echo "from the host (readelf -d bin/freerdp-shadow-cli):"
        readelf -d "$PKG/bin/freerdp-shadow-cli" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/  \1/p'
    } > "$PKG/MANIFEST"
    XZ_OPT=${OVERRIDES:+-1} tar -C "$WORK/pkg" -cJf "$OUT/$NAME.tar.xz" "$NAME"
    (cd "$OUT" && sha256sum "$NAME.tar.xz" > "$NAME.tar.xz.sha256")
    echo "== done: $OUT/$NAME.tar.xz"
    exit 0
fi

cmake_dep freetype -DFT_DISABLE_ZLIB=ON -DFT_DISABLE_BZIP2=ON -DFT_DISABLE_PNG=ON \
    -DFT_DISABLE_HARFBUZZ=ON -DFT_DISABLE_BROTLI=ON
# no libusb in SDL: in a rebuild ours is there already, static, and SDL stops at it
cmake_dep sdl3 -DSDL_HIDAPI_LIBUSB=OFF -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF
cmake_dep sdl3_ttf -DSDLTTF_VENDORED=OFF -DSDLTTF_HARFBUZZ=OFF -DSDLTTF_PLUTOSVG=OFF \
    -DSDLTTF_SAMPLES=OFF

# libusb, for USB redirection (MS-RDPEUSB: FreeRDP's urbdrc, /usb:id:<vid>:<pid>): the library
# alone, without udev (its hotplug then listens to the kernel's netlink; no libudev to need).
# The device nodes are the host's: a user without write access to /dev/bus/usb/<bus>/<dev>
# (a udev rule, or root) gets the device listed but not opened, and the client logs it
if ! built libusb; then
    src=$(unpack libusb)
    (cd "$src" && ./configure --prefix="$DEPS" --libdir="$DEPS/lib" --disable-shared --enable-static \
         --disable-udev --disable-examples-build --disable-tests-build &&
         make -j"$JOBS" install) > "$WORK/log/libusb.log" 2>&1
    stamp libusb
fi

# nv-codec-headers (MIT, headers only): ffnvcodec.pc and the headers of FFmpeg's NVDEC and CUDA
# code. Their loader opens libcuda.so.1 and libnvcuvid.so.1 with dlopen when a decoder asks for
# NVDEC, so the client needs no NVIDIA library to start
if ! built nv-codec-headers; then
    src=$(unpack nv-codec-headers)
    make -C "$src" PREFIX="$DEPS" install > "$WORK/log/nv-codec-headers.log" 2>&1
    stamp nv-codec-headers
fi

# FFmpeg, the client's HEVC decoder (/gfx:HEVC asks for it, AV1 stays the default), its H.264
# one (AVC, offered only when asked: WITH_GFX_H264_DEFAULT=OFF below) and, on the GPU only, AV1.
# LGPL 2.1 only, never GPL, nonfree or version 3; the decoders and parsers of these codecs alone,
# static, no programs. libswscale too: FreeRDP's h264_ffmpeg.c needs it (WITH_SWSCALE stays
# OFF, that is FreeRDP's own image scaling). Its SIMD code stays on: nasm on x86_64 (in the
# image), NEON on aarch64, picked at run time for the CPU. --disable-autodetect also turns
# the threads off, so pthreads by name: HEVC decodes on several cores.
# On the GPU (WITH_FFMPEG_HWACCEL below): VA-API through DRM render nodes (no X11, no libdrm:
# FreeRDP names the render node, every /dev/dri/renderD* in turn) and NVDEC, for H.264 and HEVC
# (AV1 keeps FreeRDP's own VA-API path, then dav1d). NVDEC is free code (ffnvcodec, cuda:
# FFmpeg's CUDA device through dynlink); --enable-cuda-nvcc, libnpp and cuda-llvm are the
# nonfree or CUDA-compiler parts and stay off. Both load their libraries at run time: libva
# through the shim above, libcuda and libnvcuvid through ffnvcodec's loader. The build stops
# unless configure says LGPL 2.1, pthreads, the assembly, these two decoders and four
# hwaccels, no encoder, and links its libva checks against the shim; its summary (the CPU
# extensions compiled in) stays at the top of log/ffmpeg.log. A WORK whose FFmpeg was built with
# other options (the stamp knows the source only) builds it again
# shellcheck disable=SC2054 # the commas are configure's
FFOPTS=(--enable-static --disable-shared --enable-pic
    --disable-gpl --disable-nonfree --disable-version3
    --disable-autodetect --enable-pthreads --disable-everything
    --disable-programs --disable-doc --disable-network
    --disable-avformat --disable-avdevice --disable-avfilter --disable-swresample
    --enable-avcodec --enable-avutil --enable-swscale
    --enable-vaapi --enable-ffnvcodec --enable-cuda --enable-nvdec
    --enable-hwaccel=h264_vaapi,hevc_vaapi,h264_nvdec,hevc_nvdec
    --enable-decoder=hevc,h264 --enable-parser=hevc,h264)
FFOPTS_ID=$(printf '%s\n' "${FFOPTS[@]}" | sha256sum | cut -c1-16)
[ "$(cat "$WORK/stamp/ffmpeg.options" 2> /dev/null)" = "$FFOPTS_ID" ] || rm -f "$WORK/stamp/ffmpeg"
if ! built ffmpeg; then
    src=$(unpack ffmpeg)
    rm -rf "$WORK/build/ffmpeg"
    mkdir -p "$WORK/build/ffmpeg"
    FFCC=()
    [ ${#LAUNCHER[@]} = 0 ] || FFCC=(--cc="ccache ${CC:-gcc}")
    (cd "$WORK/build/ffmpeg" && "$src/configure" --prefix="$DEPS" --libdir="$DEPS/lib" "${FFCC[@]}" \
        "${FFOPTS[@]}") > "$WORK/log/ffmpeg.log" 2>&1
    ffcheck() {  # ffcheck <what> <ERE that a line of configure's summary must match>
        grep -q -E "$2" "$WORK/log/ffmpeg.log" ||
            { echo "ffmpeg: configure does not say $1 (log/ffmpeg.log)" >&2; exit 1; }
    }
    ffcheck "LGPL 2.1" '^License: LGPL version 2\.1 or later$'
    ffcheck pthreads '^threading support +pthreads$'
    case $(uname -m) in
        x86_64) ffcheck "nasm" '^x86 assembler +nasm$' ;;
        aarch64) ffcheck "NEON" '^NEON enabled +yes$' ;;
    esac
    # a section of the summary, its names sorted (configure prints them in columns)
    ffsection() { sed -n "/^$1:\$/,/^\$/p" "$WORK/log/ffmpeg.log" | sed 1d | xargs -n1 | sort | xargs; }
    ffexpect() {  # ffexpect <section> <its names, sorted>
        [ "$(ffsection "$1")" = "$2" ] ||
            { echo "ffmpeg: $1: '$(ffsection "$1")', not '$2' (log/ffmpeg.log)" >&2; exit 1; }
    }
    ffexpect "Enabled decoders" "h264 hevc"
    ffexpect "Enabled parsers" "h264 hevc"
    ffexpect "Enabled hwaccels" "h264_nvdec h264_vaapi hevc_nvdec hevc_vaapi"
    ffexpect "Enabled encoders" ""
    ffexpect "External libraries providing hardware acceleration" "cuda ffnvcodec nvdec vaapi"
    # VA-API through the shim: configure's libva checks linked $DEPS/lib/libvashim.a, and the
    # libraries FFmpeg records for libavutil name no libva.so
    if ! grep -q -F -e "-l:libvashim.a" "$WORK/build/ffmpeg/ffbuild/config.mak" ||
        grep -E '^EXTRALIBS.*-lva(-drm)?( |$)' "$WORK/build/ffmpeg/ffbuild/config.mak"; then
        echo "ffmpeg: its VA-API libraries are not the kit's va-shim (ffbuild/config.mak)" >&2
        exit 1
    fi
    echo "== ffmpeg: LGPL 2.1, decoders $(ffsection "Enabled decoders"), hwaccels $(ffsection "Enabled hwaccels"), $(grep -E '^(runtime cpu detection|x86 assembler|AVX2 enabled|AVX-512 enabled|NEON enabled) ' \
        "$WORK/log/ffmpeg.log" | sed -E 's/  +/ /' | paste -sd, -)"
    make -C "$WORK/build/ffmpeg" -j"$JOBS" install >> "$WORK/log/ffmpeg.log" 2>&1
    stamp ffmpeg
    echo "$FFOPTS_ID" > "$WORK/stamp/ffmpeg.options"
fi

# FreeRDP: only the SDL3 client. Its native X11/Wayland helpers would make
# libX11 and libwayland-client hard dependencies, so they are hidden (the
# client then uses SDL's own window handling for RAIL moves). MD4 and RC4
# are FreeRDP's own: OpenSSL 3 has them only in its legacy provider, and
# NTLM needs them. Sound plays through PulseAudio, the one library the
# client needs from the host besides glibc and libgcc_s. libgcc stays
# shared: linked statically, GCC's unwinder uses _dl_find_object, which
# RHEL 9 backports to glibc 2.34 but other glibc 2.34 systems lack.
echo "== freerdp ${VERSION[freerdp]}"
src=$(unpack freerdp)
# always a fresh configure: a kept CMake cache would keep options that
# were removed from this script, and the release must match a clean build.
# A local FreeRDP (build/overrides.sh) keeps its tree, for quick rebuilds.
rm -rf "$STAGE"
overridden freerdp || rm -rf "$WORK/build/freerdp"
# LTO=off (a local FreeRDP only): no link-time optimisation, whose code
# generation at the link ccache cannot keep, for the quickest rebuild.
# The kept build tree remembers that: without LTO=off the setting is
# dropped again (-U), and FreeRDP chooses, as for a release
DEV=()
if overridden freerdp; then
    if [ "${LTO:-}" = off ]; then
        DEV=(-DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF)
    else
        DEV=(-UCMAKE_INTERPROCEDURAL_OPTIMIZATION)
    fi
fi
# PKG_CONFIG_LIBDIR: pkg-config sees /deps only, so FreeRDP does not find
# the host's wayland-client either.
# FFmpeg: HEVC through the GFX channel's Azure extension (WITH_GFX_AZURE), decoded by
# libavcodec (WITH_VIDEO_FFMPEG; no sound through it, WITH_DSP_FFMPEG=OFF, which would also
# want libswresample). H.264 is built but offered only when asked for (/gfx:AVC420 or AVC444,
# /gfx:HEVC:i420,AVC420): WITH_GFX_H264_DEFAULT=OFF, so a client given no codec offers what it did
# before FFmpeg came in. FreeRDP's FindFFmpeg finds the static libraries by name, in the order
# avcodec, avutil, swscale, and libswscale.a needs libavutil.a after it, and libm: both go at
# the end of every link line (CMAKE_<LANG>_STANDARD_LIBRARIES; without it the link misses
# av_csp_* in libswscale's format.o). The va-shim after both (libavcodec.a and libavutil.a call
# the va* functions; FindFFmpeg takes no Libs.private), the dlopen it calls is glibc's own.
# On the GPU (WITH_FFMPEG_HWACCEL): FFmpeg's hardware decoders, VA-API and NVDEC (above), each
# tried when FreeRDP's decoder order asks for it, software decoding where they cannot
FFLIBS="$DEPS/lib/libavutil.a $DEPS/lib/libvashim.a -lm -pthread"
# QUIC: FreeRDP's link line names libngtcp2_crypto_ossl.a after libssl.a, so without link-time
# optimisation (LTO=off) its SSL_set_quic_tls_* stay undefined; OpenSSL once more at the end
[ -z "$QUIC" ] || FFLIBS+=" $DEPS/lib/libssl.a $DEPS/lib/libcrypto.a"
# Camera redirection (MS-RDPECAM): the rdpecam client channel with its V4L2 backend (only the
# kernel's videodev2.h), without libusb (WITH_RDPECAM_UVC_H264=OFF: no libusb-1.0.so to need;
# the formats V4L2 lists, MJPG and H.264 included, are passed through as they are). The movie
# and GStreamer backends are off by name: neither would be found (no avformat, no GStreamer
# under /deps), but their options would stay ON in the cache and in /buildconfig
CAMERA_CLIENT_OPTS=(-DCHANNEL_RDPECAM=ON -DCHANNEL_RDPECAM_CLIENT=ON -DWITH_RDPECAM_UVC_H264=OFF
    -DWITH_RDPECAM_MOVIE=OFF -DWITH_RDPECAM_GSTREAMER=OFF)
# UDP (MS-RDPEUDP, experimental in FreeRDP; needs OpenSSL, which this client has): built in, used
# only when asked for (/multitransport:udp; RDP Kit Client's "Use UDP when the server offers it").
# WITH_RDPEUDP_DEFAULT=OFF (FreeRDP release-20261129.3) keeps a client given no /multitransport on
# TCP; no UDP server side in a client
UDP_CLIENT_OPTS=(-DWITH_RDPEUDP=ON -DWITH_RDPEUDP_DEFAULT=OFF -DWITH_RDPEUDP_SERVER=OFF)
configure "$WORK/build/freerdp" env PKG_CONFIG_LIBDIR="$DEPS/lib/pkgconfig" \
    cmake -G Ninja -S "$src" -B "$WORK/build/freerdp" -DCMAKE_BUILD_TYPE=Release "${LAUNCHER[@]}" \
    -DCMAKE_INSTALL_PREFIX=/opt/freerdp -DCMAKE_PREFIX_PATH=$DEPS \
    -DCMAKE_SKIP_RPATH=ON -DBUILD_SHARED_LIBS=OFF -DBUILD_TESTING=OFF \
    -DCMAKE_EXE_LINKER_FLAGS="-static-libstdc++" \
    -DCMAKE_C_STANDARD_LIBRARIES="$FFLIBS" -DCMAKE_CXX_STANDARD_LIBRARIES="$FFLIBS" \
    -DOPENSSL_ROOT_DIR=$DEPS -DOPENSSL_USE_STATIC_LIBS=ON \
    -DCMAKE_DISABLE_FIND_PACKAGE_X11=ON \
    -DWITH_CLIENT=ON -DWITH_CLIENT_SDL=ON -DWITH_CLIENT_SDL3=ON -DWITH_CLIENT_SDL2=OFF \
    -DWITH_SDL_LINK_SHARED=OFF -DWITH_X11=OFF -DWITH_WAYLAND=OFF \
    -DWITH_SERVER=OFF -DWITH_SAMPLE=OFF \
    -DWITH_PULSE=ON -DWITH_ALSA=OFF -DWITH_OSS=OFF -DWITH_CUPS=OFF -DWITH_PCSC=OFF \
    -DWITH_KRB5=OFF -DWITH_FUSE=ON -DWITH_SWSCALE=OFF \
    -DWITH_FFMPEG=ON -DWITH_VIDEO_FFMPEG=ON -DWITH_DSP_FFMPEG=OFF -DWITH_FFMPEG_HWACCEL=ON \
    -DWITH_GFX_AZURE=ON -DWITH_GFX_H264_DEFAULT=OFF \
    -DWITH_OPENH264=OFF -DWITH_GFX_AV1=ON -DWITH_DAV1D=ON -DWITH_AV1_VAAPI=ON -DWITH_OPUS=ON \
    -DWITH_GFX_AV2=ON -DWITH_AVM=ON \
    -DWITH_SYSTEMD=OFF -DWITH_UNICODE_BUILTIN=ON -DWITH_INTERNAL_MD4=ON \
    -DWITH_INTERNAL_RC4=ON -DWITH_SSO_MIB=OFF -DCHANNEL_URBDRC=ON -DCHANNEL_URBDRC_CLIENT=ON \
    -DWINPR_UTILS_IMAGE_PNG=ON \
    -DWITH_MANPAGES=OFF "${CAMERA_CLIENT_OPTS[@]}" "${UDP_CLIENT_OPTS[@]}" "${DEV[@]}" \
    "${QUIC_OPTS[@]}" > "$WORK/log/freerdp.log" 2>&1
quic_cache_check "$WORK/build/freerdp"
grep -q -e "AV1 decoder: dav1d" -e "configuration kept" "$WORK/log/freerdp.log"
# the camera channel and its V4L2 backend; no libusb, movie or GStreamer backend (a FreeRDP
# without these options would build no camera: CMake only warns about an option it does not know)
for found in "CHANNEL_RDPECAM_CLIENT:BOOL=ON" "WITH_RDPECAM_UVC_H264:BOOL=OFF" \
    "WITH_RDPECAM_MOVIE:BOOL=OFF" "WITH_RDPECAM_GSTREAMER:BOOL=OFF"; do
    grep -q -x -F "$found" "$WORK/build/freerdp/CMakeCache.txt" ||
        { echo "freerdp: no $found in its CMake cache, no camera (log/freerdp.log)" >&2; exit 1; }
done
# AV1 4:2:0 on the GPU through VA-API (libva loaded at run time: only its headers here, from
# the image's libva-devel), dav1d as the fallback per stream
grep -q -e "AV1 decoder: VA-API first" -e "configuration kept" "$WORK/log/freerdp.log"
# HEVC and H.264 through our static LGPL FFmpeg, never a library of the image; H.264 not
# offered by default (a FreeRDP without WITH_GFX_H264_DEFAULT would offer it: CMake only
# warns about an option it does not know, so the cache must have it)
for found in "AVCODEC_LIBRARIES:FILEPATH=$DEPS/lib/libavcodec.a" "AVUTIL_LIBRARIES:FILEPATH=$DEPS/lib/libavutil.a" \
    "SWSCALE_LIBRARIES:FILEPATH=$DEPS/lib/libswscale.a" "WITH_GFX_AZURE:BOOL=ON" "WITH_VIDEO_FFMPEG:BOOL=ON" \
    "WITH_GFX_H264_DEFAULT:BOOL=OFF" "WITH_FFMPEG_HWACCEL:BOOL=ON"; do
    grep -q -x -F "$found" "$WORK/build/freerdp/CMakeCache.txt" ||
        { echo "freerdp: no $found in its CMake cache (log/freerdp.log)" >&2; exit 1; }
done
# UDP built in but not the default (a FreeRDP without WITH_RDPEUDP_DEFAULT would switch to UDP
# whenever a server offers it: CMake only warns about an option it does not know)
for found in "WITH_RDPEUDP:BOOL=ON" "WITH_RDPEUDP_DEFAULT:BOOL=OFF" "WITH_RDPEUDP_SERVER:BOOL=OFF"; do
    grep -q -x -F "$found" "$WORK/build/freerdp/CMakeCache.txt" ||
        { echo "freerdp: no $found in its CMake cache, UDP (log/freerdp.log)" >&2; exit 1; }
done
# USB redirection through our static libusb, never the image's libusb1-devel (its .so would
# be one more library the client needs on the user's machine)
for found in "CHANNEL_URBDRC_CLIENT:BOOL=ON" "LIBUSB_1_LIBRARY:FILEPATH=$DEPS/lib/libusb-1.0.a"; do
    grep -q -x -F "$found" "$WORK/build/freerdp/CMakeCache.txt" ||
        { echo "freerdp: no $found in its CMake cache, no USB (log/freerdp.log)" >&2; exit 1; }
done
# the clipboard's pictures in PNG through our static libpng (above), never the image's
grep -q -x -F "WINPR_UTILS_IMAGE_PNG:BOOL=ON" "$WORK/build/freerdp/CMakeCache.txt" &&
    grep -q -E "^PNG_LIBRARY[A-Z_]*:FILEPATH=$DEPS/" "$WORK/build/freerdp/CMakeCache.txt" ||
    { echo "freerdp: not our static libpng, no PNG on the clipboard (log/freerdp.log)" >&2; exit 1; }
# the same pkg-config view as the configure (/deps only): ninja re-runs CMake from this call's
# environment after a CMakeLists change in a local SRC_freerdp, and would find the host's
# wayland-client without it
env PKG_CONFIG_LIBDIR="$DEPS/lib/pkgconfig" cmake --build "$WORK/build/freerdp" >> "$WORK/log/freerdp.log" 2>&1
DESTDIR=$STAGE cmake --install "$WORK/build/freerdp" >> "$WORK/log/freerdp.log" 2>&1
ccache_stats

# --- package: the client, licences, manifest
ARCH=$(uname -m)
NAME=sdl3-freerdp-${VERSION[freerdp]}-linux-$ARCH${OVERRIDES:+-local}
PKG=$WORK/pkg/$NAME
rm -rf "$WORK/pkg"
mkdir -p "$PKG/bin" "$PKG/licenses"
cp "$STAGE/opt/freerdp/bin/sdl-freerdp" "$PKG/bin/"
strip --strip-debug "$PKG/bin/sdl-freerdp"
add_session_hub "$PKG" ""
# the camera's V4L2 backend is in the client
grep -a -q -F "rdpecam-v4l.client" "$PKG/bin/sdl-freerdp" ||
    { echo "freerdp: no rdpecam V4L2 backend in sdl-freerdp" >&2; exit 1; }
# and USB redirection (urbdrc's log tag)
grep -a -q -F "com.freerdp.channels.urbdrc.client" "$PKG/bin/sdl-freerdp" ||
    { echo "freerdp: no urbdrc (USB redirection) in sdl-freerdp" >&2; exit 1; }
# the libavcodec it links (ours, by the CMake cache check above) is LGPL: what avcodec_license()
# returns. Looked for in the library, not the client: a static link takes only what is called,
# and FreeRDP calls neither avcodec_license() nor avcodec_configuration(), so their strings are
# not in the client
for lib in avcodec avutil swscale; do
    grep -a -q -F "lib$lib license: LGPL version 2.1 or later" "$DEPS/lib/lib$lib.a" ||
        { echo "ffmpeg: lib$lib.a does not say LGPL 2.1" >&2; exit 1; }
done
# FFmpeg's GPU decoders are in the client (each hwaccel's name, linked through its decoder's
# hardware configurations), and libva, libcuda and libnvcuvid are loaded at run time, not linked
for hw in h264_vaapi hevc_vaapi h264_nvdec hevc_nvdec; do
    grep -a -q -x -F "$hw" <(strings -n 8 "$PKG/bin/sdl-freerdp") ||
        { echo "ffmpeg: no $hw hwaccel in sdl-freerdp" >&2; exit 1; }
done
if readelf -d "$PKG/bin/sdl-freerdp" | grep -E '\(NEEDED\).*\[(libva|libva-drm|libcuda|libnvcuvid)\.so'; then
    echo "freerdp: sdl-freerdp links libva or NVIDIA's libraries (loaded at run time only)" >&2
    exit 1
fi
licenses "$PKG/licenses" freerdp sdl3 sdl3_ttf freetype openssl ${QUIC:+ngtcp2} opus dav1d avm libpng zlib jansson \
    libfuse libusb
# its LICENSE points at this file, which licenses() does not match
cp "$WORK/src/libfuse/LGPL2.txt" "$PKG/licenses/libfuse/"
# FFmpeg: its LICENSE.md and the LGPL 2.1 it is built under; the GPL and LGPL 3 texts of its
# source tree are left out (licenses() would take every COPYING*), none of that code is in
mkdir -p "$PKG/licenses/ffmpeg"
cp "$WORK/src/ffmpeg/LICENSE.md" "$WORK/src/ffmpeg/COPYING.LGPLv2.1" "$PKG/licenses/ffmpeg/"
# nv-codec-headers has no licence file: the MIT notice heads each header (its loader is compiled
# into FFmpeg), each header's own notice, as it is
mkdir -p "$PKG/licenses/nv-codec-headers"
for h in "$WORK"/src/nv-codec-headers/include/ffnvcodec/*.h; do
    echo "== include/ffnvcodec/$(basename "$h")"
    sed -n '1,/\*\//p' "$h"
    echo
done > "$PKG/licenses/nv-codec-headers/LICENSE"
grep -q 'Permission is hereby granted, free of charge' "$PKG/licenses/nv-codec-headers/LICENSE"
# shellcheck source=build/launcher.sh
. "$KIT/build/launcher.sh"
add_launcher "$PKG" linux "$ARCH"
check_launcher "$PKG"
{
    echo "sdl3-freerdp ${VERSION[freerdp]} for Linux $ARCH, built $(date -u +%F)"
    # shellcheck source=/dev/null
    echo "build environment: $(. /etc/os-release && echo "$PRETTY_NAME"), $(ldd --version | head -1)"
    override_manifest
    [ "${DEV[0]:-}" != -DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF ] || echo "LTO off (local build)"
    echo
    manifest_kit_line
    manifest_upstream_line
    echo "sources (sources.lock):"
    for name in freerdp sdl3 sdl3_ttf freetype openssl ${QUIC:+ngtcp2} opus dav1d avm libpng zlib jansson libfuse ffmpeg \
        nv-codec-headers; do
        printf '  %-9s %-8s %s %s\n' "$name" "${VERSION[$name]}" "${SHA[$name]}" "$(manifest_url "$name")"
    done
    echo "ffmpeg configuration: $(sed -n 's/^#define FFMPEG_CONFIGURATION "\(.*\)"$/\1/p' "$WORK/build/ffmpeg/config.h")"
    echo "libva: loaded at run time through the kit's build/linux/va-shim/va-shim.c, not linked"
    echo "$LAUNCHER_MANIFEST"
    echo
    "$PKG/bin/sdl-freerdp" /buildconfig 2> /dev/null | tr ' ' '\n' | grep -E '^WITH_' | sort
} > "$PKG/MANIFEST"
grep -q -x -F "WITH_FFMPEG_HWACCEL=ON" "$PKG/MANIFEST" ||
    { echo "freerdp: /buildconfig does not say WITH_FFMPEG_HWACCEL=ON" >&2; exit 1; }
"$KIT/build/check-portable.sh" "$PKG/bin/sdl-freerdp"
# a local build is compressed quickly: 0.5 s instead of 9 s, 10 % larger
XZ_OPT=${OVERRIDES:+-1} tar -C "$WORK/pkg" -cJf "$OUT/$NAME.tar.xz" "$NAME"
(cd "$OUT" && sha256sum "$NAME.tar.xz" > "$NAME.tar.xz.sha256")
echo "== done: $OUT/$NAME.tar.xz"
