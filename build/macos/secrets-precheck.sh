#!/bin/bash
# B5a: what the macos-signing environment's six secrets hold, by length and kind only, so a
# round says what must be fixed before anyone tries to sign (kit.yml's mac-sign runs it first,
# every round, with MACOS_SIGNING on or off):
#
#   build/macos/secrets-precheck.sh <report file>
#
# Reads MACOS_CERT_P12_BASE64, MACOS_CERT_PASSWORD, APPLE_TEAM_ID, APPLE_API_KEY_P8_BASE64,
# APPLE_API_KEY_ID, APPLE_API_ISSUER_ID from the environment. Prints (and writes to the report)
# one line per secret: "set, N chars" or "EMPTY", and whether it has the form it must have; never
# a value, a prefix or a holder's name. On macOS also:
# - the .p12: does MACOS_CERT_PASSWORD open it, and the code-signing identities it holds, by kind
#   (the part of the name before ":"), valid or not, and whether their team is APPLE_TEAM_ID;
# - the API key: is the .p8 a private key, and does Apple's notary service take the key (a
#   read-only history call; its answer is classified, never printed: an artifact is not masked).
# The last line is "ready: yes" or "ready: no (<what to fix>)". Exit 0 always: the caller
# decides (MACOS_SIGNING on stops at "ready: no"). Key files live in a folder of their own and
# are gone at exit, also on a failure. Bash 3.2 (macOS's own) is enough.
set -uo pipefail
export LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8

REPORT=${1:?usage: secrets-precheck.sh <report file>}
: > "$REPORT"
say() { printf '%s\n' "$*" | tee -a "$REPORT"; }

TMPD=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/mac-precheck.XXXXXX")
KC=$TMPD/precheck.keychain-db
OLD=
# shellcheck disable=SC2329 # run by the EXIT trap
cleanup() {
    if [ "$(uname -s)" = Darwin ]; then
        # shellcheck disable=SC2086 # the user's keychains, one word each
        [ -z "$OLD" ] || security list-keychains -d user -s $OLD 2> /dev/null || true
        security delete-keychain "$KC" 2> /dev/null || true
    fi
    rm -rf "$TMPD"
}
trap cleanup EXIT

fix=()
need() { fix+=("$1"); }

# len NAME: the length of the variable NAME's value (0 when unset)
len() { local v=${!1-}; printf '%s' "${#v}"; }

# line NAME FORM-OK FORM-TEXT: "NAME: set, N chars[, FORM-TEXT]" or "NAME: EMPTY"
line() {
    local n
    n=$(len "$1")
    if [ "$n" = 0 ]; then
        say "  $1: EMPTY"
        return 1
    fi
    if [ -z "$3" ]; then
        say "  $1: set, $n chars"
    elif [ "$2" = 1 ]; then
        say "  $1: set, $n chars, $3"
    else
        say "  $1: set, $n chars, NOT $3"
    fi
    return 0
}

matches() { printf '%s' "${!1-}" | grep -Eq "$2"; }

say "macos-signing secrets (lengths and kinds only, no value):"

# --- the certificate ---
p12_ok=0
P12=$TMPD/cert.p12
if line MACOS_CERT_P12_BASE64 "" ""; then
    if (umask 077 && printf '%s' "$MACOS_CERT_P12_BASE64" | base64 --decode > "$P12" 2> /dev/null) && [ -s "$P12" ]; then
        say "    decodes to $(wc -c < "$P12" | tr -d ' ') bytes"
        p12_ok=1
    else
        say "    does NOT decode (base64) to a file"
        need "MACOS_CERT_P12_BASE64 (base64 of the .p12)"
    fi
else
    need "MACOS_CERT_P12_BASE64"
fi
if [ "$(len MACOS_CERT_PASSWORD)" = 0 ]; then
    say "  MACOS_CERT_PASSWORD: EMPTY (right only for a .p12 exported with no password)"
else
    say "  MACOS_CERT_PASSWORD: set, $(len MACOS_CERT_PASSWORD) chars"
fi
team_ok=0
if matches APPLE_TEAM_ID '^[A-Z0-9]{10}$'; then team_ok=1; fi
line APPLE_TEAM_ID "$team_ok" "a team id's form (10 capital letters and digits)" || true
[ $team_ok = 1 ] || need "APPLE_TEAM_ID (the 10-character team id)"

# --- the API key ---
P8=$TMPD/key.p8
p8_ok=0
if line APPLE_API_KEY_P8_BASE64 "" ""; then
    if (umask 077 && printf '%s' "$APPLE_API_KEY_P8_BASE64" | base64 --decode > "$P8" 2> /dev/null) && [ -s "$P8" ]; then
        if openssl pkey -in "$P8" -noout > /dev/null 2>&1; then
            say "    decodes to a private key (PEM), $(wc -c < "$P8" | tr -d ' ') bytes"
            p8_ok=1
        else
            say "    decodes, but NOT to a private key (the AuthKey_<id>.p8 file, base64)"
            need "APPLE_API_KEY_P8_BASE64 (base64 of AuthKey_<id>.p8)"
        fi
    else
        say "    does NOT decode (base64) to a file"
        need "APPLE_API_KEY_P8_BASE64 (base64 of AuthKey_<id>.p8)"
    fi
else
    need "APPLE_API_KEY_P8_BASE64"
fi
kid_ok=0
if matches APPLE_API_KEY_ID '^[A-Z0-9]{10}$'; then kid_ok=1; fi
line APPLE_API_KEY_ID "$kid_ok" "a key id's form (10 capital letters and digits)" || true
[ $kid_ok = 1 ] || need "APPLE_API_KEY_ID (the key's 10-character id)"
iss_ok=0
if matches APPLE_API_ISSUER_ID '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'; then iss_ok=1; fi
line APPLE_API_ISSUER_ID "$iss_ok" "an issuer id's form (a UUID)" || true
[ $iss_ok = 1 ] || need "APPLE_API_ISSUER_ID (the issuer UUID of the API key)"

if [ "$(uname -s)" != Darwin ]; then
    say "  (not macOS: the .p12's identities and Apple's answer on the API key not checked)"
else
    # --- what the .p12 holds ---
    if [ $p12_ok = 1 ]; then
        KCPW=$(openssl rand -hex 32)
        [ -z "${GITHUB_ACTIONS-}" ] || echo "::add-mask::$KCPW"
        security create-keychain -p "$KCPW" "$KC" > /dev/null 2>&1
        security unlock-keychain -p "$KCPW" "$KC" > /dev/null 2>&1
        if security import "$P12" -k "$KC" -f pkcs12 -P "${MACOS_CERT_PASSWORD-}" -T /usr/bin/codesign > /dev/null 2>&1; then
            say "  the .p12 opens with MACOS_CERT_PASSWORD"
            rm -f "$P12"
            # Apple's public Developer ID intermediate, so a Developer ID certificate can be valid
            if curl -fsSL --retry 3 -o "$TMPD/DeveloperIDG2CA.cer" https://www.apple.com/certificateauthority/DeveloperIDG2CA.cer; then
                security import "$TMPD/DeveloperIDG2CA.cer" -k "$KC" > /dev/null 2>&1 || true
            fi
            OLD=$(security list-keychains -d user | tr -d '"' | tr '\n' ' ')
            # shellcheck disable=SC2086
            security list-keychains -d user -s "$KC" $OLD
            # every identity (valid or not), by kind; "valid" from the -v listing's SHA-1s
            valid=$(security find-identity -v -p codesigning "$KC" | awk '/^ *[0-9]+\)/ { print $2 }')
            # without -v it lists every identity, then the valid ones again: the first list only
            all=$(security find-identity -p codesigning "$KC" | awk '/Valid identities only/ { exit } /^ *[0-9]+\)/')
            devid=0
            if [ -z "$all" ]; then
                say "    it holds no code-signing identity (a certificate without its private key?)"
            else
                say "    it holds:"
                while IFS= read -r l; do
                    sha=$(printf '%s\n' "$l" | awk '{ print $2 }')
                    kind=$(printf '%s\n' "$l" | awk -F'"' '{ k = $2; sub(/:.*/, "", k); print k }')
                    why=$(printf '%s\n' "$l" | sed -n 's/.*"[[:space:]]*(\(CSSMERR_[A-Z_]*\)).*/\1/p')
                    if [ -n "${APPLE_TEAM_ID-}" ] && printf '%s\n' "$l" | grep -qF "(${APPLE_TEAM_ID})\""; then
                        team="team APPLE_TEAM_ID"
                    elif [ -z "${APPLE_TEAM_ID-}" ]; then
                        team="team not compared (APPLE_TEAM_ID EMPTY)"
                    else
                        team="another team"
                    fi
                    if printf '%s\n' "$valid" | grep -qx "$sha"; then v=valid; else v="NOT valid${why:+ ($why)}"; fi
                    say "    - $kind, $v, $team"
                    if [ "$kind" = "Developer ID Application" ] && [ "$v" = valid ] && [ "$team" = "team APPLE_TEAM_ID" ]; then
                        devid=$((devid + 1))
                    fi
                done <<< "$all"
            fi
            if [ $devid != 1 ]; then
                say "    NOT ready: signing needs exactly one valid \"Developer ID Application\" identity of APPLE_TEAM_ID (found $devid)"
                need "MACOS_CERT_P12_BASE64 (a .p12 with the Developer ID Application certificate and its key)"
            fi
        else
            say "  the .p12 does NOT open with MACOS_CERT_PASSWORD"
            need "MACOS_CERT_PASSWORD (the .p12's export password) or the .p12"
        fi
    fi
    # which Xcode xcrun takes (notarytool crashed with SIGTRAP on every made-up key on macos-15:
    # probe runs 46235966046, 46236223440; a beta or mismatched Xcode is one suspect)
    say "  Xcode: $(xcode-select -p 2> /dev/null || echo '?'); notarytool: $(xcrun --find notarytool 2> /dev/null || echo '?') $(xcrun notarytool --version 2> /dev/null || echo '?')"
    # --- does Apple take the API key ---
    if [ $p8_ok = 1 ] && [ $kid_ok = 1 ] && [ $iss_ok = 1 ]; then
        # the file under the name Apple gives it (AuthKey_<key id>.p8)
        K8=$TMPD/AuthKey_$APPLE_API_KEY_ID.p8
        mv "$P8" "$K8"
        rc=0
        xcrun notarytool history --key "$K8" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER_ID" \
            --output-format json > "$TMPD/history.json" 2> "$TMPD/history.err" || rc=$?
        if [ $rc = 0 ]; then
            say "  the API key: Apple's notary service takes it"
        elif [ $rc -ge 128 ]; then
            [ "${PRECHECK_SHOW_ANSWER-}" != 1 ] || sed 's/^/    answer: /' "$TMPD/history.err" | head -20
            say "  the API key: NOT checked: notarytool crashed (exit $rc, signal $((rc - 128)))"
            need "a look at notarytool (it crashed on the API key: mac-sign-log)"
        else
            # the answer stays here (an artifact is not masked); only its class is said
            # PRECHECK_SHOW_ANSWER=1 prints Apple's answer: for made-up keys only (probe-mac-precheck)
            [ "${PRECHECK_SHOW_ANSWER-}" != 1 ] || sed 's/^/    answer: /' "$TMPD/history.err" | head -20
            if grep -qiE '401|unauthori[sz]ed|NOT_AUTHORIZED|authenticat|credentials|invalid' "$TMPD/history.err"; then
                c="refused: the key id, issuer id and .p8 do not belong together, or the key was revoked"
            elif grep -qiE '403|forbidden' "$TMPD/history.err"; then
                c="forbidden: the key's role cannot notarize (make it a Developer key), or the agreements need accepting"
            else
                c="no answer (the network, or Apple)"
            fi
            say "  the API key: NOT taken by Apple's notary service ($c)"
            need "the API key trio (APPLE_API_KEY_P8_BASE64, APPLE_API_KEY_ID, APPLE_API_ISSUER_ID)"
        fi
    else
        say "  the API key: not tried with Apple (a part of it is missing or malformed)"
    fi
fi

if [ ${#fix[@]} = 0 ]; then
    say "ready: yes"
else
    out=$(printf '%s; ' "${fix[@]}")
    say "ready: no (fix: ${out%; })"
fi
exit 0
