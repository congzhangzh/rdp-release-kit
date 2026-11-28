# probe-usb-runner, inside the Windows VM (CI only; a SYSTEM task from guest-setup.ps1): every
# 5 s, the sessions (qwinsta) and every present device whose id or hardware id names USB, posted
# to the runner (http://10.0.2.2:8088/pnp). The probe's pass: a present device whose instance id
# names VID_1D6B&PID_0104, the client's virtual device redirected into this Windows.
$ErrorActionPreference = "Continue"
while ($true) {
    try {
        $sessions = (qwinsta 2>&1 | Out-String)
        $usb = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
            Where-Object { $_.InstanceId -match 'USB|VID_' } |
            Select-Object Status, Class, FriendlyName, InstanceId |
            Format-Table -AutoSize | Out-String -Width 400
        $text = "time: $((Get-Date).ToUniversalTime().ToString('HH:mm:ss'))`n$sessions`n$usb"
        $bytes = [Text.Encoding]::UTF8.GetBytes($text)
        Invoke-WebRequest -UseBasicParsing -Method Post -Uri "http://10.0.2.2:8088/pnp" -Body $bytes `
            -ContentType "text/plain; charset=utf-8" -TimeoutSec 5 | Out-Null
    } catch { }
    Start-Sleep -Seconds 5
}
