# shellcheck shell=bash
# VERSION, URL and SHA are lib.sh's associative arrays (declare -A), read by fetch() and unpack()
# shellcheck disable=SC2004,SC2034
# QUIC=1: the Linux host and client with FreeRDP's RDP over QUIC (-DWITH_QUIC=ON, ngtcp2 with its
# OpenSSL backend), for the QUIC probes only (.github/workflows/quic-host.yml). Never a product
# default: without QUIC=1 nothing here changes a build (QUIC_OPTS stays empty, so FreeRDP's
# configure command is the same, and quic_cache_check refuses a WITH_QUIC:BOOL=ON).
# QUIC_FREERDP=<40 hex>: the FreeRDP commit with WITH_QUIC (FreeRDP's feature-quic-3387).
# Sourced after build/lib.sh by build/build-sdl3-client.sh.

QUIC_OPTS=()

# quic_setup: with QUIC=1, the probe's pins (ngtcp2) and FreeRDP from QUIC_FREERDP
quic_setup() {
    [ -n "${QUIC:-}" ] || return 0
    local name version url sha n
    while read -r name version url sha; do
        VERSION[$name]=$version
        URL[$name]=$url
        SHA[$name]=$sha
    done < <(grep -v -E '^\s*(#|$)' "$KIT/test/quic-probe/sources.lock")
    if ! [[ ${QUIC_FREERDP:-} =~ ^[0-9a-f]{40}$ ]]; then
        echo "QUIC=1 needs QUIC_FREERDP=<a full FreeRDP commit, 40 hex>" >&2
        return 1
    fi
    for n in freerdp freerdp_host freerdp_linux_host; do
        SHA[$n]=$QUIC_FREERDP
        VERSION[$n]=quic-${QUIC_FREERDP:0:9}
    done
    QUIC_OPTS=(-DWITH_QUIC=ON)
    echo "== QUIC=1: FreeRDP $QUIC_FREERDP with WITH_QUIC, ngtcp2 ${VERSION[ngtcp2]}"
}

# quic_ngtcp2 [cmake options]: with QUIC=1, ngtcp2 static with its OpenSSL backend, after OpenSSL
quic_ngtcp2() {
    [ -n "${QUIC:-}" ] || return 0
    local pc
    cmake_dep ngtcp2 "$@" -DENABLE_OPENSSL=ON -DENABLE_LIB_ONLY=ON -DENABLE_STATIC_LIB=ON \
        -DENABLE_SHARED_LIB=OFF -DBUILD_TESTING=OFF -DOPENSSL_ROOT_DIR="$DEPS" -DOPENSSL_USE_STATIC_LIBS=ON
    for pc in libngtcp2 libngtcp2_crypto_ossl; do
        [ -f "$DEPS/lib/pkgconfig/$pc.pc" ] ||
            { echo "ngtcp2: no $pc.pc, its OpenSSL backend was not built (log/ngtcp2.log)" >&2; return 1; }
    done
}

# quic_cache_check <FreeRDP build dir>: QUIC=1 has WITH_QUIC:BOOL=ON; any other build has none
# (the products' FreeRDP has no WITH_QUIC, or has it OFF)
quic_cache_check() {
    local cache=$1/CMakeCache.txt
    if [ -n "${QUIC:-}" ]; then
        grep -q -x -F "WITH_QUIC:BOOL=ON" "$cache" ||
            { echo "QUIC=1: no WITH_QUIC:BOOL=ON in $cache" >&2; return 1; }
    elif grep -q -x -F "WITH_QUIC:BOOL=ON" "$cache"; then
        echo "WITH_QUIC:BOOL=ON in $cache without QUIC=1: the products keep QUIC off" >&2
        return 1
    fi
}
