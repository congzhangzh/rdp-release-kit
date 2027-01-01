"""The server's wheel for one system, with the server of this build inside: wheel.py <the server's checkout> <kit archive> <tag> <out dir>
The server's own bundler does it; only the archive comes from this run instead of a release."""

import subprocess
import sys
from pathlib import Path

package, archive, tag, out = Path(sys.argv[1]).resolve(), Path(sys.argv[2]), sys.argv[3], Path(sys.argv[4]).resolve()
sys.path.insert(0, str(package / "scripts"))
import bundle_server  # noqa: E402

out.mkdir(parents=True, exist_ok=True)
subprocess.run(["uv", "build", "--quiet", "--wheel", "--out-dir", str(out / "plain"), str(package)], check=True)
files = bundle_server.archive_files(archive.read_bytes(), archive.name)
if not any(f.endswith(("freerdp-session-hub", "freerdp-session-hub.exe")) for f in files):
    sys.exit(f"{archive.name}: no helper for the session hub in it")
files["KIT_RELEASE"] = (b"test\n", 0o644)
files["ARCHIVE"] = (f"{archive.name}\n".encode("utf-8"), 0o644)
print(bundle_server.bundle(next((out / "plain").glob("*-any.whl")), tag, files, out))
