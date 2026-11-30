# probe-hevc-encoders

A record, not a kit test: how fast are the HEVC **software** encoders in the four modes
**420-8, 420-10, 444-8, 444-10** on the runners the kit uses (ubuntu-24.04 x86_64,
ubuntu-24.04-arm, macos-15, windows-2025), and is every bitstream what was asked for?
Run it by hand: Actions → `probe-hevc-encoders` → Run workflow (`workflow_dispatch` only; it
publishes nothing, each job uploads its `probe-out/` as an artifact).

## What runs

| Piece | What it does |
|---|---|
| `pattern.py` | Our own synthetic screen content (windows, text-like 1-px glyph strokes, red on blue, 1-px coloured lines, a 16-bit gradient band, chroma checkerboards), drawn once, converted once (BT.709, **full range**, H.273: `Y = round((2^n-1)E'Y)`, `C = round((2^n-1)E'P + 2^(n-1))`; 4:2:0 = rounded 2x2 average), then N frames with a scrolling terminal and a panning line panel. Writes `<W>x<H>_<fmt>.yuv`, `<W>x<H>_rgb0.ppm`, `<W>x<H>_pattern.json` (probe-line geometry + exact Y'CbCr of the probe colours). |
| `run.sh` | The matrix: resolution x mode x encoder setting, one row per case in `results.tsv`, a log per case in `logs/`. |
| `build-kvazaar.sh` | Kvazaar at the pinned SHA: CMake + Ninja, Release, static, default bit depths `8;10;12`. |
| `sps.py` | Parses the first SPS: `general_profile_idc`, RExt constraint flags, `chroma_format_idc`, bit depths. |
| `util.py` | `measure` (wall time, peak RSS, CPU time of one encode), `compare` (frame 0 PSNR + chroma check), `table`, `sysinfo`. |
| `../vt-hevc444-encode.c` | macOS only: lists the VideoToolbox HEVC encoders, then tries every mode with hardware disabled (`sw-only`) and allowed (`hw-allowed`), 1920x1080, 30 frames. The 4:4:4 profile constants are not public: looked up with `dlsym`, else tried as plain strings. |

### Encoder settings

- **Kvazaar** (options from the README at the pinned SHA, "Parameters" and "LP-GOP syntax"):
  `--preset ultrafast|superfast` (first, later options override it), `--gop 0` ("0: Disabled",
  no B-frame pyramid: low-delay P), no lookahead (its default is 0 unless `--crf`/`--bitrate`),
  `--owf N` ("Process N+1 frames at a time": N frames of latency; default input `0`),
  `--threads 4|8`, `--input-format P420|P444`, `--input-bitdepth` = `--output-bitdepth` = 8|10,
  `--qp 22`, `--no-psnr` (its PSNR would cost encode time), `--no-info`, `--range pc` + BT.709 VUI.
- **x265** (the OS package: apt / brew / pacman): `--preset ultrafast --tune zerolatency`
  (no B-frames, no lookahead, one frame thread), `--pools 4|8`, `--input-csp i420|i444`,
  `--input-depth` = `--output-depth`, `--profile main|main10|main444-8|main444-10`, `--qp 22`,
  `--range full` + BT.709 VUI. 10-bit needs a high-bit-depth (multilib) build: see
  `versions.txt` (`x265 --version` prints "8bit+10bit+12bit" for one); a build without it fails
  those rows with `FAIL(encode rc=…)`.

## The Kvazaar pin

`KVAZAAR_SHA: 9657b0ba4c2895b00f9490913cd025965bdfad7c` (master, 2026-11-30, "Merge pull request
#454"). Pinned to master, not a release, because **4:4:4 (RExt) is only on master since b5f9a7ce0
(2026-11-12), multilib 8/10/12 since 590e64223 (2026-11-14); recheck at each Kvazaar release**
and move the pin to the first release that has both.

## Reading results.tsv

One row per case; a failed case is a row with `status=FAIL(<reason>)`, the matrix never stops.

| Column | Meaning |
|---|---|
| `os`, `arch` | runner label, `uname -m` |
| `encoder`, `preset`, `threads` | `kvazaar` (`<preset>-owf<N>`), `x265` (`ultrafast-zerolatency`), `videotoolbox` (`sw-only` / `hw-allowed`, threads `-`) |
| `res`, `mode` | resolution; `420-8`, `420-10`, `444-8`, `444-10` |
| `fps` | frames / wall seconds of the whole encoder process (start-up and file reading included). VideoToolbox: frames out / time from the first EncodeFrame to CompleteFrames |
| `peak_rss_kb` | peak resident memory of the encoder (POSIX `wait4` rusage, as `time -v` / `time -l`; Windows: PeakWorkingSetSize polled every 50 ms) |
| `profile_idc`, `chroma_format_idc`, `bit_depth` | from the stream's SPS (`sps.py`): profile 1 Main, 2 Main10, 4 RExt (the 4:4:4 profiles); chroma 1 = 4:2:0, 3 = 4:4:4 |
| `psnr_y/u/v` | frame 0 decoded by ffmpeg vs the input frame 0, dB per plane (`inf` = identical) |
| `chroma_sharp` | `PASS(r)` / `FAIL(r)`: along the 1-px red line on blue (a horizontal one at an even row, a vertical one at an even column), the decoded Cb and Cr of the line pixel must differ from the neighbour's by more than half of the true difference; `r` is the worst decoded/true ratio of Cb and Cr. **4:4:4 should PASS, 4:2:0 must FAIL** (the line and its neighbour share one chroma sample) |
| `status` | `OK`, or the first problem: encode exit code, missing output, decoded frames != N (ffprobe `-count_frames`), SPS chroma format or bit depth not the mode's. VideoToolbox rows add `;hw=<0/1>;id=<encoder id>` |

Also in the artifact: `sysinfo.txt` (CPU model, logical CPUs, memory), `versions.txt` and
`packages.txt` (encoder and ffmpeg versions), `SOURCE_COMMIT`, `kvazaar-build.log`,
`pattern/` (frame 0 as PPM + `pattern.json`), `logs/<case>.log` (the exact command, rusage, full
SPS, ffprobe, compare details), and on macOS `vt/` (`vt.log`, the `.h265` streams, ffprobe).
The job summary shows the same table.

Local run (small): `OUT=out WORK=work RESOLUTIONS=640x360 FRAMES=3 KVAZAAR=/path/to/kvazaar bash run.sh`.
