#!/bin/bash
# Does this round's release carry the macOS files? GitHub sometimes gives a macOS job no machine: the job
# is cancelled after about 20 minutes without having run a step. The release then goes on with the other
# systems (Boss Cong, 2026-12-22: "if github mac starvation, make mac optional"), its notes say so, and the
# files follow with a later release. All of them or none: a client without the host, or an archive that
# mac-sign could not sign, never goes out.
#
#   build/mac-files.sh <the four jobs' results, as JSON: {"macos": "success", ...}>
#
# Prints and writes to GITHUB_OUTPUT: files=yes (built and signed; only mac-host-test, which never holds a
# release, may have had no machine) or files=no (a build or the signing had no machine; the others passed,
# or were skipped behind it). Everything else fails: a macOS job that ran and
# failed, was stopped at work (a time limit, a person), or was skipped with no job without a machine.
# Needs GH_TOKEN with actions: read.
set -euo pipefail
want='["macos","mac-host","mac-host-test","mac-sign"]'
results=${1:?the results of the macOS jobs, as JSON}
jq -e --argjson w "$want" '(keys | sort) == ($w | sort)' <<< "$results" > /dev/null ||
    { echo "mac-files: want the results of $want, got $results" >&2; exit 1; }
out() { echo "files=$1"; [ -z "${GITHUB_OUTPUT:-}" ] || echo "files=$1" >> "$GITHUB_OUTPUT"; }
if jq -e 'all(.[]; . == "success")' <<< "$results" > /dev/null; then out yes; exit 0; fi
# "abandoned" is what a needs.<job>.result says when GitHub gave the job no machine (kit run 51390203067);
# the job list below calls the same job cancelled
if ! jq -e 'all(.[]; IN("success", "cancelled", "abandoned", "skipped"))' <<< "$results" > /dev/null; then
    echo "mac-files: a macOS job failed: $results" >&2; exit 1
fi
# what the jobs themselves say, this attempt's; a job of the matrix is "macos (arm64, macos-15)"
jobs=$(gh api --paginate "repos/${GITHUB_REPOSITORY:?}/actions/runs/${GITHUB_RUN_ID:?}/jobs?per_page=30" \
    -q '.jobs[] | select(.name | test("^(macos|mac-host|mac-host-test|mac-sign)( \\(|$)")) |
        {name, conclusion, steps: ((.steps // []) | length), runner: (.runner_name // "")}' | jq -s .)
bad=$(jq -r '.[] | select(.conclusion != "success" and .conclusion != "skipped") |
    select(.conclusion != "cancelled" or .steps > 0 or .runner != "") | "\(.name): \(.conclusion), \(.steps) steps"' <<< "$jobs")
[ -z "$bad" ] || { echo "mac-files: not a missing machine: $bad" >&2; exit 1; }
none=$(jq -r '[.[] | select(.conclusion == "cancelled") | .name] | join(", ")' <<< "$jobs")
[ -n "$none" ] || { echo "mac-files: macOS jobs are missing, but none was without a machine: $results" >&2; exit 1; }
if jq -e '.macos == "success" and ."mac-host" == "success" and ."mac-sign" == "success"' <<< "$results" > /dev/null; then
    echo "::warning::GitHub had no machine for: $none; the macOS files are built and signed, this round's test on a Mac is missing"
    out yes
else
    echo "::warning::GitHub had no machine for: $none; this release goes out without the macOS files"
    out no
fi
