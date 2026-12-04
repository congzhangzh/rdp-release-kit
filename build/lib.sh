# shellcheck shell=bash
# Shared helpers for the build scripts, sourced inside the build container.
# Expects KIT, SOURCES and WORK to be set.
#
# sources.lock lines: name version url sha256
#   url git+<repo url>  the source is that git commit, and the last column
#                       is the commit id instead of a SHA-256
# A tarball whose name is listed in signed.lock must also carry a valid
# signature (<url>.asc) by the key fingerprint given there, checked against
# the keys in keys/.

# a failure inside $(...) must stop the build too (a failed signature
# check in fetch, for one)
shopt -s inherit_errexit

declare -A VERSION URL SHA SIGNER SIGEXT
while read -r name version url sha; do
    VERSION[$name]=$version
    URL[$name]=$url
    SHA[$name]=$sha
done < <(grep -v -E '^\s*(#|$)' "$KIT/sources.lock")
if [ -f "$KIT/signed.lock" ]; then
    while read -r name fpr ext; do
        SIGNER[$name]=$fpr
        SIGEXT[$name]=${ext:-asc}
    done < <(grep -v -E '^\s*(#|$)' "$KIT/signed.lock")
fi

# used by the scripts that source this file
# shellcheck disable=SC2034
JOBS=$(nproc)
DEPS=$WORK/deps
mkdir -p "$WORK/log" "$WORK/stamp" "$SOURCES"

# ccache, when the container has it and the host script mounted a cache
# (CCACHE_DIR): CMake gets it as the launcher of both compilers (C++ too,
# FreeRDP's own WITH_CCACHE covers C only), Meson finds it by itself. The
# paths under /work are the same on every run, so a fresh build tree
# still hits. base_dir stays empty, whatever a ccache.conf says: it makes
# the source paths relative but not FreeRDP's -fmacro-prefix-map, so
# __FILE__ and the binary change; without it a build from the cache is
# byte for byte the build without it.
# SDL builds with a precompiled header, which ccache takes only with
# pch_defines,time_macros. The statistics count this build only.
LAUNCHER=()
if [ -n "${CCACHE_DIR:-}" ] && command -v ccache > /dev/null; then
    export CCACHE_BASEDIR='' CCACHE_MAXSIZE=${CCACHE_MAXSIZE:-5G}
    export CCACHE_SLOPPINESS=pch_defines,time_macros
    LAUNCHER=(-DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache)
    ccache --zero-stats > /dev/null
fi

# ccache_stats: this build's hits, misses and uncached calls, if ccache ran
ccache_stats() {
    [ -n "${CCACHE_DIR:-}" ] && command -v ccache > /dev/null || return 0
    echo "== ccache: $(ccache --print-stats | awk -F'\t' '
        $1 == "direct_cache_hit" || $1 == "preprocessed_cache_hit" { hit += $2 }
        $1 == "cache_miss" { miss = $2 }
        $1 ~ /^(could_not_use_precompiled_header|called_for_link|called_for_preprocessing)$/ { unc += $2 }
        END { printf "%d hits, %d misses, %d not cacheable", hit, miss, unc }')"
}

# download <url> <file>: curl with retries, then the same path on a mirror where the
# origin has one (download.savannah.gnu.org timed out on 2026-11-23 and failed a round;
# ftp.openbsd.org refused GitHub's runners three times on 2026-12-03, cdn.openbsd.org is its CDN);
# whatever comes back is checked against sources.lock's SHA-256 or signature after
download() {
    local url=$1 file=$2 alt=
    curl -fsSL --retry 5 --retry-all-errors --connect-timeout 30 -o "$file" "$url" && return 0
    case $url in
        https://download.savannah.gnu.org/releases/*)
            alt=https://mirror.csclub.uwaterloo.ca/nongnu/${url#https://download.savannah.gnu.org/releases/} ;;
        https://ftp.openbsd.org/pub/OpenBSD/*)
            alt=https://cdn.openbsd.org/pub/OpenBSD/${url#https://ftp.openbsd.org/pub/OpenBSD/} ;;
    esac
    [ -n "$alt" ] || return 1
    echo "== $(basename "$url"): the origin failed, trying $alt" >&2
    curl -fsSL --retry 5 --retry-all-errors --connect-timeout 30 -o "$file" "$alt"
}

# fetch <name>: the verified source archive in $SOURCES, path on stdout.
# Every step is checked explicitly: fetch runs as "$(fetch) || return 1",
# and bash ignores set -e inside a function called that way.
fetch() {
    local name=$1 url=${URL[$1]} file tmp try
    if [[ $url == git+* ]]; then
        file=$SOURCES/$name-${SHA[$name]}.tar
        if [ ! -f "$file" ]; then
            tmp=$(mktemp -d) || return 1
            git -C "$tmp" init -q || return 1
            # git has no retry option; servers answer 5xx now and then
            for try in 1 2 3 4 5; do
                git -C "$tmp" fetch -q --depth 1 "${url#git+}" "${SHA[$name]}" && break
                [ $try = 5 ] && { echo "$name: git fetch failed" >&2; return 1; }
                sleep $((try * 10))
            done
            if [ "$(git -C "$tmp" rev-parse FETCH_HEAD)" != "${SHA[$name]}" ]; then
                echo "$name: fetched commit is not ${SHA[$name]}" >&2
                return 1
            fi
            git -C "$tmp" archive --prefix="$name/" -o "$file.part" FETCH_HEAD || return 1
            mv "$file.part" "$file" || return 1
            rm -rf "$tmp"
        fi
    else
        file=$SOURCES/$(basename "$url")
        if [ ! -f "$file" ]; then
            download "$url" "$file.part" || return 1
            mv "$file.part" "$file" || return 1
        fi
        if ! echo "${SHA[$name]}  $file" | sha256sum -c --quiet - >&2; then
            echo "$name: $(basename "$file") does not match its SHA-256 in sources.lock" >&2
            return 1
        fi
        if [ -n "${SIGNER[$name]:-}" ]; then
            verify_signature "$name" "$file" || return 1
        fi
    fi
    echo "$file"
}

# verify_signature <name> <file>: <file>.asc (or the extension signed.lock gives, .sig) is a
# good signature by SIGNER
verify_signature() {
    local name=$1 file=$2 home status ext=${SIGEXT[$1]:-asc}
    [ -f "$file.$ext" ] || download "${URL[$name]}.$ext" "$file.$ext"
    home=$(mktemp -d)
    gpg --homedir "$home" --batch --quiet --import "$KIT"/keys/*.asc 2> /dev/null
    status=$(gpg --homedir "$home" --batch --status-fd 1 --verify "$file.$ext" "$file" 2> /dev/null)
    rm -rf "$home"
    if ! grep -q "^\[GNUPG:\] VALIDSIG ${SIGNER[$name]} " <<< "$status"; then
        echo "$name: no valid signature by ${SIGNER[$name]} on $(basename "$file")" >&2
        return 1
    fi
}

# unpack <name>: a fresh copy of the source in $WORK/src/<name>, path on
# stdout; an overridden source is synced from its local directory instead
unpack() {
    local name=$1 file p
    if overridden "$name"; then
        sync_override "$name" || return 1
        echo "$WORK/src/$name"
        return 0
    fi
    file=$(fetch "$name") || return 1
    rm -rf "${WORK:?}/src/$name"
    mkdir -p "$WORK/src/$name"
    tar -xf "$file" --strip-components=1 -C "$WORK/src/$name" || return 1
    # the kit's patches for it, in order (build/patches/<name>/*.patch, each saying why), then
    # those of one kind of build only (patch_files)
    while IFS= read -r p; do
        git -C "$WORK/src/$name" apply -p1 "$p" >&2 || { echo "unpack: $p does not apply to $name" >&2; return 1; }
        echo "== $name: ${p#"$KIT"/build/patches/"$name"/}" >&2
    done < <(patch_files "$name")
    # FreeRDP's own revision is the release it is built as (its .source_version, read by its
    # CMake): the client names it, the SDL overlay by that name alone (FreeRDP 644432f19), not
    # by the development version a release is built from (3.33.2-dev0). Every platform, since
    # every build unpacks here; a local override (above) keeps its own git revision
    case $name in
        freerdp | freerdp_host | freerdp_mac_host | freerdp_linux_host)
            printf 'release-%s\n' "${VERSION[$name]}" > "$WORK/src/$name/.source_version" ;;
    esac
    echo "$WORK/src/$name"
}

# patch_files <name>: the kit's patches for <name>, one per line in the order they apply:
# build/patches/<name>/*.patch, then build/patches/<name>/$PATCH_SET/*.patch when the build
# script set PATCH_SET (one kind of build only: the Windows host's FFmpeg, PATCH_SET=host)
patch_files() {
    local p
    for p in "$KIT"/build/patches/"$1"/*.patch ${PATCH_SET:+"$KIT"/build/patches/"$1"/"$PATCH_SET"/*.patch}; do
        [ -f "$p" ] && echo "$p"
    done
    return 0
}

# patches_id <name>: the hash of the kit's patches for <name> (patch_files), nothing without
# any; it joins the build stamp, so a changed patch builds the source again
patches_id() {
    local files
    mapfile -t files < <(patch_files "$1")
    [ "${#files[@]}" -gt 0 ] || return 0
    cat "${files[@]}" | sha256sum | cut -c1-16
}

# overridden <name>: the host script mounted a local directory for <name>
# (build/overrides.sh)
overridden() {
    [[ " ${OVERRIDES:-} " == *" $1 "* ]]
}

# host_source <name>: HOST=1 builds FreeRDP from <name> (freerdp_host,
# freerdp_mac_host, freerdp_linux_host), not from freerdp. A local SRC_freerdp
# alone would be ignored while the package is still named -local with an
# OVERRIDE line in its MANIFEST, so stop and say which SRC_ to set
host_source() {
    if overridden freerdp && ! overridden "$1"; then
        echo "HOST=1 builds FreeRDP from $1, not freerdp: set SRC_$1=<dir> (SRC_freerdp alone is not used)" >&2
        exit 1
    fi
}

# sync_override <name>: $WORK/src/<name> becomes the files listed in
# $WORK/override/<name>.list, copied by content: a file whose content did
# not change keeps its time stamp and Ninja or make leaves it alone.
# Copying the time stamps instead (rsync -t, cp -p) would break that: going
# back to an older commit gives a changed file an older time, and it looks
# built. The marker .override holds the list of the last sync: only those
# files are deleted when the checkout drops them, so what a build makes in
# the tree (an autotools build in place) stays.
sync_override() {
    local name=$1 dst=$WORK/src/$1 list=$WORK/override/$1.list
    # last unpacked from sources.lock: start over
    if [ ! -f "$dst/.override" ]; then
        rm -rf "${dst:?}"
        mkdir -p "$dst"
        touch "$dst/.override"
    fi
    # a tracked file deleted in the checkout is still listed: skip it
    rsync -rlp --checksum --ignore-missing-args --files-from="$list" \
        "${OVERRIDE_ROOT:-/override}/$name/" "$dst/" || return 1
    # files the last sync brought that the checkout no longer has
    comm -23 <(sort "$dst/.override") <(sort "$list") | (cd "$dst" && xargs -r -d '\n' rm -f --)
    cp "$list" "$dst/.override"
}

# override_manifest: one line per overridden source, for the MANIFEST
# the MANIFEST's kit line: the kit commit this build came from (GITHUB_SHA in CI, else git, else unknown);
# the release number is chosen later, at publish time, so a consumer reads it from its own pin
manifest_kit_line() {
    local c=${GITHUB_SHA:-}
    [ -n "$c" ] || c=$(git -C "$KIT" rev-parse HEAD 2> /dev/null) || c=unknown
    echo "kit: rdp-release-kit $c"
}
# a source's URL for the MANIFEST: sources.lock's, with a git source's "git+" and ".git" dropped, so it
# is the repository's own web address (a tarball keeps its download URL)
manifest_url() {
    local u=${URL[$1]#git+}
    echo "${u%.git}"
}
# the MANIFEST's freerdp-upstream line: the upstream master commit our FreeRDP pin branches from and how many
# of our commits sit on top, from pins.notes' base column ("FreeRDP master @ <sha> (<date>) +<N>"; the RM keeps
# it current at each pin: the build fetches FreeRDP without history, so it cannot work it out)
manifest_upstream_line() {
    local base
    base=$(awk -F'|' '$1 ~ /^change freerdp +$/ { print $2; exit }' "$KIT/pins.notes")
    [[ $base =~ master\ @\ ([0-9a-f]{40})\ \(([0-9-]+)\)\ \+([0-9]+) ]] || return 0
    echo "freerdp-upstream: master ${BASH_REMATCH[1]} +${BASH_REMATCH[3]}"
}
override_manifest() {
    local name var
    for name in ${OVERRIDES:-}; do
        var=OVERRIDE_$name
        echo "OVERRIDE $name: local directory ${!var} (not from sources.lock)"
    done
}

# toolchain_id: what compiles the dependencies, the first line of its
# --version (emcc, else $CC or cc); a script whose compiler sits behind a
# CMake toolchain file sets TOOLCHAIN_ID itself
toolchain_id() {
    if [ -n "${TOOLCHAIN_ID:-}" ]; then
        echo "$TOOLCHAIN_ID"
    elif command -v emcc > /dev/null; then
        emcc --version | head -1
    else
        "${CC:-cc}" --version 2> /dev/null | head -1
    fi
}

# built <name>: true if <name> is already in $DEPS from the same source and
# the same compiler; a dependency is rebuilt when either changes (remove
# the work tree to force it)
built() {
    if overridden "$1"; then
        echo "== $1 (local)"
        return 1
    fi
    local pid
    pid=$(patches_id "$1")
    if [ "$(cat "$WORK/stamp/$1" 2> /dev/null)" = "${SHA[$1]} $(toolchain_id)${pid:+ patches $pid}" ]; then
        echo "== $1 ${VERSION[$1]} (built)"
        return 0
    fi
    echo "== $1 ${VERSION[$1]}"
    return 1
}

# stamp <name>: <name> is in $DEPS; a local build is stamped as such, so
# the next build from sources.lock rebuilds it
stamp() {
    if overridden "$1"; then
        echo "local" > "$WORK/stamp/$1"
    else
        local pid
        pid=$(patches_id "$1")
        echo "${SHA[$1]} $(toolchain_id)${pid:+ patches $pid}" > "$WORK/stamp/$1"
    fi
}

# configure <build dir> <command...>: runs a configure command (CMake, or
# an autotools ./configure in <build dir>), but not again for a build tree
# already configured by the same command (a local source keeps its tree;
# Ninja reruns CMake when a CMake file of the project changes, and make
# reruns automake and config.status when a Makefile.am or configure.ac
# does). Under Emscripten a configure takes 17 s, xrdp's about 10 s.
configure() {
    local dir=$1 sum
    shift
    sum=$(printf '%s\n' "$@" | sha256sum | cut -d' ' -f1)
    if [ -f "$dir/build.ninja" ] || [ -f "$dir/config.status" ] &&
        [ "$(cat "$dir/.configured" 2> /dev/null)" = "$sum" ]; then
        echo "== configuration kept (same options)"
        return 0
    fi
    rm -f "$dir/.configured"
    "$@" || return 1
    echo "$sum" > "$dir/.configured"
}

# cmake_dep <name> [cmake options]: a CMake project, static, into $DEPS
cmake_dep() {
    local name=$1 src
    shift
    built "$name" && return 0
    src=$(unpack "$name")
    # a local source keeps its build tree: Ninja rebuilds what changed
    overridden "$name" || rm -rf "${WORK:?}/build/$name"
    cmake -G Ninja -S "$src" -B "$WORK/build/$name" -DCMAKE_BUILD_TYPE=Release "${LAUNCHER[@]}" \
        -DCMAKE_INSTALL_PREFIX="$DEPS" -DCMAKE_INSTALL_LIBDIR=lib \
        -DCMAKE_PREFIX_PATH="$DEPS" -DBUILD_SHARED_LIBS=OFF \
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON "$@" > "$WORK/log/$name.log" 2>&1
    cmake --build "$WORK/build/$name" >> "$WORK/log/$name.log" 2>&1
    cmake --install "$WORK/build/$name" >> "$WORK/log/$name.log" 2>&1
    stamp "$name"
}

# licenses <dir> <name...>: copies each source's licence files to <dir>/<name>
licenses() {
    local dir=$1 name
    shift
    for name in "$@"; do
        mkdir -p "$dir/$name"
        find "$WORK/src/$name" -maxdepth 2 -type f \( -iname 'LICENSE*' -o -iname 'COPYING*' \
            -o -iname 'LICENCE*' -o -iname 'FTL.TXT' -o -iname 'GPLv2.TXT' \) \
            -exec cp {} "$dir/$name/" \;
    done
}

# lgpl_source_names: the release asset with the Linux host's LGPL source, KDE's
# plasma-wayland-protocols tarball unchanged (build/lgpl-sources.sh makes it, the host's NOTICE
# names it)
lgpl_source_names() {
    echo "lgpl-source-plasma-wayland-protocols-${VERSION[plasma-wayland-protocols]}.tar.xz"
}

# x265_dep [cmake options]: x265 (GPL-2.0-or-later) static into $DEPS, 8 and 10 bit in one
# libx265.a (x265_api_get(8) and (10)), as its build/linux/multilib.sh makes it without 12 bit:
# the 10-bit library without the C API, then the 8-bit one linked with it, the two merged. No
# libnuma (the package would need the host's), no command line program. For the "-gpl" host only.
x265_dep() {
    built x265 && return 0
    local src b=$WORK/build/x265
    src=$(unpack x265)
    rm -rf "$b"
    mkdir -p "$b/10" "$b/8"
    cmake -G Ninja -S "$src/source" -B "$b/10" -DCMAKE_BUILD_TYPE=Release "${LAUNCHER[@]}" "$@" \
        -DHIGH_BIT_DEPTH=ON -DEXPORT_C_API=OFF -DENABLE_SHARED=OFF -DENABLE_CLI=OFF \
        -DENABLE_LIBNUMA=OFF -DENABLE_PIC=ON -DCMAKE_POSITION_INDEPENDENT_CODE=ON > "$WORK/log/x265.log" 2>&1
    cmake --build "$b/10" >> "$WORK/log/x265.log" 2>&1
    cp "$b/10/libx265.a" "$b/8/libx265_main10.a"
    cmake -G Ninja -S "$src/source" -B "$b/8" -DCMAKE_BUILD_TYPE=Release "${LAUNCHER[@]}" "$@" \
        -DCMAKE_INSTALL_PREFIX="$DEPS" -DCMAKE_INSTALL_LIBDIR=lib \
        -DEXTRA_LIB=x265_main10.a -DEXTRA_LINK_FLAGS=-L"$b/8" -DLINKED_10BIT=ON \
        -DENABLE_SHARED=OFF -DENABLE_CLI=OFF -DENABLE_LIBNUMA=OFF -DENABLE_PIC=ON \
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON >> "$WORK/log/x265.log" 2>&1
    cmake --build "$b/8" >> "$WORK/log/x265.log" 2>&1
    cmake --install "$b/8" >> "$WORK/log/x265.log" 2>&1
    # the installed libx265.a is the 8-bit one: both depths into one
    mv "$b/8/libx265.a" "$b/8/libx265_main.a"
    printf 'CREATE %s\nADDLIB %s\nADDLIB %s\nSAVE\nEND\n' "$DEPS/lib/libx265.a" \
        "$b/8/libx265_main.a" "$b/8/libx265_main10.a" | ar -M >> "$WORK/log/x265.log" 2>&1
    # x265.pc's Libs.private is g++'s own (-lstdc++ -lm -lgcc_s -lgcc): an explicit -lstdc++ links
    # libstdc++.so.6, which check-portable.sh refuses (-static-libstdc++ changes only the driver's
    # implicit one), so the static libstdc++ by its file name
    sed -i "s/-lstdc++/-l:libstdc++.a/" "$DEPS/lib/pkgconfig/x265.pc"
    grep -q -e "-l:libstdc++.a" "$DEPS/lib/pkgconfig/x265.pc"
    stamp x265
}

# gpl_source_names <kit commit>: the release assets with the xrdp packages' corresponding source
# (x264 is GPL-2.0-or-later and linked statically), on one line: x264's, xrdp's, the kit's,
# libavm's (the AV2 encoder, static beside x264 where AV2 is on: part of the same work).
# build/gpl-sources.sh makes them, build-xrdp-pkg.sh names them in every xrdp package, and
# build/gpl-allow.txt makes the release check demand them. No '+' or '~': GitHub renames those
gpl_source_names() {
    echo "gpl-source-x264-${SHA[x264]}.tar.xz gpl-source-xrdp-${VERSION[xrdp]}.${SHA[xrdp]:0:8}.tar.xz" \
        "gpl-source-kit-build-${1:0:12}.tar.xz gpl-source-libavm-${SHA[avm]}.tar.xz"
}

# gpl_host_notice <package dir>: at the top of the "-gpl" host's archive, x265's licence
# (LICENSE.x265, its COPYING: GPL-2.0-or-later), the GNU GPL version 3 under which the package as a
# whole is distributed (LICENSE.GPL-3.0: FreeRDP's Apache-2.0 is compatible with GPLv3, not with
# GPLv2 alone; the RM's licence call, 2026-11-30), and the notice that says so and where the
# corresponding source is (NOTICE.x265). The GPLv3 text is FFmpeg's COPYING.GPLv3, from a source
# the host already pins, checked against the canonical gpl-3.0.txt's SHA-256
GPL3_SHA256=8ceb4b9ee5adedde47b31e975c1d90c73ad27b6b165a1dcd80c7c545eb65b903
gpl_host_notice() {
    local pkg=$1 src_x265 src_host src_kit src_avm ff
    cp "$WORK/src/x265/COPYING" "$pkg/LICENSE.x265"
    grep -q 'GNU GENERAL PUBLIC LICENSE' "$pkg/LICENSE.x265"
    ff=$(fetch ffmpeg)
    tar -xJOf "$ff" "ffmpeg-${VERSION[ffmpeg]}/COPYING.GPLv3" > "$pkg/LICENSE.GPL-3.0"
    [ "$(sha256sum < "$pkg/LICENSE.GPL-3.0" | cut -d' ' -f1)" = "$GPL3_SHA256" ] ||
        { echo "GPL_HOST=1: FFmpeg's COPYING.GPLv3 is not the GNU GPL v3 text" >&2; return 1; }
    read -r src_x265 src_host src_kit src_avm < <(gpl_source_host_names "${GITHUB_SHA:-unknown}")
    {
        echo 'This is the "-gpl" build of FreeRDP'"'"'s shadow server for Linux (freerdp-host-*-gpl). It contains x265'
        echo "(https://bitbucket.org/multicoreware/x265_git), release ${VERSION[x265]}, linked statically"
        echo "into freerdp-shadow-cli as its HEVC encoder. x265 is free software under the GNU General"
        echo "Public License, version 2 or later (GPL-2.0-or-later): LICENSE.x265 beside this file is its"
        echo "licence."
        echo
        echo "This package as a whole is distributed under the GNU General Public License, version 3"
        echo "(LICENSE.GPL-3.0 beside this file): FreeRDP (Apache-2.0) is compatible with GPLv3 and x265"
        echo "may be used under GPLv3 (\"or later\"). The other libraries in it keep their own licences"
        echo "(licenses/), which allow that. The default build (freerdp-host-<version>-linux-<arch>.tar.xz,"
        echo 'no "-gpl") contains no x265 and is not under the GPL.'
        echo
        echo "The corresponding source is published with this package: the GitHub release of"
        echo "rdp-release-kit (https://github.com/congzhangzh/rdp-release-kit/releases) that holds it"
        echo "also holds"
        echo "  $src_x265"
        echo "      x265's source, the release tarball exactly as the build fetched it"
        echo "  $src_host"
        echo "      the source of FreeRDP (${VERSION[$FREERDP]}, commit ${SHA[$FREERDP]}) and of the"
        echo "      other libraries linked into this package, each archive as fetched (SOURCES.txt)"
        echo "  $src_avm"
        echo "      the source of libavm, the AV2 encoder, linked statically too"
        echo "  $src_kit"
        echo "      the scripts and patches that built this package: rdp-release-kit at commit"
        echo "      ${GITHUB_SHA:-unknown}"
        if [ -n "${OVERRIDES:-}" ]; then
            echo
            echo "This package is a local build, never published: $OVERRIDES came from local"
            echo "directories, not from the sources named above."
        fi
    } > "$pkg/NOTICE.x265"
}

# gpl_source_host_names <kit commit>: the release assets with the "-gpl" Linux host's corresponding
# source (x265 is GPL-2.0-or-later and linked statically into its freerdp-shadow-cli), on one
# line: x265's tarball as fetched, the host's other sources, the kit's, libavm's. The kit's and
# libavm's are the same assets as the xrdp packages' (gpl_source_names) for the same kit commit.
gpl_source_host_names() {
    echo "gpl-source-x265-${VERSION[x265]}.tar.gz" \
        "gpl-source-host-gpl-${VERSION[freerdp_linux_host]}.${SHA[freerdp_linux_host]:0:8}.tar.xz" \
        "gpl-source-kit-build-${1:0:12}.tar.xz gpl-source-libavm-${SHA[avm]}.tar.xz"
}

# shown once on a failure (the trap also runs in subshells): the end of
# the newest log, which belongs to the step that failed
on_error() {
    local log
    if [ "$BASH_SUBSHELL" = 0 ]; then
        log=$(find "$WORK/log" -name '*.log' -printf '%T@ %p\n' | sort -n | tail -1 | cut -d' ' -f2-)
        echo "failed, the end of $log:" >&2
        tail -30 "$log" >&2
        # ninja goes on after a failed step, so the end may show only other targets (next87 round
        # 46575110367: a link failed, its errors had scrolled out): its FAILED: blocks too
        if grep -q '^FAILED: ' "$log"; then
            echo "the failed steps (ninja's FAILED: blocks):" >&2
            grep -A 25 '^FAILED: ' "$log" | grep -v '^\[[0-9]*/[0-9]*\] ' | cut -c1-400 | head -80 >&2
        fi
    fi
}
trap on_error ERR
