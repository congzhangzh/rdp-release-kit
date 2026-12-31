# Does Windows' firewall ask or block because of the session hub's app side? On a runner that is thrown away.
#   firewall.ps1 on                 the firewall as on a person's computer: on, everything from outside blocked, it asks
#   firewall.ps1 seen <since> <dir with hub-listen.exe>    what it did to our programs since then, and to one that listens
param([string]$Do, [string]$Since, [string]$Tests)
$log = 'Microsoft-Windows-Windows Firewall With Advanced Security/Firewall'
if ($Do -eq 'on') {
    Get-NetFirewallProfile | ForEach-Object { "INFO  the firewall before, $($_.Name): $($_.Enabled)" }
    Set-NetFirewallProfile -All -Enabled True -DefaultInboundAction Block -NotifyOnListen True -AllowInboundRules True
    & wevtutil sl $log /e:true
    # the Linux machine behind WSL is another computer: it takes calls, as a Linux computer does
    try { Set-NetFirewallHyperVVMSetting -Name '{40E0AC32-46A5-438A-A0B2-2B479E8F2E90}' -DefaultInboundAction Allow -ErrorAction Stop } catch { 'INFO  no firewall setting for WSL here' }
    exit 0
}
# what the firewall wrote down: 2011 and its kin (it could not tell the user), a rule made for the program
function Seen([string]$name, [datetime]$from) {
    $events = @(Get-WinEvent -FilterHashtable @{ LogName = $log; StartTime = $from } -ErrorAction SilentlyContinue |
        Where-Object { $_.Message -like "*$name*" })
    $rules = @(Get-NetFirewallApplicationFilter -ErrorAction SilentlyContinue | Where-Object { $_.Program -like "*$name*" })
    foreach ($e in $events | Select-Object -First 3) { "INFO  ${name}: event $($e.Id): $(($e.Message -split "`n")[0].Trim())" | Out-Host }
    foreach ($r in $rules | Select-Object -First 3) {
        $rule = $r | Get-NetFirewallRule
        "INFO  ${name}: rule $($rule.Direction) $($rule.Action)" | Out-Host
    }
    $events.Count + $rules.Count
}
$bad = 0
$from = Get-Date $Since
# the comparison first: does the firewall notice a program that listens at all, here
foreach ($how in 'tcp', 'udp') {
    $copy = Join-Path $Tests "hub-listen-$how.exe"
    Copy-Item (Join-Path $Tests 'hub-listen.exe') $copy
    & $copy $how | Out-Null
    Start-Sleep 2
    $n = Seen "hub-listen-$how.exe" $from
    "INFO  comparison, a program that listens, ${how}: noticed $n times"
    if ($how -eq 'tcp') { $control = $n }
}
foreach ($name in 'freerdp-session-hub.exe', 'sdl-freerdp.exe') {
    $n = Seen $name $from
    if ($n) { "FAIL  the firewall asks about or blocks $name"; $bad++ }
    elseif ($control) { "PASS  the firewall has nothing to ask about $name" }
    else { "INFO  $name was not noticed, but neither was the comparison: this proves nothing" }
}
exit $bad
