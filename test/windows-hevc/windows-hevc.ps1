# The Windows client's HEVC decoders on a Windows runner:
#
#   ./test/windows-hevc/windows-hevc.ps1 <kit-hevc-decode exe> <streams dir> <out dir>
#
# Runs kit-hevc-decode.exe (built in the client's own build tree, build/build-windows-client.sh)
# on make-streams.sh's four pictures with FreeRDP's log at DEBUG, keeps each log in <out dir>.
# Which decoder takes HEVC 4:2:0 depends on the machine: Media Foundation when Windows has an
# HEVC decoder for it (the HEVC Video Extensions; GitHub's Windows 11 on ARM image has one, kit
# probe run 46029095346), else FFmpeg. So each run passes only when:
#  - 4:2:0: the exe says PASS (one picture, every quadrant within 24 of its colour), and either
#    Media Foundation decoded it ("HEVC decoder: MediaFoundation"), or FFmpeg did
#    ("HEVC decoder: libavcodec (software)") after Media Foundation said why not ("no
#    MediaFoundation HEVC decoder found"). Which one is printed: the record of this machine.
#  - 4:4:4: PASS, on the GPU through D3D11VA when it has DXVA HEVC Main 4:4:4 ("HEVC 4:4:4
#    decoder: D3D11VA (<adapter>) (hardware), level 4: the GPU has DXVA HEVC Main 4:4:4"; the
#    kit's FFmpeg patch), else by FFmpeg in software, the decoder line naming the GPU's lack
#    ("HEVC 4:4:4 decoder: libavcodec (software), level 4: ...") after Media Foundation refused
#    it at once ("MediaFoundation has no HEVC 4:4:4"; it outputs 4:2:0 only). Never a "level 3"
#    decline: this build has D3D11VA HEVC 4:4:4.
#  - 4:2:0 10-bit (Main 10), the exe opening the decoder for 10 bits: PASS, decoded by FFmpeg
#    ("HEVC 10-bit decoder: libavcodec (software)") after Media Foundation declined it at once
#    ("MediaFoundation is not used for 10-bit HEVC"; it outputs 8 bits only), on every machine.
#  - 4:4:4 10-bit (Main 4:4:4 10): PASS, the same way through DXVA HEVC Main 10 4:4:4, else by
#    FFmpeg ("HEVC 4:4:4 10-bit decoder: libavcodec (software), level 4: ...").
#  - 4:2:0 once more, the exe copied beside a planted "mfplat.dll" (not a DLL at all): the same
#    Media Foundation evidence as the run above. FreeRDP must load Windows' own (System32); with
#    the DLL search order (LoadLibraryA) the planted file comes first, its load fails, and Media
#    Foundation neither decodes nor reaches its decoder lookup. Whether mfplat.dll is one of
#    Windows' KnownDLLs (always the system copy, the hole closed anyway) is printed for the record.
param(
    [Parameter(Mandatory)] [string] $Exe,
    [Parameter(Mandatory)] [string] $Streams,
    [Parameter(Mandatory)] [string] $Out
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$env:WLOG_LEVEL = 'DEBUG'
$script:failed = 0

function Check([string] $name, [bool] $ok) {
    Write-Host ("{0} {1}" -f ($(if ($ok) { 'ok  ' } else { 'FAIL' })), $name)
    if (-not $ok) { $script:failed++ }
}

# decode <name> <profile> <exe>: runs it, keeps the exe's lines and FreeRDP's log in one file
function Decode([string] $name, [string] $prof, [string] $exe) {
    $log = Join-Path $Out "hevc-$name.log"
    $stream = Join-Path $Streams "quadrants-$prof.hevc"
    & $exe $stream $prof *>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $log | Out-Host
    $code = $LASTEXITCODE
    $text = Get-Content -Raw $log
    Check "${name}: exit code 0" ($code -eq 0)
    Check "${name}: PASS" ($text -match '(?m): PASS\s*$')
    return $text
}

$mfDecoded = 'HEVC decoder: MediaFoundation'
$mfDeclined = 'no MediaFoundation HEVC decoder found'
$ffDecoded = 'HEVC decoder: libavcodec (software)'

# 4:2:0: the GPU through D3D11VA first (FreeRDP's D3D11VA subsystem, FFmpeg's hevc_d3d11va2); where
# it declines (no GPU HEVC Main decoder: GitHub's runners), in ONE line, Media Foundation or FFmpeg,
# as this Windows has an HEVC decoder or not
# the adapter's name may hold parentheses itself ("Intel(R) UHD Graphics")
$d3dDecoded = 'HEVC decoder: D3D11VA( \(.*\))? \(hardware\)'
# FreeRDP 20261204.3's decoder order: a declined choice is 'D3D11VA declined: <level>: <why>'
$d3dDeclined = 'HEVC decoder: D3D11VA declined: '
$text = Decode '420' '420' $Exe
$viaGPU = $text -match $d3dDecoded
Check "420: D3D11VA tried first (used, or '$d3dDeclined...')" ($viaGPU -or $text.Contains($d3dDeclined))
# FFmpeg must set D3D11 frames up (hevc_d3d11va2), or a GPU gets frames nobody allocates and every
# picture fails; FreeRDP declines then, naming it ("FFmpeg has no d3d11va hwaccel for hevc d3d11 frames").
# Runners have no GPU: this line is the only place CI sees it
$noHwaccel = 'FFmpeg has no d3d11va hwaccel'
Check "420: FFmpeg has the D3D11VA hwaccel (no '$noHwaccel...')" (-not $text.Contains($noHwaccel))
$viaMF = $text.Contains($mfDecoded)
if ($viaGPU) {
    Write-Host "420: decoded on the GPU through D3D11VA: $($Matches[0])"
} elseif ($viaMF) {
    Write-Host "420: decoded by Media Foundation (this Windows has an HEVC decoder)"
    Check "420: $mfDecoded" $true
} else {
    Write-Host "420: decoded by FFmpeg (this Windows has no HEVC decoder for Media Foundation)"
    Check "420: $ffDecoded" $text.Contains($ffDecoded)
    Check "420: $mfDeclined" $text.Contains($mfDeclined)
}

# 4:4:4: the GPU through D3D11VA when it has DXVA HEVC Main 4:4:4 (the kit's FFmpeg patch, FreeRDP's
# WITH_FFMPEG_D3D11VA_HEVC444); else FFmpeg in software, Media Foundation refusing it. The build has
# it (level 3), so a decline is the GPU's (level 4), and the decoder line says so. Runners have no
# GPU: their record is the software line; a PC's is the D3D11VA one
function Decode444([string] $name, [string] $codec, [string] $dxva) {
    $text = Decode $name $name $Exe
    $no444Build = "this build's FFmpeg has no D3D11VA HEVC 4:4:4"
    Check "${name}: the build has D3D11VA HEVC 4:4:4 (no '$no444Build')" (-not $text.Contains($no444Build))
    if ($text -match "$codec decoder: D3D11VA( \(.*\))? \(hardware\), level 4: the GPU has DXVA HEVC $dxva") {
        Write-Host "${name}: decoded on the GPU through D3D11VA: $($Matches[0])"
    } else {
        Check "${name}: $codec decoder: libavcodec (software)" $text.Contains("$codec decoder: libavcodec (software)")
        Check "${name}: the decoder line names why, the GPU's (level 4)" ($text -match "$codec decoder: libavcodec \(software\), D3D11VA: level 4: ")
    }
    return $text
}
$text = Decode444 '444' 'HEVC 4:4:4' 'Main 4:4:4'
if (-not ($text -match 'HEVC 4:4:4 decoder: D3D11VA')) {
    Check "444: MediaFoundation has no HEVC 4:4:4" $text.Contains('MediaFoundation has no HEVC 4:4:4')
}

# 10 bits: always FFmpeg, Media Foundation declines them
$text = Decode '420-10' '420-10' $Exe
# a GPU with HEVC Main 10 decodes it through D3D11VA; else FFmpeg in software (Media Foundation declines)
if ($text -match 'HEVC 10-bit decoder: D3D11VA( \(.*\))? \(hardware\)') {
    Write-Host "420-10: decoded on the GPU through D3D11VA: $($Matches[0])"
} else {
    Check "420-10: HEVC 10-bit decoder: libavcodec (software)" $text.Contains('HEVC 10-bit decoder: libavcodec (software)')
    Check "420-10: MediaFoundation is not used for 10-bit HEVC" $text.Contains('MediaFoundation is not used for 10-bit HEVC')
}
$text = Decode444 '444-10' 'HEVC 4:4:4 10-bit' 'Main 10 4:4:4'

# a planted mfplat.dll beside the program is not loaded: the same Media Foundation evidence
$known = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\KnownDLLs').PSObject.Properties |
    Where-Object { "$($_.Value)" -ieq 'mfplat.dll' }
Write-Host "mfplat.dll among the KnownDLLs: $(if ($known) { 'yes' } else { 'no' })"
$planted = Join-Path $Out 'planted'
New-Item -ItemType Directory -Force -Path $planted | Out-Null
$plantedExe = Join-Path $planted (Split-Path -Leaf $Exe)
Copy-Item $Exe $plantedExe
Set-Content -Path (Join-Path $planted 'mfplat.dll') -Value 'not a DLL: planted beside the program' -Encoding ascii
$text = Decode '420-planted-mfplat' '420' $plantedExe
if ($viaMF) {
    Check "420-planted-mfplat: $mfDecoded (Windows' own mfplat.dll)" $text.Contains($mfDecoded)
} else {
    Check "420-planted-mfplat: $mfDeclined (Windows' own mfplat.dll)" $text.Contains($mfDeclined)
}

"failed: $script:failed" | Tee-Object -FilePath (Join-Path $Out 'summary.txt') -Append | Out-Host
exit $(if ($script:failed -eq 0) { 0 } else { 1 })
