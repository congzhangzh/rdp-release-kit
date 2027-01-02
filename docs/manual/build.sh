#!/bin/sh
# build.sh [manual.en solution-home.ja ...]: the booklets, side by side (all: no argument); each three times, for contents and page heads
# version.tex holds the release's number; zh-Hant.sh first when a solution-*.zh.tex changed
cd "$(dirname "$0")" || exit 1; out=${OUT:-$PWD/out}; mkdir -p "$out"; rc=0; pids=
[ $# -gt 0 ] || set -- $(ls manual.*.tex solution-*.*.tex | sed 's/\.tex$//')
v=$(sed -n 's/.*{\\kitrelease}{\([0-9.]*\)}.*/\1/p' version.tex)
for b; do ( for i in 1 2 3; do SOURCE_DATE_EPOCH=1798761600 lualatex -interaction=nonstopmode -halt-on-error -output-directory="$out" "$b.tex" >"$out/$b.out" || exit 1; done ) & pids="$pids $!"
  [ "$(echo $pids | wc -w)" -lt "${JOBS:-3}" ] || { for p in $pids; do wait "$p" || rc=1; done; pids=; }; done
for p in $pids; do wait "$p" || rc=1; done
for b; do grep -H -E '^!|^Overfull .hbox \(([5-9]|[0-9]{2,})|Missing character|undefined|Output written' "$out/$b.log" | grep -v "Font Warning" | sed "s#^$out/##"; done
# a reader searches for 3388: no full-width digit may stand in the text of a PDF; and the cover names the release
for b; do pdftotext "$out/$b.pdf" "$out/$b.txt" || rc=1; n=$(grep -oE '０|１|２|３|４|５|６|７|８|９' "$out/$b.txt" | wc -l); [ "$n" = 0 ] || { echo "$b.pdf: $n full-width digits: a search fails"; rc=1; }
  pdftotext -f 1 -l 1 "$out/$b.pdf" - | grep -qxF "v$v" || { echo "$b.pdf: the cover does not say v$v"; rc=1; }; done
exit $rc
