#!/usr/bin/env bash
# run.sh: the encode matrix of the HEVC encoder probe (see README.md). bash on Linux, macOS, MSYS2.
#
# For each resolution x mode (420-8 420-10 444-8 444-10) it encodes our own synthetic screen
# content (pattern.py) with Kvazaar (low delay: --gop 0, no lookahead, per preset x owf x
# threads) and x265 (ultrafast + zerolatency, per thread pool size), then checks every stream:
# the SPS (sps.py: profile_idc, chroma_format_idc, bit depth), a real decode of all frames
# (ffprobe -count_frames), frame 0 decoded by ffmpeg vs the input (PSNR per plane) and the 1-px
# chroma check on the red-on-blue probe lines. One row per case in $OUT/results.tsv; a failed
# case is a row with status FAIL(<reason>), never the end of the matrix.
#
# Env: OUT, WORK (dirs), KVAZAAR (binary; empty = skip), X265 (x265; empty = skip), FFMPEG,
#   FFPROBE, PY, OS_LABEL, FRAMES (60), FPS (60), QP (22), RESOLUTIONS ("1920x1080 2560x1440"),
#   MODES ("420-8 420-10 444-8 444-10"), THREADS ("4 8"), KVZ_PRESETS ("ultrafast superfast"),
#   KVZ_OWF ("0"), KEEP_STREAMS (0: delete each stream once checked; 1: keep under $OUT/streams)
#
# No `set -e`: every step of a case is checked by hand so one failure is one FAIL row.
set -uo pipefail

PROBE=$(cd "$(dirname "$0")" && pwd)
OUT=$(mkdir -p "${OUT:-probe-out}" && cd "${OUT:-probe-out}" && pwd)
WORK=$(mkdir -p "${WORK:-probe-work}" && cd "${WORK:-probe-work}" && pwd)
KVAZAAR=${KVAZAAR:-}
X265=${X265-x265}
FFMPEG=${FFMPEG:-ffmpeg}
FFPROBE=${FFPROBE:-ffprobe}
PY=${PY:-python3}
OS_LABEL=${OS_LABEL:-$(uname -s)}
ARCH=$(uname -m)
FRAMES=${FRAMES:-60}
FPS=${FPS:-60}
QP=${QP:-22}
RESOLUTIONS=${RESOLUTIONS:-1920x1080 2560x1440}
MODES=${MODES:-420-8 420-10 444-8 444-10}
THREADS=${THREADS:-4 8}
KVZ_PRESETS=${KVZ_PRESETS:-ultrafast superfast}
KVZ_OWF=${KVZ_OWF:-0}
KEEP_STREAMS=${KEEP_STREAMS:-0}
export PYTHONUTF8=1
UTIL=$PROBE/util.py
TSV=$OUT/results.tsv
mkdir -p "$OUT/logs" "$OUT/pattern" "$WORK/in"
[ "$KEEP_STREAMS" = 1 ] && mkdir -p "$OUT/streams"
[ -s "$TSV" ] || "$PY" "$UTIL" header | tr -d '\r' > "$TSV"

# ---------------------------------------------------------------- the machine and the tools
{
  echo "os_label=$OS_LABEL arch=$ARCH nproc=$(nproc 2>/dev/null || sysctl -n hw.logicalcpu 2>/dev/null || echo ?)"
  "$PY" "$UTIL" sysinfo | tr -d '\r'
  case "$(uname -s)" in
    Linux) lscpu 2>/dev/null || true ;;
    Darwin) sysctl hw.model hw.ncpu hw.perflevel0.logicalcpu hw.perflevel1.logicalcpu machdep.cpu.brand_string 2>/dev/null || true ;;
  esac
} > "$OUT/sysinfo.txt" 2>&1
cat "$OUT/sysinfo.txt"
{
  if [ -n "$KVAZAAR" ]; then echo "== $KVAZAAR --version"; "$KVAZAAR" --version 2>&1 || true; fi
  if [ -n "$X265" ]; then echo "== $X265 --version"; "$X265" --version 2>&1 || true; fi
  echo "== $FFMPEG -version"; "$FFMPEG" -hide_banner -version 2>&1 | head -3 || true
  echo "== hevc decoder"; "$FFMPEG" -hide_banner -h decoder=hevc 2>&1 | head -4 || true
} > "$OUT/versions.txt" 2>&1
cat "$OUT/versions.txt"

mode_fmt() {
  case $1 in
    420-8) echo yuv420p ;; 420-10) echo yuv420p10le ;;
    444-8) echo yuv444p ;; 444-10) echo yuv444p10le ;;
    *) echo "unknown mode $1" >&2; return 1 ;;
  esac
}

row() { local IFS=$'\t'; echo "$OS_LABEL${IFS}$ARCH${IFS}$*" >> "$TSV"; }

# run_case <encoder> <preset label> <threads> <res> <mode> <input> <pattern.json> -- <cmd...>
# The command must write out.h265 in the current directory ($WORK).
run_case() {
  local enc=$1 plabel=$2 thr=$3 res=$4 mode=$5 in=$6 pat=$7
  shift 8
  local fmt bits id log fps="-" rss="-" rc wall prof="-" chroma="-" bd="-" py="-" pu="-" pv="-" sharp="-"
  local status=OK nb want_cf line
  fmt=$(mode_fmt "$mode") || return 0
  bits=${mode#*-}
  want_cf=1; [ "${mode%-*}" = 444 ] && want_cf=3
  id="$enc-$plabel-t$thr-$res-$mode"
  log="$OUT/logs/$id.log"
  : > "$log"
  rm -f out.h265 dec0.yuv stats.txt
  echo "--- $id"
  "$PY" "$UTIL" measure --stats stats.txt --log "$log" -- "$@"
  rc=$(sed -n 's/^rc=//p' stats.txt 2>/dev/null | tr -d '\r')
  wall=$(sed -n 's/^wall_s=//p' stats.txt 2>/dev/null | tr -d '\r')
  rss=$(sed -n 's/^peak_rss_kb=//p' stats.txt 2>/dev/null | tr -d '\r')
  cat stats.txt >> "$log" 2>/dev/null
  [ -n "$rss" ] && [ "$rss" != -1 ] || rss="-"
  if [ "${rc:-x}" != 0 ]; then
    status="FAIL(encode rc=${rc:-?})"
    tail -5 "$log" | sed 's/^/    /'
  else
    fps=$(awk -v n="$FRAMES" -v t="$wall" 'BEGIN { if (t > 0) printf "%.2f", n / t; else print "-" }')
    [ -s out.h265 ] || status="FAIL(no output)"
  fi
  if [ -s out.h265 ]; then
    line=$("$PY" "$PROBE/sps.py" --tsv out.h265 2>>"$log" | tr -d '\r')
    IFS=$'\t' read -r prof chroma bd <<< "$line"
    "$PY" "$PROBE/sps.py" out.h265 >> "$log" 2>&1
    echo "== ffprobe (decodes every frame)" >> "$log"
    "$FFPROBE" -v error -count_frames -select_streams v:0 \
      -show_entries stream=codec_name,profile,pix_fmt,bits_per_raw_sample,width,height,color_range,nb_read_frames \
      -of default=nw=1 -f hevc out.h265 > ffprobe.txt 2>> "$log"
    tr -d '\r' < ffprobe.txt >> "$log"
    nb=$(tr -d '\r' < ffprobe.txt | sed -n 's/^nb_read_frames=//p')
    if "$FFMPEG" -v error -y -f hevc -i out.h265 -frames:v 1 -f rawvideo -pix_fmt "$fmt" dec0.yuv >> "$log" 2>&1; then
      line=$("$PY" "$UTIL" compare --ref "$in" --dec dec0.yuv --res "$res" --fmt "$fmt" --pattern "$pat" 2>>"$log" | tr -d '\r')
      IFS=$'\t' read -r py pu pv sharp <<< "$line"
    elif [ "$status" = OK ]; then
      status="FAIL(ffmpeg decode)"
    fi
    if [ "$status" = OK ]; then
      if [ "${nb:-0}" != "$FRAMES" ]; then status="FAIL(decoded ${nb:-0}/$FRAMES frames)"
      elif [ "$chroma" != "$want_cf" ]; then status="FAIL(sps chroma_format_idc=$chroma want $want_cf)"
      elif [ "$bd" != "$bits" ]; then status="FAIL(sps bit_depth=$bd want $bits)"
      fi
    fi
    if [ "$KEEP_STREAMS" = 1 ]; then mv out.h265 "$OUT/streams/$id.h265"; fi
  fi
  rm -f out.h265 dec0.yuv
  echo "    fps=$fps rss_kb=$rss sps=$prof/$chroma/$bd psnr=$py/$pu/$pv chroma=$sharp $status"
  row "$enc" "$plabel" "$thr" "$res" "$mode" "$fps" "$rss" "$prof" "$chroma" "$bd" "$py" "$pu" "$pv" "$sharp" "$status"
  return 0
}

cd "$WORK" || exit 1
for res in $RESOLUTIONS; do
  fmts=""
  for mode in $MODES; do fmts="$fmts${fmts:+,}$(mode_fmt "$mode")"; done
  echo "=== pattern $res: $fmts, $FRAMES frames"
  if ! "$PY" "$PROBE/pattern.py" --out in --res "$res" --frames "$FRAMES" --formats "$fmts" 2>&1 | tr -d '\r' | tee -a "$OUT/logs/pattern.log"; then
    for mode in $MODES; do row "-" "-" "-" "$res" "$mode" - - - - - - - - - "FAIL(pattern.py)"; done
    continue
  fi
  cp "in/${res}_rgb0.ppm" "in/${res}_pattern.json" "$OUT/pattern/"
  pat="in/${res}_pattern.json"
  for mode in $MODES; do
    fmt=$(mode_fmt "$mode")
    bits=${mode#*-}
    in="in/${res}_$fmt.yuv"
    case $mode in
      420-*) kfmt=P420; xcsp=i420 ;;
      444-*) kfmt=P444; xcsp=i444 ;;
    esac
    case $mode in
      420-8) xprof=main ;; 420-10) xprof=main10 ;; 444-8) xprof=main444-8 ;; 444-10) xprof=main444-10 ;;
    esac
    if [ -n "$KVAZAAR" ]; then
      for preset in $KVZ_PRESETS; do
        for owf in $KVZ_OWF; do
          for t in $THREADS; do
            # --preset first: later options override it (cli.c parses in order). --gop 0 = no
            # B-frame pyramid (low delay P), lookahead stays 0 (no --crf/--bitrate), --owf N =
            # N+1 frames in flight (N frames of latency), WPP on (default).
            run_case kvazaar "$preset-owf$owf" "$t" "$res" "$mode" "$in" "$pat" -- \
              "$KVAZAAR" --preset "$preset" -i "$in" --input-res "$res" --input-format "$kfmt" \
              --input-bitdepth "$bits" --output-bitdepth "$bits" --input-fps "$FPS" -n "$FRAMES" \
              --gop 0 --owf "$owf" --threads "$t" --qp "$QP" --no-psnr --no-info \
              --range pc --colorprim bt709 --transfer bt709 --colormatrix bt709 -o out.h265
          done
        done
      done
    fi
    if [ -n "$X265" ]; then
      for t in $THREADS; do
        # zerolatency: no B-frames, no lookahead, no cutree, frame threads 1; --pools N = N
        # worker threads (WPP). --output-depth 10 needs a high-bit-depth (multilib) x265.
        run_case x265 ultrafast-zerolatency "$t" "$res" "$mode" "$in" "$pat" -- \
          "$X265" --preset ultrafast --tune zerolatency --input "$in" --input-res "$res" \
          --fps "$FPS" --frames "$FRAMES" --input-csp "$xcsp" --input-depth "$bits" \
          --output-depth "$bits" --profile "$xprof" --pools "$t" --qp "$QP" --no-info \
          --range full --colorprim bt709 --transfer bt709 --colormatrix bt709 -o out.h265
      done
    fi
  done
  rm -f in/"${res}"_*.yuv  # inputs of 1440p 4:4:4 10-bit are 1.3 GB: free them before the next size
done

# ---------------------------------------------------------------- the table
echo "=== results ($TSV)"
"$PY" "$UTIL" table "$TSV" | tr -d '\r'
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  summary=$GITHUB_STEP_SUMMARY  # a Windows path under MSYS2: make it a POSIX one for bash
  command -v cygpath > /dev/null 2>&1 && summary=$(cygpath -u "$summary")
  echo "### probe-hevc-encoders: $OS_LABEL $ARCH" >> "$summary"
  "$PY" "$UTIL" table "$TSV" --md "$summary" > /dev/null
fi
exit 0
