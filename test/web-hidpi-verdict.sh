#!/bin/sh
# test/web-hidpi-verdict.mjs on real log lines (node, no browser): run by the scripts job
set -eu
cd "$(dirname "$0")"
exec node web-hidpi-verdict.test.mjs
