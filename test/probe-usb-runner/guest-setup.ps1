# probe-usb-runner, inside the Windows VM (CI only; run once by autounattend.xml's
# FirstLogonCommands, as the probe's administrator). What the host needs for a client's USB
# device, recorded, then set: the policy "Do not allow supported Plug and Play device
# redirection" not in force (fDisablePNPRedir=0 under its documented policy key; RemoteFX USB
# redirection follows the same setting), no sleep. Then guest-report.ps1 as a SYSTEM task that
# posts the present USB devices and the sessions to the host every 5 s
# (http://10.0.2.2:8088: QEMU's user network maps 10.0.2.2 to the runner's 127.0.0.1).
param([string]$From)
$ErrorActionPreference = "Continue"
$sink = "http://10.0.2.2:8088"
function Post($path, $text) {
    $bytes = [Text.Encoding]::UTF8.GetBytes($text)
    try {
        Invoke-WebRequest -UseBasicParsing -Method Post -Uri "$sink/$path" -Body $bytes `
            -ContentType "text/plain; charset=utf-8" -TimeoutSec 10 | Out-Null
    } catch { }
}
function RegValue($key, $name) {
    try { (Get-ItemProperty -Path $key -Name $name -ErrorAction Stop).$name } catch { "unset" }
}

$ts = "HKLM:\System\CurrentControlSet\Control\Terminal Server"
$policy = "HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services"
$os = Get-CimInstance Win32_OperatingSystem
$facts = @(
    "os: $($os.Caption) $($os.Version) build $($os.BuildNumber), $($os.OSArchitecture)"
    "before: fDenyTSConnections=$(RegValue $ts fDenyTSConnections) policy fDisablePNPRedir=$(RegValue $policy fDisablePNPRedir)"
)

New-Item -Path $policy -Force | Out-Null
Set-ItemProperty -Path $policy -Name fDisablePNPRedir -Type DWord -Value 0
powercfg /change standby-timeout-ac 0
powercfg /change monitor-timeout-ac 0
$facts += "after: policy fDisablePNPRedir=$(RegValue $policy fDisablePNPRedir)"
foreach ($s in "TermService", "UmRdpService") {
    $svc = Get-Service $s -ErrorAction SilentlyContinue
    $facts += "service ${s}: $(if ($svc) { $svc.Status } else { 'missing' })"
}
# the drivers a redirected device goes through on the host (TS USB hub, generic driver)
foreach ($d in "tsusbhub", "TsUsbFlt", "TsUsbGD") {
    $drv = Get-CimInstance Win32_SystemDriver -Filter "Name='$d'" -ErrorAction SilentlyContinue
    $facts += "driver ${d}: $(if ($drv) { "$($drv.State), start $($drv.StartMode)" } else { 'not installed' })"
}

New-Item -ItemType Directory -Force -Path C:\kit | Out-Null
Copy-Item (Join-Path $From "guest-report.ps1") C:\kit\guest-report.ps1 -Force
$action = New-ScheduledTaskAction -Execute "powershell.exe" `
    -Argument "-NoProfile -ExecutionPolicy Bypass -File C:\kit\guest-report.ps1"
$trigger = New-ScheduledTaskTrigger -AtStartup
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries
Register-ScheduledTask -TaskName "kit-usb-report" -Action $action -Trigger $trigger -Settings $settings `
    -User "SYSTEM" -RunLevel Highest -Force | Out-Null
Start-ScheduledTask -TaskName "kit-usb-report"
$facts += "report task: $((Get-ScheduledTask -TaskName kit-usb-report).State)"
Post "ready" ($facts -join "`n")
