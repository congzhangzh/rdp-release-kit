# probe-usb-runner, inside the Windows VM (CI only; a SYSTEM task from guest-setup.ps1): every
# 5 s, the sessions (qwinsta) and every present device whose id or hardware id names USB, posted
# to the runner (http://10.0.2.2:8088/pnp). The probe's pass: a present device whose instance id
# names VID_1D6B&PID_0104, the client's virtual device redirected into this Windows.
# It also puts the probe's account (@USER@, filled in by windows-vm.sh) in Users, Administrators
# and Remote Desktop Users once Windows has made it: Shell-Setup made it but failed to add it to
# any group on this Windows (probe v5: 0x8007056b), and a sign-in over RDP needs them. Its newest
# report and its newest error also stay on the disk (C:\kit\report.txt, report-error.txt).
# Data inside Windows (probe v11; v10's vendor-specific device had no driver and moved nothing):
# once Windows' HID driver has the device (HID\VID_1D6B&PID_0104, Status OK), the "hid" line reads
# it twice through hid.dll and the HID class driver, as any Windows program would: HidD_GetInputReport
# (a GET_REPORT control transfer) and ReadFile (the interrupt IN reports). The device sends "KIT"
# (4B-49-54) and a counter, after a report ID byte 00.
$ErrorActionPreference = "Continue"
Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class KitHid {
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
    [DllImport("hid.dll", SetLastError = true)]
    static extern bool HidD_GetInputReport(SafeFileHandle device, byte[] buffer, int length);
    public static string Read(string path) {
        // GENERIC_READ | GENERIC_WRITE, shared read and write, OPEN_EXISTING, FILE_FLAG_OVERLAPPED
        SafeFileHandle handle = CreateFile(path, 0xC0000000, 3, IntPtr.Zero, 3, 0x40000000, IntPtr.Zero);
        if (handle.IsInvalid) return "open failed: error " + Marshal.GetLastWin32Error();
        byte[] report = new byte[9];
        string text = HidD_GetInputReport(handle, report, report.Length)
            ? "get " + BitConverter.ToString(report) : "get failed: error " + Marshal.GetLastWin32Error();
        using (FileStream stream = new FileStream(handle, FileAccess.Read, report.Length, true)) {
            byte[] input = new byte[9];
            IAsyncResult pending = stream.BeginRead(input, 0, input.Length, null, null);
            if (!pending.AsyncWaitHandle.WaitOne(3000)) return text + "; read: nothing in 3 s";
            int n = stream.EndRead(pending);
            return text + "; read " + BitConverter.ToString(input, 0, n);
        }
    }
}
"@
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
        # the redirected device's HID collection, read from inside Windows (its device interface path:
        # the instance id with # for \, and the HID interface class GUID)
        $hidline = "hid: no HID\VID_1D6B&PID_0104 with Status OK"
        $hid = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
            Where-Object { $_.InstanceId -like 'HID\VID_1D6B&PID_0104*' -and $_.Status -eq 'OK' } | Select-Object -First 1
        if ($hid) {
            $path = "\\?\" + $hid.InstanceId.Replace('\', '#') + "#{4d1e55b2-f16f-11cf-88cb-001111000030}"
            try { $hidline = "hid: $($hid.FriendlyName): $([KitHid]::Read($path))" } catch { $hidline = "hid: $($_.Exception.Message)" }
        }
        # OOBE's state and who holds the console (defaultuser0 while OOBE runs; windows-vm.sh waits)
        $setup = Get-ItemProperty -Path HKLM:\SYSTEM\Setup -ErrorAction SilentlyContinue
        $console = (Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).UserName
        if (-not $console) { $console = "none" }
        $state = "setup: OOBEInProgress=$($setup.OOBEInProgress) SystemSetupInProgress=$($setup.SystemSetupInProgress); console: $console"
        $text = "time: $((Get-Date).ToUniversalTime().ToString('HH:mm:ss'))`n$account`n$state`n$hidline`n$sessions`n$usb"
        Set-Content -Path C:\kit\report.txt -Value $text -Encoding UTF8  # guest-disk.sh reads it after the run
        $bytes = [Text.Encoding]::UTF8.GetBytes($text)
        Invoke-WebRequest -UseBasicParsing -Method Post -Uri "http://10.0.2.2:8088/pnp" -Body $bytes `
            -ContentType "text/plain; charset=utf-8" -TimeoutSec 5 | Out-Null
    } catch { Set-Content -Path C:\kit\report-error.txt -Value "$((Get-Date).ToUniversalTime().ToString('HH:mm:ss')) $($_.Exception.Message)" -Encoding UTF8 }
    Start-Sleep -Seconds 5
}
