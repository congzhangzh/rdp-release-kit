# What QUIC's Windows timer brings and costs, in one program (test/quic-turns.patch: FreeRDP's TestQuic with a switch):
#
#   test/quic-turns.ps1 -Program <quic-turns-windows-<arch>.exe> -Out <folder> [-Runs 3]
#
# Client and server are in the program; each run sends 4 MiB each way eight times with the timer off and eight times
# with it on, in turns, half of them without a network and half with one of 20 ms there and back. The limits below were
# set before the first run on a real Windows (2026-12-22): with 20 ms the timer halves the time at least; without a
# network, where it can't help, it costs a quarter more time at most.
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
        $ended = $p.WaitForExit(300000)
        if (-not $ended) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
        Check "run $i sent everything" ($ended -and $p.ExitCode -eq 0) "exit $(if ($ended) { $p.ExitCode } else { 'none within 5 minutes' })"
    }
}
$all = @(foreach ($f in Get-ChildItem $Out -Filter *.log) {
    foreach ($l in Get-Content $f.FullName) {
        if ($l -match "^turns timer=") { $o = @{}; foreach ($m in [regex]::Matches($l, "([a-z-]+)=(\S+)")) { $o[$m.Groups[1].Value] = $m.Groups[2].Value }; [pscustomobject]$o }
        elseif ($l -match "^turns relay: [1-9]") { Say "INFO  $l" }
    }
})
$ms = @{}
foreach ($rtt in "0", "20") { foreach ($sender in "server", "client") { foreach ($timer in "off", "on") {
    $x = @($all | Where-Object { $_.rtt -eq $rtt -and $_.sender -eq $sender -and $_.timer -eq $timer })
    $t = Middle ($x | ForEach-Object { [double]$_.ms }); $ms["$rtt $sender $timer"] = $t
    if (-not $x.Count) { Check "$sender sends, $rtt ms, timer $timer" $false "no transfer"; continue }
    $ends = foreach ($k in "by-timer", "by-timeout", "by-socket", "by-wake", "no-wait") { "$k $([Math]::Round((Middle ($x | ForEach-Object { [double]$_.$k }))))" }
    $rate = Middle ($x | ForEach-Object { ([double]$_.'by-timer' + [double]$_.'by-timeout' + [double]$_.'by-socket' + [double]$_.'by-wake' + [double]$_.'no-wait') * 1000 / [Math]::Max(1, [double]$_.ms) })
    $times = (@($x | ForEach-Object { [int]$_.ms }) | Sort-Object) -join " "
    Say ("INFO  {0} sends 4 MiB, network {1} ms, timer {2}: middle {3:N0} ms of {4} ({5}); {6:N0} turns a second: {7}; {8:N0} million cycles" -f `
        $sender, $rtt, $timer, $t, $x.Count, $times, $rate, ($ends -join ", "), ((Middle ($x | ForEach-Object { [double]$_.cycles })) / 1e6))
} } }
foreach ($sender in "server", "client") {
    $off = $ms["20 $sender off"]; $on = $ms["20 $sender on"]
    Check "$sender sends, 20 ms: the timer halves the time at least" ($on -gt 0 -and $on -le $off / 2) ("off {0:N0} ms, on {1:N0} ms" -f $off, $on)
    $off = $ms["0 $sender off"]; $on = $ms["0 $sender on"]
    Check "$sender sends, no network: the timer costs a quarter at most" ($on -gt 0 -and $on -le $off * 1.25) ("off {0:N0} ms, on {1:N0} ms" -f $off, $on)
}
if ($fails) { exit 1 }
