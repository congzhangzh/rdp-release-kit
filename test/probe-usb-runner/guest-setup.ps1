# probe-usb-runner, inside the Windows VM (CI only; run once as SYSTEM by SetupComplete.cmd, which
# autounattend.xml's specialize pass copied with this file into C:\kit). What the host needs for a client's USB
# device, recorded, then set: the policy "Do not allow supported Plug and Play device
# redirection" not in force (fDisablePNPRedir=0 under its documented policy key; RemoteFX USB
# redirection follows the same setting), no sleep. Then guest-report.ps1 as a SYSTEM task that
# posts the present USB devices and the sessions to the host every 5 s
# (http://10.0.2.2:8088: QEMU's user network maps 10.0.2.2 to the runner's 127.0.0.1). Each fact
# also goes to COM1 (QEMU's serial log) and the whole run to C:\kit\setup-transcript.txt, which
# guest-disk.sh reads from the disk afterwards: probe v2's guest never posted, with no trace why.
param([string]$From = "C:\kit")
$ErrorActionPreference = "Continue"
New-Item -ItemType Directory -Force -Path C:\kit | Out-Null
Start-Transcript -Path C:\kit\setup-transcript.txt -Append | Out-Null
$sink = "http://10.0.2.2:8088"
# COM1 is QEMU's -serial file (<out>/serial.log): a line reaches the runner without the network
function Serial($text) {
    try {
        $port = New-Object System.IO.Ports.SerialPort COM1, 115200
        $port.Open()
        $port.Write("guest-setup: $text`r`n")
        $port.Close()
    } catch { Write-Host "serial: $($_.Exception.Message)" }
}
# the network may come up after the first sign-in: a post is tried $tries times, 10 s apart
function Post($path, $text, $tries = 1) {
    $bytes = [Text.Encoding]::UTF8.GetBytes($text)
    for ($i = 1; $i -le $tries; $i++) {
        try {
            Invoke-WebRequest -UseBasicParsing -Method Post -Uri "$sink/$path" -Body $bytes `
                -ContentType "text/plain; charset=utf-8" -TimeoutSec 10 | Out-Null
            Write-Host "post ${path}: sent (try $i)"
            return $true
        } catch {
            Write-Host "post ${path}: try ${i}: $($_.Exception.Message)"
            if ($i -lt $tries) { Start-Sleep -Seconds 10 }
        }
    }
    Serial "post ${path} failed $tries times"
    return $false
}
Serial "started from $From"
function RegValue($key, $name) {
    try { (Get-ItemProperty -Path $key -Name $name -ErrorAction Stop).$name } catch { "unset" }
}

$ts = "HKLM:\System\CurrentControlSet\Control\Terminal Server"
$policy = "HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services"
$os = Get-CimInstance Win32_OperatingSystem
$facts = @(
    "os: $($os.Caption) $($os.Version) build $($os.BuildNumber), $($os.OSArchitecture)"
    "net: $((Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | ForEach-Object { "$($_.InterfaceAlias)=$($_.IPAddress)" }) -join ' ')"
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

if ((Resolve-Path $From).Path.TrimEnd("\") -ne "C:\kit") {
    Copy-Item (Join-Path $From "guest-report.ps1") C:\kit\guest-report.ps1 -Force
}
$action = New-ScheduledTaskAction -Execute "powershell.exe" `
    -Argument "-NoProfile -ExecutionPolicy Bypass -File C:\kit\guest-report.ps1"
$trigger = New-ScheduledTaskTrigger -AtStartup
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries
Register-ScheduledTask -TaskName "kit-usb-report" -Action $action -Trigger $trigger -Settings $settings `
    -User "SYSTEM" -RunLevel Highest -Force | Out-Null
Start-ScheduledTask -TaskName "kit-usb-report"
$facts += "report task: $((Get-ScheduledTask -TaskName kit-usb-report).State)"
$facts | ForEach-Object { Serial $_ }
Post "ready" ($facts -join "`n") 30 | Out-Null
Stop-Transcript | Out-Null
