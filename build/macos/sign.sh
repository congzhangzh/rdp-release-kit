#!/bin/bash
# Signs every program in an unpacked macOS archive (the client's sdl3-freerdp-*-macos-*, the
# host's freerdp-host-*-macos-*) for the hardened runtime, inside out:
#
#   build/macos/sign.sh <identity | -> <entitlements dir> <tree>
#
# <identity>: a Developer ID Application identity in the keychain search list (its SHA-1 is the
#   safest name), with a secure timestamp; "-" signs ad hoc (no timestamp), so the hardened
#   runtime can be tried with no certificate (.github/workflows/probe-mac-hardened.yml). Both run
#   this same code: only the identity and the entitlements dir differ.
# <entitlements dir>: holds entitlements.map, one "<pattern> <plist>" per line: a bash pattern
#   (* also matches /) for a path relative to <tree>, and an entitlements plist relative to that
#   dir; the first line that matches a bundle or a program gives its entitlements, and what no
#   line matches gets none. build/macos/entitlements.map is the release's.
# <tree>: a folder that holds one or more unpacked archives.
#
# 1. every Mach-O program, library and plug-in, found by `file` (not by name): the bundled
#    Python's bin/ and lib/ (.dylib, .so), sdl-freerdp, winpr-hash, freerdp-shadow-agent ...;
#    deepest first; a bundle's main executable is left to step 2
# 2. every bundle (.app, .framework, .bundle, .appex, .xpc, .systemextension, .plugin), deepest
#    first: it seals what it holds and signs its main executable with its entitlements
# 3. checks: codesign --verify --strict (--deep for bundles), the hardened runtime flag on every
#    one, and with SIGN_TEAM_ID set, that Team ID on every one
#
# Each code keeps the identifier it has now (build-macos-client.sh gives them: the apps' bundle
# ids, the agent's io.github.congzhangzh.freerdp-shadow.agent); a code with no signature gets codesign's own.
# Options: --options runtime always; entitlements are passed through plutil -convert xml1 (no
# XML comments reach the signature). SIGN_REPORT=<file>: a line per code (path, identifier,
# flags, Team ID, entitlement keys). Bash 3.2 (macOS's own) is enough; macOS only.
set -euo pipefail
export LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8

die() { echo "sign.sh: $*" >&2; exit 1; }
[ $# = 3 ] || die "usage: sign.sh <identity | -> <entitlements dir> <tree>"
IDENTITY=$1
ENTDIR=$(cd "$2" && pwd) || die "no entitlements dir $2"
TREE=$(cd "$3" && pwd) || die "no tree $3"
MAP=$ENTDIR/entitlements.map
[ -f "$MAP" ] || die "no $MAP"
REPORT=${SIGN_REPORT:-/dev/null}
[ "$(uname -s)" = Darwin ] || die "macOS only"

WORKDIR=$(mktemp -d "${TMPDIR:-/tmp}/sign.XXXXXX")
trap 'rm -rf "$WORKDIR"' EXIT

FLAGS=(--force --options runtime)
if [ "$IDENTITY" = - ]; then
    FLAGS+=(--sign -)
else
    FLAGS+=(--sign "$IDENTITY" --timestamp)
fi

# the map's lines, comments and blank lines left out; every plist checked once, up front
PATTERNS=()
PLISTS=()
while IFS= read -r line || [ -n "$line" ]; do
    case $line in '' | '#'*) continue ;; esac
    read -r pattern file extra <<< "$line"
    [ -n "$file" ] && [ -z "$extra" ] || die "$MAP: not \"<pattern> <plist>\": $line"
    plist=$ENTDIR/$file
    [ -f "$plist" ] || die "$MAP: no $plist"
    clean=$WORKDIR/ent-${#PLISTS[@]}.plist
    plutil -convert xml1 -o "$clean" "$plist" || die "$plist is not a plist"
    PATTERNS+=("$pattern")
    PLISTS+=("$clean")
done < "$MAP"

# entitlements_for <path relative to the tree>: the clean plist of the first matching line
entitlements_for() {
    local i=0
    while [ $i -lt ${#PATTERNS[@]} ]; do
        # shellcheck disable=SC2053 # the right side is the map's pattern, on purpose
        if [[ $1 == ${PATTERNS[$i]} ]]; then
            echo "${PLISTS[$i]}"
            return 0
        fi
        i=$((i + 1))
    done
}

# identifier_of <code>: the identifier of its signature now, empty if it has none (codesign -d
# fails on unsigned code: without || true, pipefail and set -e ended sign.sh there, silently)
identifier_of() {
    { codesign -d -v "$1" 2>&1 || true; } | sed -n 's/^Identifier=//p' | head -1
}

# by depth, deepest first (a path with a newline is refused: none of ours has one)
deepest_first() {
    awk -F/ '{ print NF "\t" $0 }' | sort -t "$(printf '\t')" -k1,1nr -k2 | cut -f2-
}

NL=$'\n'
if find "$TREE" -name "*$NL*" | grep -q .; then
    die "a path in $TREE has a newline"
fi

# the bundles, and each one's main executable (skipped in step 1: step 2 signs it)
BUNDLES=$WORKDIR/bundles
MAINS=$WORKDIR/mains
: > "$MAINS"
find "$TREE" -type d \( -name '*.app' -o -name '*.framework' -o -name '*.bundle' -o -name '*.appex' \
    -o -name '*.xpc' -o -name '*.systemextension' -o -name '*.plugin' \) | deepest_first > "$BUNDLES"
while IFS= read -r b; do
    info=
    for i in "$b/Contents/Info.plist" "$b/Resources/Info.plist" "$b/Versions/Current/Resources/Info.plist"; do
        [ -f "$i" ] && { info=$i; break; }
    done
    [ -n "$info" ] || die "$b looks like a bundle but has no Info.plist"
    exe=$(plutil -extract CFBundleExecutable raw -o - "$info" 2> /dev/null || true)
    [ -z "$exe" ] && continue
    for m in "$b/Contents/MacOS/$exe" "$b/Versions/Current/$exe" "$b/$exe"; do
        [ -f "$m" ] && { (cd "$(dirname "$m")" && echo "$(pwd -P)/$(basename "$m")") >> "$MAINS"; break; }
    done
done < "$BUNDLES"

# 1. every Mach-O program, library and plug-in that is no bundle's main executable. `file`
#    names them: "Mach-O 64-bit executable", "... dynamically linked shared library",
#    "... bundle" (a Python extension module), "Mach-O universal binary ..."; an object file
#    (.o), a dSYM or a core file is no code to sign
FILES=$WORKDIR/files
find "$TREE" -type f -print0 | xargs -0 file -N -F "$(printf '\t')" |
    awk -F '\t' '$2 ~ /Mach-O/ && $2 ~ /(executable|shared library|bundle)/ &&
                 $2 !~ /(object|dSYM|core)/ { print $1 }' | deepest_first > "$FILES"
signed=0
while IFS= read -r f; do
    real="$(cd "$(dirname "$f")" && pwd -P)/$(basename "$f")"
    grep -qxF "$real" "$MAINS" && continue
    rel=${f#"$TREE"/}
    args=("${FLAGS[@]}")
    id=$(identifier_of "$f")
    [ -z "$id" ] || args+=(--identifier "$id")
    ent=$(entitlements_for "$rel")
    [ -z "$ent" ] || args+=(--entitlements "$ent")
    codesign "${args[@]}" "$f"
    signed=$((signed + 1))
done < "$FILES"
KIND="Developer ID"
[ "$IDENTITY" != - ] || KIND="ad hoc"
echo "sign.sh: $signed programs and libraries signed ($KIND)" >&2

# 2. the bundles, deepest first, each with its entitlements
nb=0
while IFS= read -r b; do
    rel=${b#"$TREE"/}
    args=("${FLAGS[@]}")
    id=$(identifier_of "$b")
    [ -z "$id" ] || args+=(--identifier "$id")
    ent=$(entitlements_for "$rel")
    [ -z "$ent" ] || args+=(--entitlements "$ent")
    codesign "${args[@]}" "$b"
    nb=$((nb + 1))
done < "$BUNDLES"
echo "sign.sh: $nb bundles signed" >&2

# 3. the checks, and the report
fails=0
check_code() {  # check_code <path> <--deep or empty>
    local p=$1 deep=$2 d flags team ents
    # shellcheck disable=SC2086 # $deep is one option or none
    if ! codesign --verify --strict $deep "$p" 2> "$WORKDIR/verify.err"; then
        echo "FAIL  $p: $(tr '\n' ' ' < "$WORKDIR/verify.err")" >&2
        fails=$((fails + 1))
        return
    fi
    d=$(codesign -d -v "$p" 2>&1)
    flags=$(sed -n 's/^CodeDirectory .*flags=\([^ ]*\).*/\1/p' <<< "$d" | head -1)
    team=$(sed -n 's/^TeamIdentifier=//p' <<< "$d" | head -1)
    case $flags in *runtime*) ;; *) echo "FAIL  $p: no hardened runtime (flags $flags)" >&2; fails=$((fails + 1)) ;; esac
    if [ -n "${SIGN_TEAM_ID:-}" ] && [ "$team" != "$SIGN_TEAM_ID" ]; then
        echo "FAIL  $p: Team ID ${team:-none}, not SIGN_TEAM_ID" >&2
        fails=$((fails + 1))
    fi
    ents=$(codesign -d --entitlements - --xml "$p" 2> /dev/null |
        plutil -convert json -o - - 2> /dev/null | tr -d '{}"' | sed 's/:true//g; s/:false//g' || true)
    printf '%s\t%s\t%s\t%s\t%s\n' "${p#"$TREE"/}" "$(sed -n 's/^Identifier=//p' <<< "$d" | head -1)" \
        "$flags" "${team:-none}" "${ents:-no entitlements}" >> "$REPORT"
}
# a main executable is checked with its bundle
while IFS= read -r f; do
    real="$(cd "$(dirname "$f")" && pwd -P)/$(basename "$f")"
    grep -qxF "$real" "$MAINS" || check_code "$f" ""
done < "$FILES"
while IFS= read -r b; do check_code "$b" --deep; done < "$BUNDLES"
[ $fails = 0 ] || die "$fails codes failed the checks"
echo "sign.sh: every code verifies, with the hardened runtime" >&2
