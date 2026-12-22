# What QUIC's Windows timer brings and costs, in one program (test/quic-turns.patch: FreeRDP's TestQuic with a switch):
#
#   test/quic-turns.ps1 -Program <quic-turns-windows-<arch>.exe> -Out <folder> [-Runs 3]
#
# Client and server are in the program; each run sends each way with the timer off and with it on, in turns: 4 MiB without a
# network, and with 20 ms there and back 32 MiB on a line without a limit, 8 MiB on one of 100 Mbit/s, 4 MiB on one of 20.
#
# The first round (2026-12-22, run 51157347881) had 4 MiB and 20 ms without a limit only, and the limit "the timer halves
# the time": it FAILED, 204 -> 134 ms on x86_64, no gain on ARM64. There the sender is busy sending and hardly waits; the
# timer is for a sender that has to wait because the line is slower than itself. So the lines are new, and these limits
# were set before the second round: on both lines the timer halves the time at least; without a limit it costs a tenth
# more at most, without a network a quarter.
param([string]$Program, [string]$Out, [int]$Runs = 3)
$ErrorActionPreference = "Continue"
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path $Out).Path
$fails = 0
function Say([string]$Line) { $Line | Tee-Object -FilePath "$Out/checks.txt" -Append | Out-Host }
function Check([string]$Name, [bool]$Ok, [string]$Detail) {
    Say "$(if ($Ok) { 'PASS' } else { 'FAIL' })  quic turns: $Name  ($Detail)"
    if (-not $Ok) { $script:fails++ }
}
function Middle($Values) { $v = @($Values | Sort-Object); if ($v.Count) { ($v[[Math]::Floor(($v.Count - 1) / 2)] + $v[[Math]::Floor($v.Count / 2)]) / 2 } else { -1 } }
if ($Program) {
    for ($i = 1; $i -le $Runs; $i++) {
        $p = Start-Process $Program -ArgumentList "TestQuic" -PassThru -NoNewWindow -RedirectStandardOutput "$Out/run-$i.log" -RedirectStandardError "$Out/run-$i.err"
        $null = $p.Handle
        $ended = $p.WaitForExit(480000)
        if (-not $ended) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
        Check "run $i sent everything" ($ended -and $p.ExitCode -eq 0) "exit $(if ($ended) { $p.ExitCode } else { 'none within 8 minutes' })"
    }
}
$all = @(foreach ($f in Get-ChildItem $Out -Filter *.log) {
    foreach ($l in Get-Content $f.FullName) {
        if ($l -match "^turns timer=") { $o = @{}; foreach ($m in [regex]::Matches($l, "([a-z-]+)=(\S+)")) { $o[$m.Groups[1].Value] = $m.Groups[2].Value }; [pscustomobject]$o }
        elseif ($l -match "^turns relay: [1-9]") { Say "INFO  $l" }
    }
})
$ms = @{}
foreach ($net in "0 0", "20 0", "20 100", "20 20") { foreach ($sender in "server", "client") { foreach ($timer in "off", "on") {
    $rtt, $line = $net -split " "
    $where = "$(if ($rtt -eq "0") { 'no network' } else { "$rtt ms" })$(if ($line -ne "0") { ", a line of $line Mbit/s" })"
    $x = @($all | Where-Object { $_.rtt -eq $rtt -and $_.line -eq $line -and $_.sender -eq $sender -and $_.timer -eq $timer })
    $ms["$net $sender $timer"] = -1
    if (-not $x.Count) { Check "$sender sends, $where, timer $timer" $false "no transfer"; continue }
    $t = Middle ($x | ForEach-Object { [double]$_.us / 1000 }); $ms["$net $sender $timer"] = $t
    $ends = foreach ($k in "by-timer", "by-timeout", "by-socket", "by-wake", "no-wait") { "$k $([Math]::Round((Middle ($x | ForEach-Object { [double]$_.$k }))))" }
    $rate = Middle ($x | ForEach-Object { ([double]$_.'by-timer' + [double]$_.'by-timeout' + [double]$_.'by-socket' + [double]$_.'by-wake' + [double]$_.'no-wait') * 1e6 / [Math]::Max(1, [double]$_.us) })
    $times = (@($x | ForEach-Object { [double]$_.us / 1000 }) | Sort-Object | ForEach-Object { "{0:N0}" -f $_ }) -join " "
    $asked = ($x | Measure-Object -Property "asked-us" -Sum).Sum; $took = ($x | Measure-Object -Property "short-us" -Sum).Sum
    Say ("INFO  {0} sends {1} MiB, {2}, timer {3}: middle {4:N0} ms of {5} ({6}) = {7:N0} Mbit/s; {8:N0} turns a second: {9}; short waits that ran out took {10:N2} x the time asked; {11:N0} million cycles" -f `
        $sender, $x[0].mib, $where, $timer, $t, $x.Count, $times, ([double]$x[0].mib * 8388.608 / $t), $rate, ($ends -join ", "), $(if ($asked) { $took / $asked } else { 0 }), ((Middle ($x | ForEach-Object { [double]$_.cycles })) / 1e6))
} } }
function Compare-Timer([string]$Net, [string]$Name, [double]$Most) {
    foreach ($sender in "server", "client") {
        $off = $ms["$Net $sender off"]; $on = $ms["$Net $sender on"]
        Check "$sender sends, $Name" ($off -gt 0 -and $on -gt 0 -and $on -le $off * $Most) ("off {0:N0} ms, on {1:N0} ms" -f $off, $on)
    }
}
Compare-Timer "20 20" "20 ms, a line of 20 Mbit/s: the timer halves the time at least" 0.5
Compare-Timer "20 100" "20 ms, a line of 100 Mbit/s: the timer halves the time at least" 0.5
Compare-Timer "20 0" "20 ms, no limit: the timer costs a tenth at most" 1.1
Compare-Timer "0 0" "no network: the timer costs a quarter at most" 1.25
if ($fails) { exit 1 }
