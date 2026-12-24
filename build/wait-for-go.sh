#!/usr/bin/env bash
# wait-for-go.sh <run id> <Linux client archive>: a release that was started with gate=true waits here
# for the go: the ref refs/gates/<run id>-<first 16 digits of the archive's sha256> in this repo. It is
# given by hand or by a script after a check of this run's finished files. No go in time, or no answer
# from the repo: exit 1, and nothing is published. The go is for these files: after a new build it takes
# a new one.
#   GATE_MINUTES (90) and GATE_POLL (20 s): how long it waits, how often it looks
set -euo pipefail
run=${1:?run id} archive=${2:?archive}
sum=$(sha256sum "$archive" | cut -c1-16)
ref="refs/gates/$run-$sum"
end=$(( $(date +%s) + ${GATE_MINUTES:-90} * 60 ))
echo "waiting for the go: $ref ($(basename "$archive"))"
while :; do
  if [ -n "$(git ls-remote origin "$ref")" ]; then echo "the go is there"; exit 0; fi || :
  if [ "$(date +%s)" -ge "$end" ]; then echo "::error::no go for this release: nothing is published"; exit 1; fi
  sleep "${GATE_POLL:-20}"
done
