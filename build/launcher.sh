# shellcheck shell=bash
# The connection window shipped with a client: RDP Kit Client
# (rdp-kit-client, sources.lock rdp_kit_client; named freerdp-tk until
# 2026-11-28), the standalone CPython with Tk that runs it
# (python_<os>_<arch>), and a start script, so the archive is ready to use
# on a machine with no Python or no Tk. Sourced by the client build scripts
# after lib.sh:
#
#   add_launcher <package dir> <os> <arch>      os: linux, windows, macos
#
# The start script (rdp-kit-client, rdp-kit-client.cmd, on macOS also
# rdp-kit-client.command) puts the package's own sdl-freerdp first on PATH,
# where rdp-kit-client looks for its clients, and runs rdp-kit-client with
# the package's Python (-s: no user site-packages, so nothing installed for
# another Python leaks in). The old name stays as a thin start script beside
# it (freerdp-tk, freerdp-tk.cmd, freerdp-tk.command): it prints the rename
# line and starts rdp-kit-client with RDP_KIT_CLIENT_STARTED_AS=freerdp-tk,
# so the window logs the notice once per user, as the PyPI alias does (both
# retired later, with that alias). On macOS also "RDP Kit Client.app"
# (add_launcher_app, below), which Finder opens on a double-click. Adds the
# MANIFEST lines in LAUNCHER_MANIFEST.

add_launcher() {
    local pkg=$1 os=$2 arch=$3 py=python_$2_$3 src tk label
    case $os in linux) label=Linux ;; windows) label=Windows ;; macos) label=macOS ;; esac
    src=$(unpack "$py")
    tk=$(unpack rdp_kit_client)
    cp -a "$src" "$pkg/python"
    # what a launcher never runs: the test suite (a third of the size),
    # IDLE, the turtle demos, pip and its bootstrap, the headers and man
    # pages for building extensions (lib/python3.N/ and bin/ on Linux and
    # macOS, Lib/ and Scripts/ on Windows); Tcl and Tk stay, rdp-kit-client is Tk
    rm -rf "$pkg"/python/lib/python3.*/{test,idlelib,turtledemo,ensurepip,config-*} \
        "$pkg"/python/lib/python3.*/site-packages/pip* "$pkg"/python/bin/{pip,idle,pydoc}* \
        "$pkg"/python/Lib/{test,idlelib,turtledemo,ensurepip} "$pkg"/python/Lib/site-packages/pip* \
        "$pkg"/python/Scripts "$pkg"/python/include "$pkg"/python/share
    # a pin from the rename on (src/rdp_kit_client); the freerdp-tk releases
    # before it (src/freerdp_tk) do not fit these start scripts
    [ -d "$tk/src/rdp_kit_client" ] || {
        echo "launcher: $tk has no src/rdp_kit_client: pin rdp_kit_client in sources.lock to a release from the rename on" >&2
        return 1
    }
    # lib/, not next to the start script: on Linux and macOS that is named rdp-kit-client too
    mkdir -p "$pkg/lib/rdp-kit-client" "$pkg/licenses/$py" "$pkg/licenses/rdp_kit_client"
    cp -a "$tk/src/rdp_kit_client" "$pkg/lib/rdp-kit-client/"
    find "$pkg/lib/rdp-kit-client" -name __pycache__ -prune -exec rm -rf {} +
    cp "$tk/LICENSE" "$pkg/licenses/rdp_kit_client/"
    find "$src" -maxdepth 3 -name LICENSE.txt -exec cp {} "$pkg/licenses/$py/" \;
    add_tk_deps "$pkg" "$os" "$arch" "$tk" "$src" || return 1

    if [ "$os" = windows ]; then
        printf '%s\r\n' \
            '@echo off' \
            'rem Opens RDP Kit Client (rdp-kit-client), the connection window, with this' \
            'rem folder'"'"'s FreeRDP client and Python.' \
            'set "PATH=%~dp0;%PATH%"' \
            'set "PYTHONPATH=%~dp0lib\rdp-kit-client"' \
            'start "" "%~dp0python\pythonw.exe" -s -m rdp_kit_client %*' > "$pkg/rdp-kit-client.cmd"
        printf '%s\r\n' \
            '@echo off' \
            'rem freerdp-tk is the old name of rdp-kit-client: it says so, then starts it.' \
            'echo freerdp-tk is now rdp-kit-client. This command still works; next time, run rdp-kit-client.' \
            'set "RDP_KIT_CLIENT_STARTED_AS=freerdp-tk"' \
            'call "%~dp0rdp-kit-client.cmd" %*' > "$pkg/freerdp-tk.cmd"
        printf '%s\r\n' \
            "FreeRDP ${VERSION[freerdp]} for $label $arch, from rdp-release-kit" \
            '' \
            'Double-click rdp-kit-client.cmd: a window to save and open connections.' \
            'freerdp-tk (the old name) still works and starts rdp-kit-client.' \
            'Or run the client yourself:  sdl-freerdp.exe /v:server /u:user' \
            '' \
            'Everything it needs is in this folder (Python with Tk included).' \
            'MANIFEST lists what it was built from; licenses\ has every licence.' > "$pkg/README.txt"
    else
        cat > "$pkg/rdp-kit-client" << 'EOF'
#!/bin/sh
# Opens RDP Kit Client (rdp-kit-client), the connection window, with this
# folder's FreeRDP client and Python.
here=$(cd "$(dirname "$0")" && pwd)
PATH=$here/bin:$PATH PYTHONPATH=$here/lib/rdp-kit-client exec "$here/python/bin/python3" -s -m rdp_kit_client "$@"
EOF
        cat > "$pkg/freerdp-tk" << 'EOF'
#!/bin/sh
# freerdp-tk is the old name of rdp-kit-client: it says so, then starts it (retired later, with the PyPI alias).
echo "freerdp-tk is now rdp-kit-client. This command still works; next time, run rdp-kit-client." >&2
RDP_KIT_CLIENT_STARTED_AS=freerdp-tk exec "$(cd "$(dirname "$0")" && pwd)/rdp-kit-client" "$@"
EOF
        chmod +x "$pkg/rdp-kit-client" "$pkg/freerdp-tk"
        cat > "$pkg/README.txt" << EOF
FreeRDP ${VERSION[freerdp]} for $label $arch, from rdp-release-kit

Run ./rdp-kit-client: a window to save and open connections.
freerdp-tk (the old name) still works and starts rdp-kit-client.
Or run the client yourself:  bin/sdl-freerdp /v:server /u:user
Reach a computer by its ID, through a hub of your own:  ./rdp-kit-client hub

Everything it needs is in this folder (Python with Tk included).
MANIFEST lists what it was built from; licenses/ has every licence.
EOF
        if [ "$os" = macos ]; then
            # Finder opens a .command file in Terminal on a double-click (the $ are
            # the script's own, written as they are)
            # shellcheck disable=SC2016
            printf '#!/bin/sh\nexec "$(dirname "$0")/rdp-kit-client" "$@"\n' > "$pkg/rdp-kit-client.command"
            # shellcheck disable=SC2016
            printf '#!/bin/sh\nexec "$(dirname "$0")/freerdp-tk" "$@"\n' > "$pkg/freerdp-tk.command"
            chmod +x "$pkg/rdp-kit-client.command" "$pkg/freerdp-tk.command"
            add_launcher_app "$pkg" "$arch" "${VERSION[rdp_kit_client]}" || return 1
            cat >> "$pkg/README.txt" << 'EOF'

In Finder, double-click rdp-kit-client.command. The programs are not notarized:
if the folder came through a browser, macOS quarantines it and refuses to
start them. Clear that once, in Terminal:
    xattr -dr com.apple.quarantine <this folder>
EOF
        fi
    fi
    # read by the scripts that source this file
    # shellcheck disable=SC2034
    LAUNCHER_MANIFEST=$(printf '  %-9s %-8s %s\n' rdp_kit_client "${VERSION[rdp_kit_client]}" "${SHA[rdp_kit_client]}"
        printf '  %-9s %-8s %s\n' python "${VERSION[$py]}" "${SHA[$py]}"
        [ -z "$TK_DEPS" ] || printf '  rdp_kit_client needs (its uv.lock): %s\n' "$TK_DEPS")
}

# add_launcher_app <package dir> <arch> <version> (macOS): "RDP Kit Client.app"
# beside the start scripts, which Finder opens on a double-click. Its main
# executable (build/macos/rdp-kit-client-app.c, compiled here) starts the
# folder's Python with rdp-kit-client as the start script does, and stays the
# process macOS holds responsible: the camera and microphone prompts of the
# client it starts name RDP Kit Client and show its strings (the product
# owner's words, by build/macos/make-strings.py: kit-client-Info.plist and
# kit-client-lproj/, checked by check-bundle-strings.py). Signed ad hoc with
# the client's entitlements, as FreeRDP.app; the release signs it again
# (build/macos/sign.sh, entitlements.map). <version>: the rdp_kit_client pin.
# The probe (test/mac-hardened.sh) adds it to a released archive the same way.
add_launcher_app() {
    local pkg=$1 arch=$2 version=$3 app id min=12.0 f
    app="$pkg/RDP Kit Client.app"
    id=$(plutil -extract CFBundleIdentifier raw -o - "$KIT/build/macos/kit-client-Info.plist") || return 1
    rm -rf "$app"
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
    "${CC:-/usr/bin/clang}" -arch "$arch" -mmacosx-version-min=$min -O2 -Wall -Wextra -Werror \
        -o "$app/Contents/MacOS/rdp-kit-client" "$KIT/build/macos/rdp-kit-client-app.c" \
        -framework CoreFoundation || return 1
    sed "s/@VERSION@/$version/g; s/@MACOS_MIN@/$min/" "$KIT/build/macos/kit-client-Info.plist" \
        > "$app/Contents/Info.plist"
    cp -R "$KIT"/build/macos/kit-client-lproj/*.lproj "$app/Contents/Resources/"
    for f in "$app/Contents/Info.plist" "$app"/Contents/Resources/*.lproj/*.strings; do
        plutil -lint "$f" > /dev/null || return 1
    done
    python3 -I "$KIT/build/macos/check-bundle-strings.py" "$KIT/build/macos/expected-strings.txt" \
        kit-client "$app" > /dev/null || return 1
    codesign --force --sign - --identifier "$id" --entitlements "$KIT/build/macos/client.entitlements" \
        "$app" || return 1
    codesign --verify --strict --deep "$app" || return 1
    "$KIT/build/check-macos.sh" "$app/Contents/MacOS/rdp-kit-client" "$min" > /dev/null || return 1
    echo "launcher: RDP Kit Client.app ($id $version, $arch)"
}

# add_tk_deps <package dir> <os> <arch> <rdp-kit-client source> <its Python source>:
# what rdp-kit-client needs besides Python (since 0.3.0 keyring, to keep
# passwords in the system's own store: Credential Manager, Keychain, Secret
# Service or KWallet), for that OS, into lib/rdp-kit-client/ next to it. The
# versions and SHA-256 of every wheel come from rdp-kit-client's own uv.lock at
# the pinned tag; its markers are evaluated for the target (Windows needs
# pywin32-ctypes, Linux SecretStorage with jeepney and cryptography, macOS
# keyring alone), and pip refuses any file whose hash the lock does not
# list. Linux and macOS install with the bundled Python itself (native);
# Windows, built on Linux, with the Linux one for this machine, for the
# Windows platform: its packages are all pure Python. Sets TK_DEPS
# ("name version, ..."); a client without uv.lock (freerdp-tk 0.1.x) needs
# nothing. uv.lock names the project rdp-kit-client, freerdp-tk before the
# rename: both are read.
add_tk_deps() {
    local pkg=$1 os=$2 arch=$3 tk=$4 src=$5 python req plat=()
    TK_DEPS=
    [ -f "$tk/uv.lock" ] || return 0
    if [ "$os" = windows ]; then
        python=$(unpack "python_linux_$(uname -m)")/bin/python3 || return 1
        case $arch in x86_64) plat=(--platform win_amd64) ;; aarch64) plat=(--platform win_arm64) ;; esac
        plat+=(--python-version 3.13 --implementation cp)
    else
        python=$src/bin/python3
    fi
    req=$(mktemp) || return 1
    "$python" -s - "$tk/uv.lock" "$os" "$arch" "${VERSION[python_${os}_$arch]%%+*}" > "$req" << 'PY' || return 1
import sys, tomllib
from pip._vendor.packaging.markers import Marker
lock, os_, arch, pyver = sys.argv[1:5]
env = {
    "sys_platform": {"linux": "linux", "windows": "win32", "macos": "darwin"}[os_],
    "platform_system": {"linux": "Linux", "windows": "Windows", "macos": "Darwin"}[os_],
    "os_name": "nt" if os_ == "windows" else "posix",
    "platform_machine": {("windows", "x86_64"): "AMD64", ("windows", "aarch64"): "ARM64"}.get((os_, arch), arch),
    "python_version": ".".join(pyver.split(".")[:2]), "python_full_version": pyver,
    "implementation_name": "cpython", "platform_python_implementation": "CPython",
}
pkgs = tomllib.load(open(lock, "rb"))["package"]
want, todo = {}, [d for p in pkgs if p["name"] in ("freerdp-tk", "rdp-kit-client") for d in p.get("dependencies", [])]
while todo:
    d = todo.pop()
    if "marker" in d and not Marker(d["marker"]).evaluate(env):
        continue
    found = [p for p in pkgs if p["name"] == d["name"] and d.get("version", p["version"]) == p["version"]]
    if len(found) != 1:
        sys.exit(f"rdp-kit-client's uv.lock: {len(found)} packages match {d}")
    p = found[0]
    if p["name"] not in want:
        want[p["name"]] = p
        todo += p.get("dependencies", [])
for name, p in sorted(want.items()):
    hashes = " ".join(f"--hash={w['hash']}" for w in p.get("wheels", []))
    if not hashes:
        sys.exit(f"rdp-kit-client's uv.lock: {name} {p['version']} has no wheel")
    print(f"{name}=={p['version']} {hashes}")
PY
    "$python" -s -m pip install --quiet --disable-pip-version-check --no-input --no-compile --root-user-action=ignore \
        --no-deps --only-binary=:all: --require-hashes "${plat[@]}" \
        --target "$pkg/lib/rdp-kit-client" -r "$req" || { rm -f "$req"; return 1; }
    # their licences beside the others; their dist-info stays (importlib.metadata finds keyring's backends by it)
    local info name
    for info in "$pkg"/lib/rdp-kit-client/*.dist-info; do
        name=$(basename "$info" .dist-info)
        mkdir -p "$pkg/licenses/rdp_kit_client/needs/$name"
        find "$info" \( -iname 'LICEN[CS]E*' -o -iname 'COPYING*' -o -iname 'NOTICE*' \) -type f \
            -exec cp {} "$pkg/licenses/rdp_kit_client/needs/$name/" \;
    done
    rm -rf "$pkg/lib/rdp-kit-client/bin"
    TK_DEPS=$(awk '{ sub("==", " ", $1); printf "%s%s", sep, $1; sep = ", " }' "$req")
    rm -f "$req"
    echo "launcher: rdp-kit-client needs $TK_DEPS ($os $arch)"
}

# check_launcher <package dir>: the bundled Python runs here (Linux, macOS)
# and has what rdp-kit-client needs: Tk, rdp-kit-client itself importable,
# and, when it needs it, keyring with this OS's own backend
check_launcher() {
    local pkg=$1
    PYTHONPATH=$pkg/lib/rdp-kit-client "$pkg/python/bin/python3" -s -c '
import importlib, importlib.util, sys, _tkinter, tkinter
importlib.import_module("rdp_kit_client.app")
print("launcher: Python", sys.version.split()[0], "with Tk", _tkinter.TK_VERSION)
if importlib.util.find_spec("rdp_kit_client.credentials"):
    # the backend modules swallow a missing library, so import what they need too
    import keyring
    need = {"linux": ["keyring.backends.SecretService", "secretstorage", "jeepney", "cryptography"],
            "darwin": ["keyring.backends.macOS"]}[sys.platform]
    for m in need:
        importlib.import_module(m)
    print("launcher: keyring with", ", ".join(need))
'
}
