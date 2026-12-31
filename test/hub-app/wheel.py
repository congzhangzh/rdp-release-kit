"""The app's wheel for one system, with the client of this build inside: wheel.py <the app's checkout> <kit archive> <tag> <out dir>
The app's own bundler does it; only the archive comes from this run instead of a release."""

import subprocess
import sys
from pathlib import Path

app, archive, tag, out = Path(sys.argv[1]).resolve(), Path(sys.argv[2]), sys.argv[3], Path(sys.argv[4]).resolve()
sys.path.insert(0, str(app / "scripts"))
import bundle_client  # noqa: E402

out.mkdir(parents=True, exist_ok=True)
subprocess.run(["uv", "build", "--quiet", "--wheel", "--out-dir", str(out / "plain"), str(app)], check=True)
files = bundle_client.archive_files(archive.read_bytes(), archive.name)
helpers = [f for f in files if "freerdp-session-hub" in f]
if len(helpers) != 1:
    sys.exit(f"{archive.name}: no helper for the session hub in it")
print(bundle_client.bundle(next((out / "plain").glob("*-any.whl")), tag, files, out))
