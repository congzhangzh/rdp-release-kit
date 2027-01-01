#!/bin/sh
# build.sh [en zh ...]: one booklet for each language, side by side (all: no argument); three times, for contents and page heads
cd "$(dirname "$0")" || exit 1; out=${OUT:-$PWD/out}; mkdir -p "$out"; rc=0
[ $# -gt 0 ] || set -- en zh ja fr
for l; do ( for i in 1 2 3; do SOURCE_DATE_EPOCH=1798761600 lualatex -interaction=nonstopmode -halt-on-error -output-directory="$out" "manual.$l.tex" >"$out/manual.$l.out" || exit 1; done ) & pids="$pids $!"; done
for p in $pids; do wait "$p" || rc=1; done
for l; do grep -H -E '^!|^Overfull .hbox \(([5-9]|[0-9]{2,})|Missing character|undefined|Output written' "$out/manual.$l.log" | sed "s#^$out/##"; done; exit $rc
