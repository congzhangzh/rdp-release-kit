# probe-usb-runner, inside the Windows VM (CI only; a SYSTEM task from guest-setup.ps1): every
# 5 s, the sessions (qwinsta) and every present device whose id or hardware id names USB, posted
# to the runner (http://10.0.2.2:8088/pnp). The probe's pass: a present device whose instance id
# names VID_1D6B&PID_0104, the client's virtual device redirected into this Windows.
# It also puts the probe's account (@USER@, filled in by windows-vm.sh) in Users, Administrators
# and Remote Desktop Users once Windows has made it: Shell-Setup made it but failed to add it to
# any group on this Windows (probe v5: 0x8007056b), and a sign-in over RDP needs them. Its newest
# report and its newest error also stay on the disk (C:\kit\report.txt, report-error.txt).
$ErrorActionPreference = "Continue"
$user = '@USER@'
$groups = [ordered]@{ "S-1-5-32-545" = "Users"; "S-1-5-32-544" = "Administrators"; "S-1-5-32-555" = "Remote Desktop Users" }
while ($true) {
    try {
        $account = "account ${user}: missing"
        if (Get-LocalUser -Name $user -ErrorAction SilentlyContinue) {
            $in = @()
            foreach ($sid in $groups.Keys) {
                $members = Get-LocalGroupMember -SID $sid -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "*\$user" }
                if (-not $members) {
                    try { Add-LocalGroupMember -SID $sid -Member $user -ErrorAction Stop } catch { $in += "$($groups[$sid]) failed: $($_.Exception.Message)"; continue }
                }
                $in += $groups[$sid]
            }
            $account = "account ${user}: $($in -join ', ')"
            if ($in -match 'failed') {
                # which SID the name resolves to, beside the account's own (probe v8: the computer's name)
                try { $looked = ([Security.Principal.NTAccount]$user).Translate([Security.Principal.SecurityIdentifier]).Value } catch { $looked = $_.Exception.Message }
                $account += "`naccount lookup: $user -> $looked; the account's SID $((Get-LocalUser -Name $user).SID.Value); computer $env:COMPUTERNAME"
            }
        }
        $sessions = (qwinsta 2>&1 | Out-String)
        $usb = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
            Where-Object { $_.InstanceId -match 'USB|VID_' } |
            Select-Object Status, Class, FriendlyName, InstanceId |
            Format-Table -AutoSize | Out-String -Width 400
        # OOBE's state and who holds the console (defaultuser0 while OOBE runs; windows-vm.sh waits)
        $setup = Get-ItemProperty -Path HKLM:\SYSTEM\Setup -ErrorAction SilentlyContinue
        $console = (Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).UserName
        if (-not $console) { $console = "none" }
        $state = "setup: OOBEInProgress=$($setup.OOBEInProgress) SystemSetupInProgress=$($setup.SystemSetupInProgress); console: $console"
        $text = "time: $((Get-Date).ToUniversalTime().ToString('HH:mm:ss'))`n$account`n$state`n$sessions`n$usb"
        Set-Content -Path C:\kit\report.txt -Value $text -Encoding UTF8  # guest-disk.sh reads it after the run
        $bytes = [Text.Encoding]::UTF8.GetBytes($text)
        Invoke-WebRequest -UseBasicParsing -Method Post -Uri "http://10.0.2.2:8088/pnp" -Body $bytes `
            -ContentType "text/plain; charset=utf-8" -TimeoutSec 5 | Out-Null
    } catch { Set-Content -Path C:\kit\report-error.txt -Value "$((Get-Date).ToUniversalTime().ToString('HH:mm:ss')) $($_.Exception.Message)" -Encoding UTF8 }
    Start-Sleep -Seconds 5
}
