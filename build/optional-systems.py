#!/usr/bin/env python3
"""Which optional systems go into this round's release? Linux x86_64 is a must: the release job needs those
jobs. Every other system is optional (the owner, 2026-12-25), so the release job needs none of their jobs and
asks here instead.

  build/optional-systems.py wait               in the release job, once every Linux x86_64 job is green
  build/optional-systems.py prune <dir> <out>  deletes the files of the systems in <out> below <dir>

"wait" looks at this run's jobs until none of the optional ones is worth waiting for:
- a job with a machine is waited for;
- a job still without a machine 2 minutes after it was queued is not, nor are the jobs behind it. Except on a
  Mac the 2 minutes begin at the first look at the earliest: before it, a job may only have waited for one of
  the about 20 places that this round's own Linux jobs filled (Macs are counted apart);
- a job that ran and failed (or was stopped at work) takes all files of its system out of the release.
It writes to GITHUB_OUTPUT:
  out       the systems left out: a job of theirs failed, or a build has no result
  failed    those of them that ran and failed: the release then waits for a person's go, gate or not
  untested  the systems that go out although a test had no machine
  note      one plain line for the release's notes, empty when every system is in and tested
No answer from GitHub five times in a row: exit 1, no release. Needs GH_TOKEN with actions: read.
Tested by test/optional-systems.py, which also checks that every job of kit.yml is known here or to the release.
"""
import json
import os
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

NO_MACHINE_AFTER = 120  # seconds
POLL = 60               # seconds; one look is about four requests of the token's 1000 an hour

# system: its name in the notes, its files
SYSTEMS = {
    "windows": ("Windows", ["sdl3-freerdp-*-windows-*", "freerdp-host-*-windows-*"]),
    "macos": ("macOS", ["sdl3-freerdp-*-macos-*", "freerdp-host-*-macos-*"]),
    "linux-arm64": ("Linux ARM64", ["sdl3-freerdp-*-linux-aarch64*", "freerdp-host-*-linux-aarch64*"]),
    "xrdp-arm64": ("the xrdp packages for ARM64", ["*_arm64.deb", "*.aarch64.rpm"]),
}
HOST_TESTS_NEED = ["windows", "wasm-build", "windows-host-build / build"]
# job (every leg of its matrix): system, kind, the jobs it needs. "build": without it there are no files;
# "test": without a machine the files go out untested; "extra": waited for, its result changes nothing.
# GitHub lists a job only once the jobs it needs have ended, so they are named here too
JOBS = {
    "windows": ("windows", "build", ["releases"]),
    "windows-host-build / build": ("windows", "build", ["releases"]),
    "windows-hevc": ("windows", "test", ["windows"]),
    "windows-camera": ("windows", "test", ["windows"]),
    "windows-host / test": ("windows", "test", HOST_TESTS_NEED),
    "windows-host / two-monitors": ("windows", "test", HOST_TESTS_NEED),
    "windows-host / camera": ("windows", "test", HOST_TESTS_NEED),
    "windows-host / native-demo": ("windows", "extra", HOST_TESTS_NEED),
    "macos": ("macos", "build", ["releases"]),
    "mac-host": ("macos", "build", ["releases"]),
    "mac-sign": ("macos", "build", ["macos", "mac-host"]),
    "mac-host-test": ("macos", "test", ["macos", "mac-host", "wasm-build", "demo-media"]),
    "build-arm64": ("linux-arm64", "build", ["releases"]),
    "linux-host-arm64": ("linux-arm64", "build", ["releases"]),
    "linux-host-test-arm64": ("linux-arm64", "test", ["build-arm64", "linux-host-arm64"]),
    "hevc-session-arm64": ("linux-arm64", "test", ["build-arm64"]),
    "hevc-10bit-tests-arm64": ("linux-arm64", "test", ["releases"]),
    "hevc-h2a-tests-arm64": ("linux-arm64", "test", ["releases"]),
    "xrdp-arm64": ("xrdp-arm64", "build", ["build-arm64"]),
    "mutter-arm64": ("xrdp-arm64", "build", ["scripts"]),
}


def leg_state(leg: dict, now: float, looked: float = 0) -> str:
    """ok, failed, skipped, no machine, or wait. looked: the first look, when it counts (see above)."""
    if leg["status"] == "in_progress":
        return "wait"
    if leg["status"] != "completed":
        queued = datetime.fromisoformat(leg["created_at"].replace("Z", "+00:00")).timestamp()
        return "wait" if now - max(queued, looked) < NO_MACHINE_AFTER else "no machine"
    if leg["conclusion"] in ("success", "skipped"):
        return "ok" if leg["conclusion"] == "success" else "skipped"
    # GitHub gives up on a job it finds no machine for after about 15 minutes: cancelled, without a step
    if leg["conclusion"] in ("cancelled", "abandoned") and not leg["steps"] and not leg["runner"]:
        return "no machine"
    return "failed"


def states(job: str, listed: list[dict], now: float, unlisted: dict[str, float], looked: float = 0) -> dict[str, str]:
    """{leg: state} of a job. unlisted remembers since when a job that could be listed is not."""
    since = 0 if job in JOBS and JOBS[job][0] == "macos" else looked
    legs = {j["name"]: leg_state(j, now, since) for j in listed
            if j["name"] == job or j["name"].startswith(job + " (")}
    if legs:
        return legs
    needs = JOBS[job][2] if job in JOBS else []
    before = [s for need in needs for s in states(need, listed, now, unlisted, looked).values()]
    if "wait" in before:
        return {job: "wait"}
    if any(s != "ok" for s in before):
        return {job: "skipped"}
    waited = now - unlisted.setdefault(job, now)
    return {job: "wait" if waited < NO_MACHINE_AFTER else "no machine"}


def decide(listed: list[dict], now: float, unlisted: dict[str, float], looked: float = 0) -> dict:
    """waiting: the jobs still worth waiting for; when there are none, the rest is the decision."""
    waiting, out, failed, untested, note, warnings = [], [], [], [], [], []
    for system, (name, _) in SYSTEMS.items():
        found = {"failed": [], "no machine": [], "skipped": []}
        no_build = False
        for job, (its, kind, _) in JOBS.items():
            if its != system:
                continue
            for leg, state in states(job, listed, now, unlisted, looked).items():
                if state == "wait":
                    waiting.append(leg)
                elif state != "ok" and kind != "extra":
                    found[state].append(leg)
                    no_build = no_build or kind == "build"
        if found["failed"]:
            out.append(system)
            failed.append(system)
            note.append(f"not in this release: {name} (a build or a test failed)")
            warnings.append(f"{name} FAILED ({', '.join(found['failed'])}): its files stay out of this release. "
                            "Look before the go: a fault in shared code counts for Linux x86_64 too")
        elif found["no machine"] or found["skipped"]:
            reason = "GitHub had no machine" if found["no machine"] else "a job before it gave no result"
            (out if no_build else untested).append(system)
            words = "not in this release" if no_build else "in this release, but not fully tested"
            note.append(f"{words}: {name} ({reason})")
            warnings.append(f"{name}: {words}: {reason}: {', '.join(found['no machine'] or found['skipped'])}")
    line = "; ".join(note)
    return {"waiting": waiting, "out": out, "failed": failed, "untested": untested, "warnings": warnings,
            "note": line[:1].upper() + line[1:] + "." if line else ""}


def run_jobs() -> list[dict]:
    """This run's jobs, each one's newest attempt."""
    run = f"repos/{os.environ['GITHUB_REPOSITORY']}/actions/runs/{os.environ['GITHUB_RUN_ID']}"
    lines = subprocess.run(
        ["gh", "api", "--paginate", f"{run}/jobs?per_page=30", "-q",
         ".jobs[] | {name, status, conclusion, created_at, steps: ((.steps // []) | length), "
         "runner: (.runner_name // \"\")}"],
        check=True, stdout=subprocess.PIPE, encoding="utf-8", errors="replace").stdout
    return [json.loads(line) for line in lines.splitlines() if line.strip()]


def wait(fetch=run_jobs, clock=time.time, sleep=time.sleep) -> dict:
    unlisted: dict[str, float] = {}
    failures = 0
    looked = clock()
    while True:
        try:
            listed = fetch()
        except (subprocess.CalledProcessError, json.JSONDecodeError) as e:
            failures += 1
            if failures == 5:
                sys.exit(f"::error::optional-systems: no list of this run's jobs from GitHub: {e}")
        else:
            failures = 0
            decision = decide(listed, clock(), unlisted, looked)
            if not decision["waiting"]:
                return decision
            print("waiting for:", ", ".join(decision["waiting"]), flush=True)
        sleep(POLL)


def prune(folder: Path, out: list[str]) -> list[Path]:
    gone = sorted({f for system in out for pattern in SYSTEMS[system][1]
                   for f in folder.rglob(pattern) if f.is_file()})
    for f in gone:
        f.unlink()
    return gone


def main(args: list[str]) -> None:
    if args == ["wait"]:
        decision = wait()
        for warning in decision["warnings"]:
            print(f"::warning::{warning}")
        lines = [f"out={' '.join(decision['out'])}", f"failed={' '.join(decision['failed'])}", f"untested={' '.join(decision['untested'])}",
                 f"note={decision['note']}"]
        print("\n".join(lines))
        if os.environ.get("GITHUB_OUTPUT"):
            with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as f:
                f.write("\n".join(lines) + "\n")
    elif len(args) == 3 and args[0] == "prune":
        for f in prune(Path(args[1]), args[2].split()):
            print(f"left out: {f}")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
