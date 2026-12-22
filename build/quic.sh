# shellcheck shell=bash
# QUIC_OPTS is read by the scripts that source this file
# shellcheck disable=SC2034
# QUIC in the products (Boss Cong, 2026-12-03): FreeRDP's RDP over QUIC (-DWITH_QUIC=ON, ngtcp2
# static with its OpenSSL backend) in the hosts and the SDL clients (Linux, Windows, macOS; the
# Windows and macOS hosts since 2026-12-22: "so all support connect from web directly").
# It stays opt-in when they run: /quic on the client, /quic on the shadow server or --quic on the
# session manager. Off in the web client (a browser has no UDP; build-wasm does not source this).
# ngtcp2 is pinned in sources.lock.
# Sourced after build/lib.sh by build/build-sdl3-client.sh, build-windows-client.sh and
# build-macos-client.sh.

QUIC=""
QUIC_OPTS=()

# quic_setup on|off: this build's FreeRDP with QUIC or without it
quic_setup() {
    case ${1:-} in
        on)
            QUIC=1
            QUIC_OPTS=(-DWITH_QUIC=ON)
            echo "== QUIC: FreeRDP with WITH_QUIC, ngtcp2 ${VERSION[ngtcp2]}"
            ;;
        off)
            QUIC=""
            QUIC_OPTS=(-DWITH_QUIC=OFF)
            ;;
        *)
            echo "quic_setup on|off" >&2
            return 1
            ;;
    esac
}

# quic_ngtcp2 [cmake options]: with QUIC, ngtcp2 static with its OpenSSL backend, after OpenSSL
quic_ngtcp2() {
    [ -n "$QUIC" ] || return 0
    local pc
    cmake_dep ngtcp2 "$@" -DENABLE_OPENSSL=ON -DENABLE_LIB_ONLY=ON -DENABLE_STATIC_LIB=ON \
        -DENABLE_SHARED_LIB=OFF -DBUILD_TESTING=OFF -DOPENSSL_ROOT_DIR="$DEPS" -DOPENSSL_USE_STATIC_LIBS=ON
    for pc in libngtcp2 libngtcp2_crypto_ossl; do
        [ -f "$DEPS/lib/pkgconfig/$pc.pc" ] ||
            { echo "ngtcp2: no $pc.pc, its OpenSSL backend was not built (log/ngtcp2.log)" >&2; return 1; }
    done
}

# quic_cache_check <FreeRDP build dir>: a QUIC build has WITH_QUIC:BOOL=ON, any other has not
quic_cache_check() {
    local cache=$1/CMakeCache.txt
    if [ -n "$QUIC" ]; then
        grep -q -x -F "WITH_QUIC:BOOL=ON" "$cache" ||
            { echo "QUIC: no WITH_QUIC:BOOL=ON in $cache (log/freerdp.log)" >&2; return 1; }
    elif grep -q -x -F "WITH_QUIC:BOOL=ON" "$cache"; then
        echo "WITH_QUIC:BOOL=ON in $cache: this build keeps QUIC off" >&2
        return 1
    fi
}

# quic_program_check <freerdp-shadow-cli>: with QUIC the program has the listener itself, not only
# its switch, and WebTransport for browsers (/quic-web); without it neither
quic_program_check() {
    local text="listening for RDP over QUIC through a relay"
    if [ -n "$QUIC" ]; then
        if ! grep -a -q -F "$text" "$1" || ! grep -a -q -F "quic-web-host" "$1"; then
            echo "HOST=1: no QUIC (/quic, /quic-web) in $(basename "$1")" >&2
            return 1
        fi
    elif grep -a -q -F "$text" "$1"; then
        echo "HOST=1: QUIC in $(basename "$1"): this build keeps it off" >&2
        return 1
    fi
}
