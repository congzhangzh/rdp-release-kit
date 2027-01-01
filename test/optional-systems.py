#!/usr/bin/env python3
"""Tests build/optional-systems.py on made-up lists of jobs (no network), and that kit.yml agrees with it.

  test/optional-systems.py
"""
import importlib.util
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

KIT = Path(__file__).resolve().parent.parent
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("optional_systems", KIT / "build/optional-systems.py")
o = importlib.util.module_from_spec(spec)
spec.loader.exec_module(o)

T0 = o.datetime.fromisoformat("2026-12-25T12:00:00+00:00").timestamp()
# the legs GitHub shows for a job, where the name alone is not one
LEGS = {"windows": ["windows (x86_64)", "windows (aarch64)"], "macos": ["macos (arm64, macos-15)"],
        "windows-camera": ["windows-camera (windows-2025)", "windows-camera (windows-11-arm, -TakeOverConsole)"],
        "linux-host-test-arm64": ["linux-host-test-arm64 (gnome, ubuntu-24.04-arm)",
                                  "linux-host-test-arm64 (xorg, ubuntu-24.04-arm)"]}
GREEN = dict(status="completed", conclusion="success", steps=9, runner="r")
FAILED = dict(GREEN, conclusion="failure")
RUNNING = dict(GREEN, status="in_progress", conclusion=None)
QUEUED = dict(status="queued", conclusion=None, steps=0, runner="")
GIVEN_UP = dict(status="completed", conclusion="cancelled", steps=0, runner="")
SKIPPED = dict(GIVEN_UP, conclusion="skipped")
UNLISTED = None


def listing(**changes):
    """Every job green but the changes: {job, or one leg of it: state}."""
    jobs = []
    for job in ["scripts", "releases", "wasm-build", "demo-media", "build (ubuntu-24.04)", *o.JOBS]:
        for leg in LEGS.get(job, [job]):
            state = changes.get(leg, changes.get(job, GREEN))
            if state is not UNLISTED:
                jobs.append({"name": leg, "created_at": "2026-12-25T12:00:00Z", **state})
    return jobs


def decide(after=3600, unlisted=None, looked=0, **changes):
    return o.decide(listing(**changes), T0 + after, {} if unlisted is None else unlisted, looked)


class Decide(unittest.TestCase):
    def check(self, d, out=(), untested=(), waiting=()):
        self.assertEqual((d["out"], d["untested"], d["waiting"]), (list(out), list(untested), list(waiting)), d)

    def test_all_green(self):
        d = decide()
        self.check(d)
        self.assertEqual((d["note"], d["warnings"]), ("", []))

    def test_a_build_without_a_machine_after_two_minutes(self):
        jobs = {"macos": QUEUED, "mac-sign": UNLISTED, "mac-host-test": UNLISTED}
        d = decide(after=119, **jobs)
        self.assertIn("macos (arm64, macos-15)", d["waiting"])
        d = decide(after=120, **jobs)
        self.check(d, out=["macos"])
        self.assertEqual(d["note"], "Not in this release: macOS (GitHub had no machine).")

    def test_a_wait_for_one_of_our_own_places_is_no_missing_machine(self):
        # queued an hour ago, behind this round's own jobs: two minutes from the first look on
        job = {"windows-camera (windows-2025)": QUEUED}
        self.check(decide(after=3719, looked=T0 + 3600, **job), waiting=list(job))
        self.check(decide(after=3720, looked=T0 + 3600, **job), untested=["windows"])
        # a Mac has places of its own
        self.check(decide(after=3601, looked=T0 + 3600, **{"mac-host-test": QUEUED}), untested=["macos"])

    def test_a_machine_github_gave_up_on(self):
        # kit run 51810552648: no machine for macos, the jobs behind it skipped
        self.check(decide(macos=GIVEN_UP, **{"mac-sign": SKIPPED, "mac-host-test": SKIPPED}), out=["macos"])
        self.check(decide(macos=dict(GIVEN_UP, conclusion="abandoned"), **{"mac-sign": SKIPPED}), out=["macos"])

    def test_a_test_without_a_machine_goes_out_untested(self):
        d = decide(**{"mac-host-test": GIVEN_UP})
        self.check(d, untested=["macos"])
        self.assertEqual(d["note"], "In this release, but not fully tested: macOS (GitHub had no machine).")
        self.check(decide(**{"linux-host-test-arm64 (xorg, ubuntu-24.04-arm)": QUEUED}), untested=["linux-arm64"])

    def test_no_arm64_machine_at_all(self):
        arm = {j: QUEUED for j, (s, _, needs) in o.JOBS.items() if "arm64" in s and needs in (["releases"], ["scripts"])}
        arm |= {j: UNLISTED for j, (s, _, _) in o.JOBS.items() if "arm64" in s and j not in arm}
        d = decide(**arm)
        self.check(d, out=["linux-arm64", "xrdp-arm64"])
        self.assertIn("Linux ARM64", d["note"])

    def test_a_running_one_is_waited_for_however_long(self):
        self.check(decide(after=9000, **{"windows-host / test": RUNNING}), waiting=["windows-host / test"])

    def test_jobs_behind_a_running_one_are_waited_for(self):
        d = decide(**{"windows": RUNNING, **{j: UNLISTED for j in o.JOBS if j.startswith("windows-")}})
        self.assertIn("windows-host / test", d["waiting"])

    def test_a_job_github_has_not_listed_yet(self):
        # everything it needs is green: 2 minutes from when we first miss it, also in a rerun
        seen = {}
        self.check(decide(after=5000, unlisted=seen, **{"mac-sign": UNLISTED}), waiting=["mac-sign"])
        self.check(decide(after=5119, unlisted=seen, **{"mac-sign": UNLISTED}), waiting=["mac-sign"])
        self.check(decide(after=5120, unlisted=seen, **{"mac-sign": UNLISTED}), out=["macos"])

    def test_failed_ones_stay_out_and_say_so(self):
        for job, system in (("windows (aarch64)", "windows"), ("windows-camera (windows-2025)", "windows"),
                            ("mac-sign", "macos"), ("hevc-session-arm64", "linux-arm64"), ("xrdp-arm64", "xrdp-arm64")):
            with self.subTest(job):
                d = decide(**{job: FAILED})
                self.check(d, out=[system])
                self.assertIn(f"FAILED ({job})", d["warnings"][0])
                self.assertIn("a build or a test failed", d["note"])
                self.assertEqual(d["failed"], [system])
        # stopped at work (a time limit, a lost machine) is no missing machine
        self.check(decide(macos=dict(GIVEN_UP, steps=5, runner="m")), out=["macos"])
        self.check(decide(macos=dict(GREEN, conclusion="timed_out")), out=["macos"])

    def test_failed_wins_over_no_machine_and_others_still_go(self):
        d = decide(**{"mac-host": FAILED, "macos": GIVEN_UP, "windows-hevc": QUEUED})
        self.check(d, out=["macos"], untested=["windows"])
        self.assertEqual(d["failed"], ["macos"])
        self.assertEqual(decide(macos=GIVEN_UP)["failed"], [])
        self.assertIn("macOS (a build or a test failed)", d["note"])

    def test_the_demo_clip_never_counts_but_is_waited_for(self):
        self.check(decide(**{"windows-host / native-demo": FAILED}))
        self.check(decide(**{"windows-host / native-demo": RUNNING}), waiting=["windows-host / native-demo"])

    def test_linux_x86_64_is_not_judged_here(self):
        self.check(decide(**{"build (ubuntu-24.04)": FAILED}))


class Wait(unittest.TestCase):
    def test_until_the_running_one_ends(self):
        looks = [listing(**{"mac-sign": RUNNING}), subprocess.CalledProcessError(1, "gh"), listing()]
        now = [T0]

        def fetch():
            look = looks.pop(0)
            if isinstance(look, Exception):
                raise look
            return look
        d = o.wait(fetch, lambda: now[0], lambda s: now.__setitem__(0, now[0] + s))
        self.assertEqual((d["out"], looks, now[0]), ([], [], T0 + 2 * o.POLL))

    def test_no_answer_stops_the_release(self):
        def fetch():
            raise subprocess.CalledProcessError(1, "gh")
        with self.assertRaises(SystemExit) as e:
            o.wait(fetch, lambda: T0, lambda s: None)
        self.assertNotIn(e.exception.code, (0, None))


class Prune(unittest.TestCase):
    def test_only_the_systems_left_out(self):
        names = ["sdl3-freerdp-1-linux-x86_64.tar.xz", "sdl3-freerdp-1-linux-aarch64.tar.xz",
                 "sdl3-freerdp-1-windows-aarch64.zip", "sdl3-freerdp-1-macos-arm64.tar.xz",
                 "freerdp-host-1-linux-x86_64-gpl.tar.xz", "freerdp-host-1-linux-aarch64.tar.xz.sha256",
                 "x/xrdp_1_amd64.deb", "x/xrdp_1_arm64.deb", "x/xrdp-1.fc45.aarch64.rpm", "x/mutter-common-1.noarch.rpm"]
        gone = {"windows": {2}, "macos": {3}, "linux-arm64": {1, 5}, "xrdp-arm64": {7, 8}}
        self.assertEqual(set(gone), set(o.SYSTEMS))
        for system, which in gone.items():
            with self.subTest(system), tempfile.TemporaryDirectory() as d:
                for n in names:
                    (Path(d) / n).parent.mkdir(exist_ok=True)
                    (Path(d) / n).touch()
                got = {str(f.relative_to(d)) for f in o.prune(Path(d), [system])}
                self.assertEqual(got, {names[i] for i in which})
                self.assertEqual(sum(f.is_file() for f in Path(d).rglob("*")), len(names) - len(which))


def workflow(name):
    """{job: the jobs it needs} of a workflow."""
    text = (KIT / ".github/workflows" / name).read_text(encoding="utf-8").partition("\njobs:\n")[2]
    parts = re.split(r"^  ([A-Za-z0-9_-]+):\n", text, flags=re.M)
    needs = {}
    for job, body in zip(parts[1::2], parts[2::2]):
        m = re.search(r"^    needs: \[?([^\]\n]*)", body, re.M)
        needs[job] = re.split(r",\s*", m[1]) if m else []
    return needs


class Workflow(unittest.TestCase):
    kit = workflow("kit.yml")

    def behind(self, job):
        found = set()
        todo = [job]
        while todo:
            for n in self.kit[todo.pop()]:
                if n not in found:
                    found.add(n)
                    todo.append(n)
        return found

    def test_the_release_and_the_demos_wait_for_no_optional_job(self):
        optional = {j.split(" / ")[0] for j in o.JOBS}
        for job in ("release", "demo", "screens"):
            self.assertEqual(self.behind(job) & optional, set(), job)

    def test_a_failed_system_waits_for_the_go(self):
        text = (KIT / ".github/workflows/kit.yml").read_text(encoding="utf-8")
        go = re.findall(r"^        if: (.*)\n        run: build/wait-for-go\.sh ", text, re.M)
        self.assertEqual(len(go), 1)
        self.assertIn("|| steps.optional.outputs.failed != ''", go[0])

    def test_every_job_is_known(self):
        # a new job on another system must stand in JOBS, or its failure would pass unseen
        pre_releases = {"pipewire-xrdp-release", "mutter-release"}
        # freerdp-unit-tests: Linux x86_64, but the release does not wait for it yet
        known = {"release", "screens", "demo-media", "freerdp-unit-tests"} | pre_releases | self.behind("release")
        self.assertEqual(set(self.kit) - known, {j.split(" / ")[0] for j in o.JOBS})
        # windows-host.yml is called twice: windows-host-build for its build, windows-host for the rest
        host = {f"windows-host / {j}" for j in workflow("windows-host.yml")} - {"windows-host / client"}
        host = host - {"windows-host / build"} | {"windows-host-build / build"}
        self.assertEqual(host, {j for j in o.JOBS if " / " in j})

    def test_the_windows_host_builds_first_and_its_tests_wait(self):
        text = (KIT / ".github/workflows/windows-host.yml").read_text(encoding="utf-8")
        jobs = dict(re.findall(r"^  ([a-z-]+):\n((?:(?:    .*)?\n)+)", text.partition("\njobs:\n")[2], re.M))
        condition = {job: re.search(r"^    if: (.*)$", body, re.M)[1] for job, body in jobs.items()}
        self.assertEqual(condition.pop("build"), "inputs.part != 'tests'")
        self.assertEqual(condition.pop("client"), "${{ !inputs.from_run }}")
        for job, when in condition.items():
            self.assertIn("inputs.part != 'build'", when, job)
            self.assertIn("(needs.build.result == 'success' || inputs.part == 'tests')", when, job)
        self.assertEqual(self.kit["windows-host-build"], ["releases"])
        self.assertLessEqual({"windows", "wasm-build", "windows-host-build"}, set(self.kit["windows-host"]))

    def test_the_page_waits_for_one_xrdp_only(self):
        self.assertIn("xrdp-debian-13", self.kit["wasm"])
        self.assertNotIn("xrdp", self.behind("wasm"))
        # and Debian 13 is built once: the list the other distributions take goes without it
        text = (KIT / ".github/workflows/kit.yml").read_text(encoding="utf-8")
        self.assertEqual(text.count("fromJSON(needs.releases.outputs.images_but_debian_13)"), 1)

    def test_the_needs_agree(self):
        for job, (_, _, needs) in o.JOBS.items():
            if " / " not in job:
                self.assertLessEqual(set(needs), set(self.kit[job]), job)
                self.assertLessEqual(set(self.kit[job]) - set(needs), {"releases"}, job)

    def test_a_failed_linux_x86_64_job_means_no_release(self):
        text = (KIT / ".github/workflows/kit.yml").read_text(encoding="utf-8")
        condition = re.search(r"^  release:\n    if: >-\n(.*?)^    needs:", text, re.M | re.S)[1]
        for job in self.kit["release"]:
            self.assertIn(f"needs.{job}.result == 'success'", condition)
        # the one exception, xrdp (docs/RELEASE.md), as before
        self.assertEqual(re.findall(r"needs\.([a-z0-9-]+)\.result == 'failure'", condition),
                         ["xrdp", "xrdp-debian-13"])


if __name__ == "__main__":
    unittest.main()
