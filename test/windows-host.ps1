# The Windows host on a Windows runner (Windows Server 2025; GitHub runs the
# job on the console session): FreeRDP's shadow server from the kit's host
# package, reached by the kit's own Windows client and by the web client:
#
#   windows-host.ps1 <unpacked freerdp-host-* folder> <unpacked sdl3-freerdp-*-windows-x86_64 folder>
#                    <web client folder> <out dir> [<demo media folder> [<client zip>]]
#
# The demo media folder is test/demo-assets.sh's (Big Buck Bunny, the WebGL
# Aquarium): with it, the demo video also plays them, in Firefox here. With the
# client's zip too, a second video: RDP Kit Client from it, to Windows' own Remote
# Desktop on this PC (test/client-demo/windows.ps1).
#
# 1. The server started by hand, as the user: a SAM-file login (WinPR's NTLM,
#    WINPR_NATIVE_SSPI=0), a Unix socket (/ipc-socket) reached through a
#    small TCP relay here, as the client cannot dial one, and an AV2 session
#    (/gfx-av2, the client's /gfx:AV2).
# 2. freerdp-shadow-service: it runs the server as SYSTEM on the console
#    session; Windows-account logins (Windows' own SSPI); the web client logs
#    in through websockify and decodes AV1; the native client's frames are
#    AV1; Ctrl+Alt+Del posted to the client's window reaches the service (SendSAS) and
#    the server follows to the secure desktop; so it does when the screen is
#    locked (last: this job's desktop stays locked).
# Everything listens on 127.0.0.1 only. A local Windows user is made for the
# test (the machine is thrown away afterwards). It fails when a check fails.
#
# -Part: "checks" (everything but the videos) or "films" (the service, the web client on it, then the three
# videos with their own checks: sound, held keys), so that CI runs the two side by side, each on a machine of its
# own; empty: both, in one line
param([string]$HostDir, [string]$ClientDir, [string]$WebDir, [string]$Out, [string]$Media = "", [string]$ClientZip = "", [string]$H264Client = "",
      [ValidateSet("", "checks", "films")][string]$Part = "")
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$HostDir = (Resolve-Path $HostDir).Path
$ClientDir = (Resolve-Path $ClientDir).Path
$WebDir = (Resolve-Path $WebDir).Path
$Out = (Resolve-Path $Out).Path
$KitTest = $PSScriptRoot
$user = "kit"
$pass = "Shadow-7" + [guid]::NewGuid().ToString("N").Substring(0, 12)
$port = 4489
$fails = 0
function Check($name, $ok, $detail = "") {
    $word = if ($ok) { "PASS" } else { "FAIL" }
    if (-not $ok) { $script:fails++ }
    "$word  $name$(if ($detail) { "  ($detail)" })" | Tee-Object -FilePath "$Out\checks.txt" -Append
}
# Windows 11 on ARM (the ARM64 runner): the demo videos are a record there, not a check.
# Nothing uses them (the demos take the x86_64 job's), and that runner's desktop failed a
# different demo step in each of branch runs 44976734348, 44980394687 and 44982663301 (the
# Start menu, then a "Microsoft account" window in front, no recording, no sound). Every host
# check stays a check on both architectures.
$arm64 = ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") -or ($env:PROCESSOR_ARCHITEW6432 -eq "ARM64")
function DemoCheck($name, $ok, $detail = "") {
    if ($arm64 -and -not $ok) {
        "INFO  $name  (ARM64: a record, not a check$(if ($detail) { "; $detail" }))" | Tee-Object -FilePath "$Out\checks.txt" -Append
        return
    }
    Check $name $ok $detail
}
function Shot($name) {
    try {
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing
        $b = [System.Windows.Forms.SystemInformation]::VirtualScreen
        $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
        [System.Drawing.Graphics]::FromImage($bmp).CopyFromScreen($b.Left, $b.Top, 0, 0, $bmp.Size)
        $bmp.Save("$Out\$name.png")
    } catch { "screenshot ${name}: $($_.Exception.Message)" | Out-File -Append "$Out\notes.txt" }
}
# memory: free and the biggest processes, at a few points (kit run 41192237422 ran out of
# memory during the demo: ffmpeg "Cannot allocate memory", the page starved)
function Memory($when) {
    $os = Get-CimInstance Win32_OperatingSystem
    "== memory $when $(Get-Date -Format HH:mm:ss): free {0:N1} of {1:N1} GB" -f ($os.FreePhysicalMemory / 1MB), ($os.TotalVisibleMemorySize / 1MB) |
        Out-File -Append "$Out\memory.txt"
    Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 8 Name, Id, @{n = "MB"; e = { [int]($_.WorkingSet64 / 1MB) } } |
        Format-Table -AutoSize | Out-File -Append "$Out\memory.txt"
}
# Defender's view, next to the memory: since freerdp_web 20261103.1 (kit 20261103.10 and .11)
# both web demos here took about 3 times as long (489 s against 159 s), MsMpEng held 610 MB
# against 160 MB, and a "New notification" kept the front through the RDP Kit Client demo;
# the Mac and Linux demos kept their times. What Defender found, and where the CPU went
function Defender($when) {
    $lines = @("== defender $when $(Get-Date -Format HH:mm:ss)")
    try {
        $st = Get-MpComputerStatus
        $lines += "realtime: $($st.RealTimeProtectionEnabled); signatures: $($st.AntivirusSignatureVersion)"
        $lines += @(Get-MpThreatDetection | ForEach-Object {
            "detection: $($_.InitialDetectionTime) threat $($_.ThreatID) action $($_.ActionSuccess) $($_.Resources -join ', ')" })
        $lines += @(Get-MpThreat | ForEach-Object { "threat: $($_.ThreatName) ($($_.ThreatID))" })
    } catch { $lines += "Defender: $($_.Exception.Message)" }
    # the free space: the busy svchost was StorSvc (Storage Service, which runs Storage
    # Sense and the low-disk-space warnings; kit run 41746509344: 81 s of CPU)
    $lines += @(Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue |
        Where-Object { $_.Used -or $_.Free } |
        ForEach-Object { "disk: $($_.Name): {0:N1} GB free of {1:N1} GB" -f ($_.Free / 1GB), (($_.Used + $_.Free) / 1GB) })
    # a svchost is named by the services it hosts: in the slow runs one used ~140 s
    # (kit runs 41732759133, 41740460540) and none in the fast one (41740673857)
    $lines += @(Get-Process | Sort-Object CPU -Descending | Select-Object -First 6 |
        ForEach-Object {
            $svc = if ($_.Name -eq "svchost") {
                " [" + ((Get-CimInstance Win32_Service -Filter "ProcessId=$($_.Id)" -ErrorAction SilentlyContinue).Name -join ", ") + "]"
            } else { "" }
            "cpu: $($_.Name) $($_.Id) $([int]$_.CPU) s$svc" })
    $lines | Out-File -Append "$Out\memory.txt"
    $lines | ForEach-Object { "DEFENDER $_" }
}
function Listening($p) { [bool](Get-NetTCPConnection -LocalPort $p -State Listen -ErrorAction SilentlyContinue) }
function Stop($p) {
    if ($p -and -not $p.HasExited) { Stop-Process -Id $p.Id -Force }
    Start-Sleep -Seconds 2
}

# which AV2 kernels the host's libavm runs here (build/cpu-line.sh on Linux and macOS):
# IsProcessorFeaturePresent(41), PF_AVX512F_INSTRUCTIONS_AVAILABLE, says F with the OS's
# support; libavm needs DQ, CD, BW and VL too, which Windows has no flag for, so this says F only
try {
    Add-Type -Namespace Kit -Name Cpu -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(uint feature);' -ErrorAction Stop
    $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim()
    "CPU: $cpu; AVX-512 F (IsProcessorFeaturePresent 41): $(if ([Kit.Cpu]::IsProcessorFeaturePresent(41)) { 'yes' } else { 'no' }); DQ CD BW VL not checked"
} catch { "CPU: unknown ($($_.Exception.Message))" }

# The screen: the runner's is 1024 x 768, half of what the demo's browser shows (the
# shadow server shares the screen as it is; it cannot take the client's size as xrdp
# does), so 1600 x 900 first, before any server reads it. And the dialog the runner
# shows at login ("Windows created a temporary paging file ..."): closed, it would sit
# in the middle of every picture.
Add-Type -Namespace Kit -Name Screen -MemberDefinition @'
[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
public struct DEVMODE {
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
    public short dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra; public int dmFields;
    public int dmPositionX, dmPositionY, dmDisplayOrientation, dmDisplayFixedOutput;
    public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
    public short dmLogPixels; public int dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency;
    public int dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
}
[DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettings(string dev, int mode, ref DEVMODE dm);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int ChangeDisplaySettings(ref DEVMODE dm, int flags);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern System.IntPtr FindWindow(string cls, string title);
[DllImport("user32.dll")] static extern bool PostMessage(System.IntPtr w, uint msg, System.IntPtr wp, System.IntPtr lp);
public static string Size(int w, int h) {
    DEVMODE dm = new DEVMODE(); dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
    if (!EnumDisplaySettings(null, -1, ref dm)) return "the current mode is unknown";
    string was = dm.dmPelsWidth + " x " + dm.dmPelsHeight;
    dm.dmPelsWidth = w; dm.dmPelsHeight = h; dm.dmFields = 0x80000 | 0x100000;   // DM_PELSWIDTH | DM_PELSHEIGHT
    return was + " -> " + w + " x " + h + ": " + ChangeDisplaySettings(ref dm, 0);   // 0: DISP_CHANGE_SUCCESSFUL
}
public static int Close(string title) {   // WM_CLOSE to every top-level window of that title
    int n = 0;
    for (System.IntPtr h; n < 10 && (h = FindWindow(null, title)) != System.IntPtr.Zero; n++) {
        PostMessage(h, 0x10, System.IntPtr.Zero, System.IntPtr.Zero); System.Threading.Thread.Sleep(500);
    }
    return n;
}
'@
"screen: $([Kit.Screen]::Size(1600, 900))" | Tee-Object -FilePath "$Out\where.txt"
"closed $([Kit.Screen]::Close('System Properties')) System Properties dialog(s)" | Tee-Object -FilePath "$Out\where.txt" -Append

$console = (Get-Process -Id $PID).SessionId
"session of this job: $console" | Tee-Object -FilePath "$Out\where.txt" -Append
(qwinsta 2>&1) | Out-File -Append "$Out\where.txt"
Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version | Format-Table | Out-File -Append "$Out\where.txt"
# sound, for a later audio backend (a report, not a check): the audio service, the sound
# devices and the playback endpoints WASAPI loopback would capture
"== sound" | Out-File -Append "$Out\where.txt"
Get-Service Audiosrv, AudioEndpointBuilder -ErrorAction SilentlyContinue | Select-Object Name, Status, StartType |
    Format-Table | Out-File -Append "$Out\where.txt"
Get-CimInstance Win32_SoundDevice -ErrorAction SilentlyContinue | Select-Object Name, Status | Format-Table | Out-File -Append "$Out\where.txt"
Get-PnpDevice -Class AudioEndpoint -ErrorAction SilentlyContinue | Select-Object FriendlyName, Status | Format-Table |
    Out-File -Append "$Out\where.txt"
# A runner has no sound card, and no virtual one installs here unattended: Scream
# (github.com/duncanthrax/scream) waited on Windows' driver prompt with devcon (runs
# 41164824167, 41166695002) and with pnputil (run 41169262905), however its signer was
# trusted. So the shadow server's sound is checked only where there is a playback device
# (SKIP otherwise); Windows' own Remote Desktop sessions have their own (Remote Audio).
$playback = [bool](Get-PnpDevice -Class AudioEndpoint -Status OK -ErrorAction SilentlyContinue)
"playback device: $playback" | Out-File -Append "$Out\where.txt"
Set-Service Audiosrv -StartupType Automatic -ErrorAction SilentlyContinue
Start-Service Audiosrv -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3
"== sound, now" | Out-File -Append "$Out\where.txt"
Get-PnpDevice -Class AudioEndpoint -ErrorAction SilentlyContinue | Select-Object FriendlyName, Status | Format-Table |
    Out-File -Append "$Out\where.txt"
# New-LocalUser: net user asks Y/N on stdin for a password over 14 characters
try {
    New-LocalUser -Name $user -Password (ConvertTo-SecureString $pass -AsPlainText -Force) -PasswordNeverExpires | Out-Null
    Check "a local Windows user for the test" $true
} catch { Check "a local Windows user for the test" $false $_.Exception.Message }

# every FreeRDP process logs to a file of its own, at debug level
$env:WLOG_LEVEL = "DEBUG"
$env:WLOG_APPENDER = "FILE"
$env:WLOG_FILEAPPENDER_OUTPUT_FILE_PATH = $Out
function Client([string[]]$More, [string]$Log, [int]$Seconds, [switch]$Window) {
    $env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "$Log.wlog"
    $spec = @{ FilePath = "$ClientDir\sdl-freerdp.exe"; PassThru = $true
               ArgumentList = (@("/v:127.0.0.1:$port", "/u:$user", "/cert:ignore") + $More) }
    if (-not $Window) { $spec.NoNewWindow = $true }
    $p = Start-Process @spec
    if ($Seconds) { $p.WaitForExit($Seconds * 1000) | Out-Null }
    return $p
}
# the lines of a log of this run that match; none while the program has not made the file yet: Select-String ends
# the script then, whatever its -ErrorAction (seen on windows-2025, a client whose log came a moment later)
function InLog([string]$Log, [string]$Pattern) {
    if (Test-Path -LiteralPath "$Out\$Log.wlog") { Select-String -LiteralPath "$Out\$Log.wlog" -Pattern $Pattern }
}
# the client's own word, never its exit code (/auth-only has ended with 1 after SUCCESS too), and only with NLA
# (PROTOCOL_HYBRID): there the password is checked while connecting. Over TLS alone /auth-only ends before the
# server has checked any, and a wrong password "logs in" as well
function AuthWord([string]$Log) {
    $word = InLog $Log "Authentication only, exit status ([A-Z_]+)" | Select-Object -Last 1
    $nla = [bool](InLog $Log "nego_security_connect with PROTOCOL_HYBRID")
    "$(if ($word) { $word.Matches[0].Groups[1].Value } else { 'no word' })$(if (-not $nla) { ', without NLA' })"
}
function Logins([string]$Way) {
    Client @("/p:$pass", "/auth-only") "$Way-auth-good" 30 | Out-Null
    $said = AuthWord "$Way-auth-good"
    Check "${Way}: the right password logs in" ($said -eq "SUCCESS") "client: $said"
    Client @("/p:wrong-$pass", "/auth-only") "$Way-auth-bad" 30 | Out-Null
    $said = AuthWord "$Way-auth-bad"
    Check "${Way}: a wrong password does not" ($said -eq "LOGON_FAILURE") "client: $said"
}
# the frames of a session by codec, from the client's log
function Codecs([string]$Log) {
    Select-String -Path "$Out\$Log.wlog" -Pattern "Got GFX (RDPGFX_CODECID_\w+)" -ErrorAction SilentlyContinue |
        ForEach-Object { $_.Matches[0].Groups[1].Value } | Group-Object | ForEach-Object { "$($_.Name) x$($_.Count)" }
    if (Frdp2 $Log) { "RDPGFX_CAPVERSION_FRDP_2" }
}
# since FreeRDP's AV2 as merged (#13925, aa9940f24) AV2 comes under the AV1 codec ID; the
# confirmed caps version tells them apart: FRDP_2 = AV2, else AV1 (kit run 42827825178)
function Frdp2([string]$Log) {
    [bool](Select-String -Path "$Out\$Log.wlog" -Pattern "RecvCapsConfirmPdu: version: RDPGFX_CAPVERSION_FRDP_2" -Quiet -ErrorAction SilentlyContinue)
}
function GotAv2([string]$Log) {
    $c = (Codecs $Log) -join " "
    ($c -match "RDPGFX_CODECID_AV2") -or ((Frdp2 $Log) -and ($c -match "RDPGFX_CODECID_AV1"))
}
function GotAv1([string]$Log) { (-not (Frdp2 $Log)) -and (((Codecs $Log) -join " ") -match "RDPGFX_CODECID_AV1") }
# the bytes per codec of a session, from the client's TRACE line for each GFX surface command
# (rdpgfx_main.c: "RecvWireToSurface1Pdu: … codecId: <codec> … bitmapDataLength: <N>"); with
# WLOG_FILTER=com.freerdp.channels.rdpgfx.client:TRACE on that client only
function GfxBytes([string]$Log, [int]$Seconds) {
    Select-String -Path "$Out\$Log.wlog" -Pattern "RecvWireToSurface1Pdu: .* codecId: (RDPGFX_CODECID_\w+) .* bitmapDataLength: (\d+)" -ErrorAction SilentlyContinue |
        ForEach-Object { [pscustomobject]@{ Codec = $_.Matches[0].Groups[1].Value; Bytes = [long]$_.Matches[0].Groups[2].Value } } |
        Group-Object Codec | ForEach-Object {
            $sum = ($_.Group | Measure-Object Bytes -Sum).Sum
            "{0} x{1}, {2} bytes, {3:N0} bytes/s over {4} s" -f $_.Name, $_.Count, $sum, ($sum / $Seconds), $Seconds
        }
}

if ($Part -ne "films") {
# ---- 1. by hand, as the user
$sam = "$Out\SAM"
Set-Content -Path $sam -Value (& "$HostDir\winpr-hash.exe" -u $user -p $pass -f sam) -Encoding ascii
$env:WINPR_NATIVE_SSPI = "0"
$env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "server-sam.wlog"
$server = Start-Process -FilePath "$HostDir\freerdp-shadow-cli.exe" -PassThru -NoNewWindow `
    -ArgumentList "/bind-address:127.0.0.1", "/port:$port", "/sam-file:$sam", "/gfx-av1", "/gfx-av2:off"
for ($i = 0; $i -lt 30 -and -not (Listening $port) -and -not $server.HasExited; $i++) { Start-Sleep -Seconds 1 }
Check "by hand: the server listens on 127.0.0.1:$port" (Listening $port)
Logins "sam-file"
Stop $server
Remove-Item Env:\WINPR_NATIVE_SSPI

$sock = "$env:TEMP\shadow-kit.sock"
$env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "server-ipc.wlog"
$server = Start-Process -FilePath "$HostDir\freerdp-shadow-cli.exe" -PassThru -NoNewWindow `
    -ArgumentList "/ipc-socket:$sock", "/gfx-av1", "/gfx-av2:off"
for ($i = 0; $i -lt 20 -and -not (Test-Path $sock) -and -not $server.HasExited; $i++) { Start-Sleep -Seconds 1 }
Check "ipc: the server made its socket file" (Test-Path $sock)
if (Test-Path $sock) {
    $relay = Start-ThreadJob -ArgumentList $sock -ScriptBlock {
        param($path)
        $l = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 4491)
        $l.Start()
        for ($i = 0; $i -lt 3; $i++) {
            $tcp = $l.AcceptTcpClient()
            $u = [System.Net.Sockets.Socket]::new([System.Net.Sockets.AddressFamily]::Unix,
                [System.Net.Sockets.SocketType]::Stream, [System.Net.Sockets.ProtocolType]::Unspecified)
            $u.Connect([System.Net.Sockets.UnixDomainSocketEndPoint]::new($path))
            $us = [System.Net.Sockets.NetworkStream]::new($u, $true)
            $ts = $tcp.GetStream()
            [void][System.Threading.Tasks.Task]::WaitAny(@($ts.CopyToAsync($us), $us.CopyToAsync($ts)))
            $tcp.Close(); $u.Close()
        }
        $l.Stop()
    }
    Start-Sleep -Seconds 2
    $port = 4491
    Logins "ipc"
    $s = Client @("/p:$pass", "/gfx:AV1:on", "/size:1280x720") "ipc-session" 10
    Check "ipc: a session through the socket holds 10 s" (-not $s.HasExited)
    Stop $s
    $port = 4489
    Remove-Job $relay -Force -ErrorAction SilentlyContinue
}
Stop $server

# AV2 (FreeRDP#13925, libavm): the server started by hand with /gfx-av2, the
# kit's client asking for it; AV1 stays what the service offers
$env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "server-av2.wlog"
$server = Start-Process -FilePath "$HostDir\freerdp-shadow-cli.exe" -PassThru -NoNewWindow `
    -ArgumentList "/bind-address:127.0.0.1", "/port:4492", "/gfx-av1", "/gfx-av2"   # as host-README.txt says
for ($i = 0; $i -lt 30 -and -not (Listening 4492) -and -not $server.HasExited; $i++) { Start-Sleep -Seconds 1 }
Check "av2: the server listens on 127.0.0.1:4492" (Listening 4492)
$port = 4492
$s = Client @("/p:$pass", "/gfx:AV2:on", "/size:1280x720", "/sdl-stats-ipc") "av2-session" 0 -Window
Start-Sleep -Seconds 20
Shot "av2"
Check "av2: a session holds 20 s" (-not $s.HasExited)
# the client's stats IPC (/sdl-stats-ipc) on Windows: AF_UNIX through Winsock, which Wine
# lacks, so this round is its only runtime check: one JSON line from the client's socket
$ipc = Select-String -Path "$Out\av2-session.wlog" -Pattern "/sdl-stats-ipc: the statistics go to (.+)$" -ErrorAction SilentlyContinue | Select-Object -Last 1
$ipcLine = ""
if ($ipc) {
    try {
        $where = $ipc.Matches[0].Groups[1].Value.Trim()
        if ($where -like '\\.\pipe\*') {
            # a named pipe on Windows (Boss Cong's choice, FreeRDP 5c3e01960): outbound only, so In
            $pipe = [System.IO.Pipes.NamedPipeClientStream]::new(".", $where.Substring(9), [System.IO.Pipes.PipeDirection]::In)
            $pipe.Connect(5000)
            $reader = [System.IO.StreamReader]::new($pipe)
        } else {
            $sock = [System.Net.Sockets.Socket]::new([System.Net.Sockets.AddressFamily]::Unix, [System.Net.Sockets.SocketType]::Stream, [System.Net.Sockets.ProtocolType]::Unspecified)
            $sock.Connect([System.Net.Sockets.UnixDomainSocketEndPoint]::new($where))
            $reader = [System.IO.StreamReader]::new([System.Net.Sockets.NetworkStream]::new($sock, $true))
        }
        $ipcLine = $reader.ReadLine()
        $reader.Dispose()
    } catch { $ipcLine = "error: $($_.Exception.Message)" }
}
$ipcLine | Out-File "$Out\stats-ipc.json"
Check "av2: the client's stats IPC answers one JSON reading" ($ipcLine -match '"schema":"freerdp-sdl-stats"') "$(if ($ipc) { $ipc.Matches[0].Groups[1].Value.Trim() } else { 'no socket line in the log' }); $($ipcLine.Length) chars"
$codecs = Codecs "av2-session"
Check "av2: the frames came in AV2" (GotAv2 "av2-session") ($codecs -join ", ")
Stop $s

# the web client on the same AV2 server, asking for AV2 by name (Extra options /gfx:AV2: since FreeRDP
# 20261128.5 a client that names no codec prefers HEVC, then AV1): the page decodes with libavm (no
# browser decodes AV2); the server's log says which GFX version it confirmed (FRDP_2 = AV2)
$webAv2 = "$Out\web-av2"
New-Item -ItemType Directory -Force -Path $webAv2 | Out-Null
$http = Start-Process -FilePath python -PassThru -NoNewWindow -RedirectStandardOutput "$webAv2\http.log" -RedirectStandardError "$webAv2\http.err" `
    -ArgumentList "$KitTest\http-server.py", "8081", $WebDir
# websockify without its dependencies: they serve only its token plugins, and one of them
# (cryptography) has no wheel for Windows on ARM's Python, so pip failed to build it there and
# installed nothing (kit run 44976734348); numpy only speeds it up, best effort
& python -m pip install --quiet --no-deps websockify 2>&1 | Out-File "$webAv2\pip.log"
& python -m pip install --quiet numpy 2>&1 | Out-File -Append "$webAv2\pip.log"
$gw = Start-Process -FilePath python -PassThru -NoNewWindow -RedirectStandardOutput "$webAv2\websockify.log" -RedirectStandardError "$webAv2\websockify.err" `
    -ArgumentList "-m", "websockify", "127.0.0.1:3391", "127.0.0.1:4492"
for ($i = 0; $i -lt 20 -and -not ((Listening 8081) -and (Listening 3391)); $i++) { Start-Sleep -Seconds 1 }
$env:CHROME = (Get-Command chrome.exe -ErrorAction SilentlyContinue).Source
if (-not $env:CHROME) { $env:CHROME = "${env:ProgramFiles}\Google\Chrome\Application\chrome.exe" }
& node "$KitTest\wasm-session.mjs" "http://127.0.0.1:8081/index.html?extra=%2Fgfx%3AAV2" "127.0.0.1:3391" $user $pass $webAv2 2>&1 |
    Tee-Object "$webAv2\driver.log"
$about = Get-Content "$WebDir\MANIFEST" -Raw -ErrorAction SilentlyContinue
$serverLog = Get-Content "$Out\server-av2.wlog" -Raw -ErrorAction SilentlyContinue
if ($about -match "(?m)^\s+avm\s") {
    # the native session confirmed it once already: the page makes it twice
    Check "web-av2: the server confirmed AV2 for the page too (FRDP_2)" (([regex]::Matches($serverLog, "CAPS version=0x20000")).Count -ge 2)
    Check "web-av2: the page got a picture" ((Get-Content "$webAv2\page.log" -Raw -ErrorAction SilentlyContinue) -match "Remote framebuffer format")
    # frames still arrive and count when the decoder rejects each of them
    Check "web-av2: the decoder rejected no frame" (-not ((Get-Content "$webAv2\page.log" -Raw -ErrorAction SilentlyContinue) -match "Corrupt frame"))
} else {
    "web-av2: this web client has no AV2 (its MANIFEST names no avm); skipped" | Out-File -Append "$Out\notes.txt"
}
Stop $gw; Stop $http
Stop $server

# H.264 (AVC420) from Windows' own Media Foundation encoder (FreeRDP#13970, no OpenH264):
# the server started by hand, a client that decodes H.264 through Media Foundation asking
# for it (the build's test client; the kit's own Windows client has no H.264). The server
# allows AV1, AVC420 and AVC444 by default (server/shadow/cli/shadow.c) and tries AV1 first,
# and this client offers AV1 too: so AV1 and AVC444 off (run 41265999593 got AV1). The
# server's log names the encoder, the client's the frames' codec
if ($H264Client) {
    $env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "server-h264.wlog"
    $h264server = Start-Process -FilePath "$HostDir\freerdp-shadow-cli.exe" -PassThru -NoNewWindow `
        -ArgumentList "/bind-address:127.0.0.1", "/port:4493", "/gfx-av1:off", "/gfx-av2:off", "-gfx-avc444", "/gfx-avc420"
    for ($i = 0; $i -lt 30 -and -not (Listening 4493) -and -not $h264server.HasExited; $i++) { Start-Sleep -Seconds 1 }
    Check "h264: the server listens on 127.0.0.1:4493" (Listening 4493)
    $env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "h264-session.wlog"
    $env:WLOG_FILTER = "com.freerdp.channels.rdpgfx.client:TRACE"
    $h = Start-Process -FilePath $H264Client -PassThru `
        -ArgumentList "/v:127.0.0.1:4493", "/u:$user", "/p:$pass", "/cert:ignore", "/gfx:AVC420", "/size:1280x720"
    Start-Sleep -Seconds 20
    Shot "h264"
    Check "h264: a session holds 20 s" (-not $h.HasExited)
    Remove-Item Env:WLOG_FILTER -ErrorAction SilentlyContinue
    $codecs = Codecs "h264-session"
    Check "h264: the frames came in AVC420" (($codecs -join " ") -match "RDPGFX_CODECID_AVC420") ($codecs -join ", ")
    $mf = Select-String -Path "$Out\server-h264.wlog" -Pattern "MediaFoundation H264 encoder: .*" -ErrorAction SilentlyContinue | Select-Object -First 1
    Check "h264: the server encodes with Media Foundation" ($null -ne $mf) $(if ($mf) { $mf.Matches[0].Value } else { "no encoder line" })
    Stop $h
    Stop $h264server
    # AVC444, what Windows' own client asks for: not yet a check, only noted (and avc444.png
    # kept), so a release does not wait on it. Its picture was blocky in the deeper levels until
    # FreeRDP 20261101.5 (AVC444v2 from a changed region put its chroma in the wrong columns)
    $env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "server-avc444.wlog"
    $h444server = Start-Process -FilePath "$HostDir\freerdp-shadow-cli.exe" -PassThru -NoNewWindow `
        -ArgumentList "/bind-address:127.0.0.1", "/port:4494", "/gfx-av1:off", "/gfx-av2:off"
    for ($i = 0; $i -lt 30 -and -not (Listening 4494) -and -not $h444server.HasExited; $i++) { Start-Sleep -Seconds 1 }
    $env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "avc444-session.wlog"
    $env:WLOG_FILTER = "com.freerdp.channels.rdpgfx.client:TRACE"
    $h4 = Start-Process -FilePath $H264Client -PassThru `
        -ArgumentList "/v:127.0.0.1:4494", "/u:$user", "/p:$pass", "/cert:ignore", "/gfx:AVC444", "/size:1280x720"
    Start-Sleep -Seconds 20
    Shot "avc444"
    Remove-Item Env:WLOG_FILTER -ErrorAction SilentlyContinue
    $c444 = (Codecs "avc444-session") -join ", "
    # bytes per codec, a record (no check): AVC420 and AVC444 of this FreeRDP, to compare releases
    foreach ($b in @(GfxBytes "h264-session" 20)) { "INFO  h264 bytes: $b" | Tee-Object -Append "$Out\notes.txt" }
    foreach ($b in @(GfxBytes "avc444-session" 20)) { "INFO  avc444 bytes: $b" | Tee-Object -Append "$Out\notes.txt" }
    $note = "avc444 (not a check yet): session $(if ($h4.HasExited) { "ended, exit $($h4.ExitCode)" } else { 'held 20 s' }); frames: $(if ($c444) { $c444 } else { 'none' })"
    Write-Output "INFO  $note"
    $note | Out-File -Append "$Out\notes.txt"
    Stop $h4
    Stop $h444server
} else {
    Write-Output "SKIP  h264: no H.264 test client given"
}
$port = 4489

# HEVC from the host's software encoder (Kvazaar) in its four modes, decoded by the kit's own
# Windows client: the server started by hand per mode (/gfx-hevc:<chroma>, and
# /codec:hevc:bit-depth:8 for 8), the client asking HEVC only. Media Foundation declines 10-bit
# and 4:4:4, FFmpeg decodes them; 4:2:0 8-bit may be Media Foundation's where Windows has an HEVC
# decoder (Windows 11 on ARM). Every frame in the mode's codec, none in another.
foreach ($m in @(@{ Chroma = "i420"; Depth = 8 }, @{ Chroma = "i420"; Depth = 10 },
                 @{ Chroma = "i444"; Depth = 8 }, @{ Chroma = "i444"; Depth = 10 })) {
    $name = "hevc-$($m.Chroma)-$($m.Depth)"
    $codec = if ($m.Chroma -eq "i444") { "RDPGFX_CODECID_HEVC444" } else { "RDPGFX_CODECID_HEVC420" }
    $mode = if ($m.Chroma -eq "i444") { " 4:4:4" } else { "" }
    $tag = if ($m.Depth -eq 10) { " 10-bit" } else { "" }
    $serverArgs = @("/bind-address:127.0.0.1", "/port:4495", "/gfx-hevc:$($m.Chroma)")
    if ($m.Depth -eq 8) { $serverArgs += "/codec:hevc:bit-depth:8" }
    $env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "server-$name.wlog"
    $hs = Start-Process -FilePath "$HostDir\freerdp-shadow-cli.exe" -PassThru -NoNewWindow -ArgumentList $serverArgs
    for ($i = 0; $i -lt 30 -and -not (Listening 4495) -and -not $hs.HasExited; $i++) { Start-Sleep -Seconds 1 }
    Check "${name}: the server listens on 127.0.0.1:4495" (Listening 4495)
    $port = 4495
    $env:WLOG_FILTER = "com.freerdp.channels.rdpgfx.client:TRACE"
    $c = Client @("/p:$pass", "/gfx:AV2:off,AV1:off,HEVC:$($m.Chroma)", "/size:1280x720") $name
    Start-Sleep -Seconds 20
    Shot $name
    Remove-Item Env:WLOG_FILTER -ErrorAction SilentlyContinue
    $port = 4489
    Check "${name}: a session holds 20 s" (-not $c.HasExited)
    $codecs = @(Codecs $name)
    Check "${name}: the frames came in $codec" (($codecs -join " ") -match $codec) ($codecs -join ", ")
    $other = @($codecs | Where-Object { $_ -notmatch "^$codec " })
    Check "${name}: no frame in another codec (negotiated HEVC stays HEVC)" ($other.Count -eq 0) ($other -join ", ")
    $dec = Select-String -Path "$Out\$name.wlog" -Pattern "HEVC$mode$tag decoder: (libavcodec|MediaFoundation|D3D11VA( \(.*\))?) \(\w+\)" -ErrorAction SilentlyContinue | Select-Object -First 1
    Check "${name}: the client decodes HEVC$mode$tag" ($null -ne $dec) $(if ($dec) { $dec.Matches[0].Value } else { "no decoder line" })
    $enc = Select-String -Path "$Out\server-$name.wlog" -SimpleMatch -Pattern "HEVC$mode $($m.Depth)-bit encoder: Kvazaar (software)" -ErrorAction SilentlyContinue | Select-Object -First 1
    Check "${name}: the server encodes HEVC$mode $($m.Depth)-bit with Kvazaar" ($null -ne $enc)
    foreach ($b in @(GfxBytes $name 20)) { "INFO  $name bytes: $b" | Tee-Object -Append "$Out\notes.txt" }
    Stop $c
    Stop $hs
}

# AV1 4:2:0 (AV1 profile 0): the server started by hand with /gfx-av1, the client asking for
# 4:2:0 (/gfx:AV1:i420: FRDP_1 with AV1_I444_DISABLED). The server confirms 4:4:4 off and
# encodes I420, which its encoder's own numbers name ("AV1 WxH I420: N frames in ...", every
# 5 s while frames come; every other AV1 session here is 4:4:4): a console clock changes the
# screen meanwhile
$env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "server-i420.wlog"
$i420server = Start-Process -FilePath "$HostDir\freerdp-shadow-cli.exe" -PassThru -NoNewWindow `
    -ArgumentList "/bind-address:127.0.0.1", "/port:4495", "/gfx-av1", "/gfx-av2:off"
for ($i = 0; $i -lt 30 -and -not (Listening 4495) -and -not $i420server.HasExited; $i++) { Start-Sleep -Seconds 1 }
Check "av1-i420: the server listens on 127.0.0.1:4495" (Listening 4495)
$port = 4495
$clock = Start-Process powershell -PassThru -ArgumentList "-NoProfile", "-Command", "while (`$true) { Get-Date -Format 'HH:mm:ss.fff'; Start-Sleep -Milliseconds 50 }"
$s = Client @("/p:$pass", "/gfx:AV2:off,AV1:i420", "/size:1280x720") "av1-i420-session" 0 -Window
Start-Sleep -Seconds 20
Check "av1-i420: a session holds 20 s" (-not $s.HasExited)
Check "av1-i420: the frames came in AV1" (GotAv1 "av1-i420-session") ((Codecs "av1-i420-session") -join ", ")
Check "av1-i420: the server confirms 4:4:4 off (AV1_I444_DISABLED)" ([bool](Select-String -Path "$Out\av1-i420-session.wlog" `
    -Pattern "RecvCapsConfirmPdu: version: RDPGFX_CAPVERSION_FRDP_1 .*AV1_I444_DISABLED" -Quiet -ErrorAction SilentlyContinue))
Stop $s
Stop $clock
Stop $i420server
# the server's own choice, at the caps confirm: the encoder takes I420 from this flag
# (shadow_client.c, AV1_I444_DISABLED in the confirmed caps)
Check "av1-i420: the server selects 4:4:4 off (its log: selected GFX caps FRDP_1 ... AV1_I444_DISABLED)" `
    ([bool](Select-String -Path "$Out\server-i420.wlog" -Pattern "selected GFX caps RDPGFX_CAPVERSION_FRDP_1 .*AV1_I444_DISABLED" -Quiet -ErrorAction SilentlyContinue))
Check "started by a person: copy and paste isn't limited to text" ((Test-Path "$Out\server-i420.wlog") -and
    -not (Select-String -Path "$Out\server-i420.wlog" -SimpleMatch -Pattern "copy and paste: text only" -Quiet))
# and its encoder's numbers, printed once frames have come for 5 s: the ARM64 runner captures a
# few frames in a burst (11 in 20 s, branch run 44982663301), so there it is a record
$i420 = Select-String -Path "$Out\server-i420.wlog" -Pattern "AV1 [0-9]+x[0-9]+ I420: [0-9]+ frames in [^,]*" -ErrorAction SilentlyContinue |
    Select-Object -Last 1
$frames = ((Codecs "av1-i420-session") -join ", ")
if ($i420 -or -not $arm64) {
    Check "av1-i420: the server encodes AV1 4:2:0 (its log: AV1 WxH I420)" ([bool]$i420) "$(if ($i420) { $i420.Matches[0].Value } else { "no I420 line; $frames" })"
} else {
    "INFO  av1-i420: no I420 numbers from the encoder (ARM64: a record, not a check; $frames)" | Tee-Object -FilePath "$Out\checks.txt" -Append
}
$port = 4489

# RDP's UDP for real (MS-RDPEMT's reliable tunnel, built with OpenSSL): a server of its own with
# /multitransport on 4496 (the service below has none, as its install line in README), the kit's
# client asking for UDP. The server proposes the tunnel on the TCP connection's own address and
# port, the client accepts, Soft-Sync moves the dynamic channels (the picture) onto it, and frames
# keep coming while a console clock changes the screen. A build without UDP (WIN_TLS=libressl in
# build-windows-client.sh) is said and skipped: the client's /buildconfig has no WITH_RDPEUDP=ON
$env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "buildconfig.wlog"
$buildconfig = (& "$ClientDir\sdl-freerdp.exe" /buildconfig 2>$null) -join " "
if (($buildconfig -split "\s+") -notcontains "WITH_RDPEUDP=ON") {
    "SKIP  udp-on: the client is built without UDP (/buildconfig: no WITH_RDPEUDP=ON)" | Tee-Object -FilePath "$Out\checks.txt" -Append
} else {
    $env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "server-udp.wlog"
    $udpserver = Start-Process -FilePath "$HostDir\freerdp-shadow-cli.exe" -PassThru -NoNewWindow `
        -ArgumentList "/bind-address:127.0.0.1", "/port:4496", "/gfx-av1", "/gfx-av2:off", "-gfx-avc444", "/multitransport"
    for ($i = 0; $i -lt 30 -and -not (Listening 4496) -and -not $udpserver.HasExited; $i++) { Start-Sleep -Seconds 1 }
    Check "udp-on: the server with /multitransport listens on 127.0.0.1:4496" (Listening 4496)
    $port = 4496
    $clock = Start-Process powershell -PassThru -ArgumentList "-NoProfile", "-Command", "while (`$true) { Get-Date -Format 'HH:mm:ss.fff'; Start-Sleep -Milliseconds 50 }"
    $s = Client @("/p:$pass", "/gfx:AV2:off", "/multitransport:udp", "/size:1280x720") "udp-session" 0 -Window
    function GfxFrames { @(Select-String -Path "$Out\udp-session.wlog" -Pattern "Got GFX RDPGFX_CODECID_" -ErrorAction SilentlyContinue).Count }
    Start-Sleep -Seconds 12
    $udp = @(Get-NetUDPEndpoint -LocalPort 4496 -OwningProcess $udpserver.Id -ErrorAction SilentlyContinue)
    $n1 = GfxFrames
    Start-Sleep -Seconds 10
    $n2 = GfxFrames
    $held = -not $s.HasExited
    Stop $s
    Stop $clock
    $log = [string](Get-Content "$Out\server-udp.wlog" -Raw -ErrorAction SilentlyContinue)
    Check "udp-on: the server proposes a reliable UDP tunnel and the client accepts it" `
        (($log -match "proposing a reliable UDP tunnel") -and ($log -match "client accepted the reliable UDP tunnel"))
    $sync = [regex]::Matches($log, "Soft-Sync Request: (\d+) dynamic channel") | Select-Object -Last 1
    Check "udp-on: Soft-Sync moves the dynamic channels onto the tunnel, the client writes on it" `
        ($sync -and [int]$sync.Groups[1].Value -ge 1 -and ($log -match "Soft-Sync Response: the client writes on the reliable UDP tunnel")) `
        "$(if ($sync) { $sync.Value } else { 'no Soft-Sync Request' })"
    Check "udp-on: the server's UDP socket is on the connection's own address (127.0.0.1:4496)" `
        ([bool]($udp | Where-Object { $_.LocalAddress -eq "127.0.0.1" })) (($udp | ForEach-Object { "$($_.LocalAddress):$($_.LocalPort)" }) -join " ")
    Check "udp-on: the session holds 22 s" $held
    # the ARM64 runner captures a few frames in a burst (av1-i420 above): there a record
    $flow = ($n2 -ge 20) -and (($n2 - $n1) -gt 5)
    $frames = "$n1 then $n2; $((Codecs 'udp-session') -join ', ')"
    if ($flow -or -not $arm64) {
        Check "udp-on: at least 20 frames, and more than 5 in the last 10 s (the picture on UDP)" $flow $frames
    } else {
        "INFO  udp-on: fewer frames than 20, or 5 in the last 10 s (ARM64: a record, not a check; $frames)" | Tee-Object -FilePath "$Out\checks.txt" -Append
    }
    Check "udp-on: the server still runs" (-not $udpserver.HasExited)
    Stop $udpserver
    $port = 4489
}

# RDP over QUIC, the same port's UDP (/quic; opt-in as on Linux): the kit's client with QUIC only
# (/transport:quic, no TCP to fall back to), so a session that holds is a session on QUIC. Then a
# browser straight to the server over WebTransport, no gateway (test/host-webtransport.py)
$env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "server-quic.wlog"
$quicserver = Start-Process -FilePath "$HostDir\freerdp-shadow-cli.exe" -PassThru -NoNewWindow `
    -ArgumentList "/bind-address:127.0.0.1", "/port:4498", "/gfx-av1", "/gfx-av2:off", "-gfx-avc444", "/quic"
for ($i = 0; $i -lt 30 -and -not (Listening 4498) -and -not $quicserver.HasExited; $i++) { Start-Sleep -Seconds 1 }
Check "quic: the server with /quic listens on 127.0.0.1:4498" (Listening 4498)
$quic = @(Get-NetUDPEndpoint -LocalPort 4498 -OwningProcess $quicserver.Id -ErrorAction SilentlyContinue)
Check "quic: its UDP socket is on the TCP port's own address (127.0.0.1:4498)" `
    ([bool]($quic | Where-Object { $_.LocalAddress -eq "127.0.0.1" })) (($quic | ForEach-Object { "$($_.LocalAddress):$($_.LocalPort)" }) -join " ")
$port = 4498
$clock = Start-Process powershell -PassThru -ArgumentList "-NoProfile", "-Command", "while (`$true) { Get-Date -Format 'HH:mm:ss.fff'; Start-Sleep -Milliseconds 50 }"
$s = Client @("/p:$pass", "/gfx:AV2:off", "/transport:quic", "/size:1280x720") "quic-session" 0 -Window
Start-Sleep -Seconds 20
$held = -not $s.HasExited
Stop $s
Stop $clock
$n = @(InLog "quic-session" "Got GFX RDPGFX_CODECID_").Count
Check "quic: a client with QUIC only holds its session 20 s" $held
Check "quic: and gets the picture over it" ($n -ge 1) "$n frames; $((Codecs 'quic-session') -join ', ')"
Check "quic: the server still runs" (-not $quicserver.HasExited)
Stop $quicserver
# how fast the server sends: its own measurement at a session's start (shadow_autodetect.c), QUIC here
# beside the TCP sessions above. A record, not a check: Windows' waits end on a clock tick of up to
# 15.6 ms, which would show here as a QUIC burst far slower than TCP's
foreach ($way in @("QUIC", "TCP")) {
    $from = if ($way -eq "QUIC") { "$Out\server-quic.wlog" } else { "$Out\server-*.wlog" }
    $sent = @(Get-ChildItem $from -ErrorAction SilentlyContinue | Where-Object { ($way -eq "QUIC") -or ($_.Name -ne "server-quic.wlog") } |
        Select-String -Pattern "bandwidth \d+ kbit/s.*" -ErrorAction SilentlyContinue | ForEach-Object { $_.Matches[0].Value } | Select-Object -First 5)
    "INFO  sending speed over ${way}: $(if ($sent) { $sent -join '; ' } else { 'not measured' })" | Tee-Object -FilePath "$Out\checks.txt" -Append
}
$port = 4489
New-Item -ItemType Directory -Force "$Out\webtransport" | Out-Null
$appender = $env:WLOG_APPENDER
$env:WLOG_APPENDER = "CONSOLE"
& python "$PSScriptRoot\host-webtransport.py" "$HostDir\freerdp-shadow-cli.exe" "$Out\webtransport" 4499 2>&1 | ForEach-Object {
    $line = "$_"
    if ($line -match "^(PASS|FAIL)  (webtransport: [^(]*?)(  \((.*)\))?$") { Check $Matches[2] ($Matches[1] -eq "PASS") $Matches[4] } else { $line }
}
$env:WLOG_APPENDER = $appender
}   # -Part films

# ---- 2. the service
$port = 4490
$logs = "$Out\service"
& "$HostDir\freerdp-shadow-service.exe" install --log $logs --allow-sas -- `
    /bind-address:127.0.0.1 /port:$port /gfx-av1 /gfx-av2:off -gfx-avc444 /quic /quic-web:http://localhost:8082 /log-level:DEBUG 2>&1 | Tee-Object "$Out\install.txt"
Check "service: install" ($LASTEXITCODE -eq 0) "exit $LASTEXITCODE"
$svc = Get-Service FreeRDPShadow -ErrorAction SilentlyContinue
Check "service: running" ($svc -and $svc.Status -eq "Running") "$($svc.Status)"
for ($i = 0; $i -lt 30 -and -not (Listening $port); $i++) { Start-Sleep -Seconds 1 }
Check "service: the server listens on 127.0.0.1:$port" (Listening $port)
$cli = Get-CimInstance Win32_Process -Filter "Name='freerdp-shadow-cli.exe'" | Select-Object -First 1
$owner = if ($cli) { $cli | Invoke-CimMethod -MethodName GetOwner } else { $null }
Check "service: the server runs on the console session ($console)" ($cli -and $cli.SessionId -eq $console) "session $($cli.SessionId)"
Check "service: the server runs as SYSTEM" ($owner -and $owner.User -eq "SYSTEM") "$($owner.Domain)\$($owner.User)"
function ServerLog { (Get-ChildItem "$logs\shadow-*.log" -ErrorAction SilentlyContinue | Get-Content) -join "`n" }
# Until <seconds> { condition }: wait for the condition itself, not a fixed sleep (the ARM64
# runner is slower: in kit run 45182560896 the server's line came after an 8 s sleep had ended)
function Until([int]$seconds, [scriptblock]$cond) {
    $end = (Get-Date).AddSeconds($seconds)
    while ((Get-Date) -lt $end) { if (& $cond) { return $true }; Start-Sleep -Milliseconds 500 }
    return [bool](& $cond)
}
# the service's server copies text only (it says so once, at its start); one a person started copies files too
[void](Until 15 { (ServerLog) -match "copy and paste: text only, no files" })
Check "service: copy and paste is text only" ((ServerLog) -match "copy and paste: text only, no files, because the server runs as a service")
Logins "windows-account"

# this job's console desktop is what the server shares (and what the demo
# shows): every window down first
(New-Object -ComObject Shell.Application).MinimizeAll()
Start-Sleep -Seconds 2

# the web client: the page from a plain static server (as GitHub Pages, no
# COOP/COEP), websockify as its gateway, headless Chrome as the user
$web = "$Out\web"
New-Item -ItemType Directory -Force -Path $web | Out-Null
$http = Start-Process -FilePath python -PassThru -NoNewWindow -RedirectStandardOutput "$web\http.log" -RedirectStandardError "$web\http.err" `
    -ArgumentList "$KitTest\http-server.py", "8080", $WebDir
& python -m pip install --quiet --no-deps websockify 2>&1 | Out-File "$web\pip.log"
& python -m pip install --quiet numpy 2>&1 | Out-File -Append "$web\pip.log"
$gw = Start-Process -FilePath python -PassThru -NoNewWindow -RedirectStandardOutput "$web\websockify.log" -RedirectStandardError "$web\websockify.err" `
    -ArgumentList "-m", "websockify", "127.0.0.1:3390", "127.0.0.1:$port"
# the demos' page, from a server that sends COOP/COEP itself (test/coi-http.py): isolated at
# once, with no service-worker reload to wait for
$coi = Start-Process -FilePath python -PassThru -NoNewWindow -RedirectStandardOutput "$web\coi-http.log" -RedirectStandardError "$web\coi-http.err" `
    -ArgumentList "$KitTest\coi-http.py", "8082", $WebDir
for ($i = 0; $i -lt 20 -and -not ((Listening 8080) -and (Listening 3390) -and (Listening 8082)); $i++) { Start-Sleep -Seconds 1 }
Check "web: the page and websockify are up" ((Listening 8080) -and (Listening 3390))
$env:CHROME = (Get-Command chrome.exe -ErrorAction SilentlyContinue).Source
if (-not $env:CHROME) { $env:CHROME = "${env:ProgramFiles}\Google\Chrome\Application\chrome.exe" }
& node "$KitTest\wasm-session.mjs" "http://127.0.0.1:8080/index.html" "127.0.0.1:3390" $user $pass $web 2>&1 |
    Tee-Object "$web\driver.log"
$driver = Get-Content "$web\driver.log" -Raw -ErrorAction SilentlyContinue
$pageLog = Get-Content "$web\page.log" -Raw -ErrorAction SilentlyContinue
$av1 = if ($driver -match "av1 decoders configured: (.+)") { $Matches[1].Trim() } else { "no word" }
# since freerdp_web 20261104.3 the page's log masks the user like the password
Check "web: the page started the client with a user" ($pageLog -match " /u:($user|\*\*\*) ")
Check "web: the page decodes AV1 (a WebCodecs decoder configured)" ($av1 -match "profile \d") $av1
Check "web: the decoder rejected no frame" (-not ($pageLog -match "Corrupt frame"))

# the same login with no gateway: the browser opens the web client from a ready link and goes straight to the
# service's server over WebTransport, as a Windows user, not as the account the service runs as; the page is one
# of its /quic-web pages. The certificate hashes are in SYSTEM's profile (administrators only)
$hashes = Get-ChildItem "$env:WINDIR\System32\config\systemprofile\AppData\Roaming" -Recurse -Filter hashes.json -ErrorAction SilentlyContinue |
    Select-Object -First 1
Check "webtransport session: the service's server has its certificate hashes" ([bool]$hashes) "$($hashes.FullName)"
if ($hashes) {
    & node "$KitTest\webtransport-session.mjs" "http://localhost:8082/index.html" "127.0.0.1:$port" $hashes.FullName $user $pass "$Out\webtransport-session" 2>&1 | ForEach-Object {
        $line = "$_"
        if ($line -match "^(PASS|FAIL)  (webtransport session: [^(]*?)(  \((.*)\))?$") { Check $Matches[2] ($Matches[1] -eq "PASS") $Matches[4] } else { $line }
    }
}

if ($Part -ne "checks") {
# a demo video of the same: the web client on this Windows host
# (wasm-demo.mjs, SERVER=windows), finished as the site's other videos are
# (test/record-demos.sh: 720p, H.264 CRF 28, AAC 96 kbit/s, a poster from 70 %)
$demo = "$Out\demo"
New-Item -ItemType Directory -Force -Path $demo | Out-Null
# its web video and WebGL, as test/demo/webdemo does on the Linux servers: the same page
# (media.html) and Firefox settings (user.js), served from this PC's 127.0.0.1:8000 and
# opened by "webdemo" typed into Win+R's Run box (a .cmd in the Windows folder, where
# Run finds it)
$site = $null
$firefox = "${env:ProgramFiles}\Mozilla Firefox\firefox.exe"
if ($Media -and (Test-Path "$Media\bunny.webm") -and (Test-Path $firefox)) {
    $wd = "$env:PUBLIC\webdemo"
    New-Item -ItemType Directory -Force -Path "$wd\site", "$wd\firefox" | Out-Null
    Copy-Item "$KitTest\demo\media.html" "$wd\site\index.html"
    Copy-Item "$Media\bunny.webm" "$wd\site\"
    Copy-Item -Recurse -Force "$Media\webgl" "$wd\site\"
    Copy-Item "$KitTest\demo\user.js" "$wd\firefox\"
    # and the same as enterprise policy, which also holds the messages a pref misses (the
    # "pin Firefox to your taskbar" prompt that kept the front in kit 20261103.10 to
    # 20261104.4): on a CI runner only, never in another machine's Firefox install
    if ($env:GITHUB_ACTIONS -eq "true") {
        $dist = Join-Path (Split-Path $firefox) "distribution"
        New-Item -ItemType Directory -Force -Path $dist | Out-Null
        Set-Content -Encoding utf8 -Path "$dist\policies.json" -Value (@{ policies = @{
            UserMessaging = @{ SkipOnboarding = $true; MoreFromMozilla = $false; FeatureRecommendations = $false
                ExtensionRecommendations = $false; UrlbarInterventions = $false; FirefoxLabs = $false; Locked = $true }
            DontCheckDefaultBrowser = $true; DisableDefaultBrowserAgent = $true
            OverrideFirstRunPage = ""; OverridePostUpdatePage = "" } } | ConvertTo-Json -Depth 4)
        "Firefox policies: $dist\policies.json"
    }
    # a profile per user (the RDP Kit Client demo's user runs it too, in a session of its own)
    Set-Content -Encoding ascii -Path "$env:SystemRoot\webdemo.cmd" -Value @(
        "@if not exist `"%LOCALAPPDATA%\webdemo-firefox`" mkdir `"%LOCALAPPDATA%\webdemo-firefox`" && copy `"$wd\firefox\user.js`" `"%LOCALAPPDATA%\webdemo-firefox\`" > nul",
        "@start `"`" `"$firefox`" -no-remote -profile `"%LOCALAPPDATA%\webdemo-firefox`" -width 1500 -height 820 http://127.0.0.1:8000/?video-only")
    $site = Start-Process -FilePath python -PassThru -NoNewWindow -RedirectStandardOutput "$demo\webdemo-http.log" `
        -RedirectStandardError "$demo\webdemo-http.err" -ArgumentList "$KitTest\http-server.py", "8000", "$wd\site"
    for ($i = 0; $i -lt 10 -and -not (Listening 8000); $i++) { Start-Sleep -Seconds 1 }
}
DemoCheck "demo: webdemo ready (the media page on 127.0.0.1:8000, Firefox)" ($site -and (Listening 8000)) `
    "$(if (-not $Media) { 'no media folder' } elseif (-not (Test-Path $firefox)) { 'no Firefox' })"
[Kit.Screen]::Close("System Properties") | Out-Null
(New-Object -ComObject Shell.Application).MinimizeAll()
if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue)) {
    # the recorder: a static FFmpeg 8.1 from GitHub's servers (BtbN/FFmpeg-Builds), checked against
    # its release's checksums.sha256, as build/ci-ffmpeg.sh on Linux; choco had none for ARM64
    # (kit run 45196232844: "the term 'ffmpeg' is not recognized"). A CI tool only (GPL):
    # build/check-no-ffmpeg.sh keeps it out of every release asset
    $ffArch = if ($arm64) { "winarm64" } else { "win64" }
    $ffName = "ffmpeg-n8.1-latest-$ffArch-gpl-8.1.zip"
    $ffBase = "https://github.com/BtbN/FFmpeg-Builds/releases/download/latest"
    $ffDir = "$env:RUNNER_TEMP\ci-ffmpeg"
    try {
        New-Item -ItemType Directory -Force $ffDir | Out-Null
        Invoke-WebRequest "$ffBase/$ffName" -OutFile "$ffDir\$ffName" -MaximumRetryCount 5 -RetryIntervalSec 10
        # to a file, then read as text: .Content of an application/octet-stream reply is bytes,
        # and a match on those found nothing (kit run 45319837589: "does not match")
        Invoke-WebRequest "$ffBase/checksums.sha256" -OutFile "$ffDir\checksums.sha256" -MaximumRetryCount 5 -RetryIntervalSec 10
        $sums = Get-Content "$ffDir\checksums.sha256" -Raw
        $want = ([regex]::Match($sums, "(?m)^([0-9a-f]{64})\s+$([regex]::Escape($ffName))\s*$")).Groups[1].Value
        $got = (Get-FileHash "$ffDir\$ffName" -Algorithm SHA256).Hash.ToLower()
        if (-not $want -or $want -ne $got) { throw "$ffName does not match the release's checksums.sha256" }
        Expand-Archive "$ffDir\$ffName" $ffDir -Force
        $ffBin = (Get-ChildItem $ffDir -Recurse -Filter ffmpeg.exe | Select-Object -First 1).DirectoryName
        $env:PATH = "$ffBin;$env:PATH"
        "ffmpeg: $(& ffmpeg -hide_banner -version | Select-Object -First 1)" | Tee-Object -FilePath "$demo\ffmpeg.log"
    } catch {
        "ffmpeg: none, the demos have no recorder: $($_.Exception.Message)" | Tee-Object -FilePath "$demo\ffmpeg.log"
    }
}
# loud: a demo without its recorder is a failed demo, named, never a silent pass
DemoCheck "demo: the recorder (ffmpeg) is there" ([bool](Get-Command ffmpeg -ErrorAction SilentlyContinue)) (Get-Content "$demo\ffmpeg.log" -Raw -ErrorAction SilentlyContinue)
Memory "before the host demo"
# StorSvc (the Storage Service) off for the demos: in the slow rounds it burned the CPU
# (81 to 147 s), and the shadow server, dwm and the browser slowed with it (host demo
# 479 to 922 s against ~175; kit runs 41732759133, 41740460540, 41746509344); stopped and
# disabled first, the same test took 182.5 s (41751477744). A CI runner has no use for
# it; on any other machine the test leaves the system's services alone
if ($env:GITHUB_ACTIONS -eq "true") {
    try {
        Set-Service StorSvc -StartupType Disabled
        Stop-Service StorSvc -Force -ErrorAction Stop
        "StorSvc: $((Get-Service StorSvc).Status), $((Get-Service StorSvc).StartType)"
    } catch { "StorSvc: not stopped: $($_.Exception.Message)" }
}
Defender "before the host demo"
$env:SERVER = "windows"
$env:DEMO_SOUND = if ($playback) { "1" } else { "" }   # the captions claim sound only with a device
& node "$KitTest\wasm-demo.mjs" "http://127.0.0.1:8082/index.html" "127.0.0.1:3390" $user $pass $demo "$demo\raw.mp4" 2>&1 |
    Tee-Object "$demo\driver.log"
Remove-Item Env:\SERVER
Memory "after the host demo"
Defender "after the host demo"
if (Test-Path "$demo\raw.mp4") {
    $len = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 "$demo\raw.mp4")
    & ffmpeg -v error -y -i "$demo\raw.mp4" -vf "scale=1280:720:flags=lanczos,format=yuv420p" -c:v libx264 -crf 28 `
        -preset slow -c:a aac -b:a 96k -movflags +faststart "$Out\windows-host.mp4"
    & ffmpeg -v error -y -ss ("{0:F1}" -f ($len * 0.7)) -i "$demo\raw.mp4" -frames:v 1 `
        -vf "scale=1280:720:flags=lanczos" -q:v 4 "$Out\windows-host.jpg"
}
# the demo leaves Notepad and Firefox open on this same desktop: close them, and any
# menu, before the native client needs the focus
Stop-Process -Name notepad, firefox -Force -ErrorAction SilentlyContinue
Add-Type -Namespace Kit -Name Esc -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, System.UIntPtr extra);'
[Kit.Esc]::keybd_event(0x1B, 0x01, 0, [UIntPtr]::Zero); [Kit.Esc]::keybd_event(0x1B, 0x01, 2, [UIntPtr]::Zero)
(New-Object -ComObject Shell.Application).MinimizeAll()
DemoCheck "demo: a video of the web client on this host" ((Test-Path "$Out\windows-host.mp4") -and (Test-Path "$Out\windows-host.jpg")) `
    "$(if (Test-Path "$Out\windows-host.mp4") { '{0:N1} MB' -f ((Get-Item "$Out\windows-host.mp4").Length / 1MB) })"
# the shadow server's sound: what this PC plays (WASAPI loopback), when it has a playback device,
# sent over rdpsnd; the video's last 30 s show the web video, so they must be heard, as
# record-demos.sh requires of the Linux demos (above -50 dB; silence is about -91)
$hostPeak = $null
if (Test-Path "$demo\raw.mp4") {
    $vd = (& ffmpeg -hide_banner -sseof -30 -i "$demo\raw.mp4" -map 0:a -af volumedetect -f null - 2>&1) -join "`n"
    if ($vd -match "max_volume: (-?[0-9.]+) dB") { $hostPeak = [double]$Matches[1] }
}
$capture = ([regex]::Matches((ServerLog), "audio: [^\r\n]*") | ForEach-Object Value | Select-Object -Unique) -join " | "
if ($playback) {
    Check "sound: the shadow server captures what this PC plays" ((ServerLog) -match "audio: capturing what the default render endpoint plays") $capture
    Check "sound: the web client hears the Windows PC (rdpsnd)" ($null -ne $hostPeak -and $hostPeak -gt -50) `
        "peak $(if ($null -ne $hostPeak) { "$hostPeak dB" } else { 'none' })"
} else {
    "SKIP  sound: no playback device on this runner to capture; the server says: $capture" |
        Tee-Object -FilePath "$Out\checks.txt" -Append
}

}   # -Part checks

# Windows' own Remote Desktop on this PC, for the next two videos (FreeRDP Web, then
# RDP Kit Client, each in a session of its own for the test user at 127.0.0.2): allowed for
# the user, its sound (the session's Remote Audio needs the audio service, started
# above), and the user's profile made now, so no video shows Windows' first sign-in
Set-ItemProperty "HKLM:\System\CurrentControlSet\Control\Terminal Server" fDenyTSConnections 0
Add-LocalGroupMember -Group "Remote Desktop Users" -Member $user -ErrorAction SilentlyContinue
$cred = New-Object PSCredential $user, (ConvertTo-SecureString $pass -AsPlainText -Force)
Start-Process cmd -Credential $cred -LoadUserProfile -ArgumentList "/c", "exit" -Wait -WindowStyle Hidden
Check "rdp: Windows' own Remote Desktop listens on 3389, the user's profile is made" ((Listening 3389) -and (Test-Path "C:\Users\$user"))
# which TLS Windows' own server takes from our client (run 41166695002: "tlsv1 alert
# internal error" from Windows in the browser): a login each way, a report. The default, TLS 1.3
# with Windows' own server, is also a check: Schannel ends a TLS 1.3 connection whose ClientHello
# has no psk_key_exchange_modes with an internal_error alert, which the kit's LibreSSL needed
# build/patches/libressl/0001-tls13-send-psk-kex-modes.patch against (OpenSSL always sends it);
# a TLS library or a FreeRDP that loses it fails here, not in a user's first login
foreach ($tls in @(), @("/tls:enforce:1.2"), @("/tls:enforce:1.3")) {
    $name = if ($tls) { $tls[0] -replace "[/:]", "-" } else { "default" }
    $env:WLOG_FILEAPPENDER_OUTPUT_FILE_NAME = "rdp-auth$name.wlog"
    $r = Start-Process -FilePath "$ClientDir\sdl-freerdp.exe" -PassThru -NoNewWindow `
        -ArgumentList (@("/v:127.0.0.2:3389", "/u:$user", "/p:$pass", "/cert:ignore", "/auth-only") + $tls)
    $r.WaitForExit(30000) | Out-Null
    $said = Select-String -Path "$Out\rdp-auth$name.wlog" -Pattern "Authentication only, exit status (\w+)|alert [a-z ]+" -ErrorAction SilentlyContinue |
        Select-Object -Last 1 | ForEach-Object { $_.Matches[0].Value }
    "rdp: TLS $name -> $(if ($said) { $said } else { "exit $($r.ExitCode)" })" | Tee-Object -FilePath "$Out\where.txt" -Append
    if ($name -eq "default") {
        Check "rdp: our client logs in to Windows' own Remote Desktop with its default TLS (1.3)" `
            ($said -eq "Authentication only, exit status SUCCESS") "$(if ($said) { $said } else { "no word, exit $($r.ExitCode)" })"
    }
}
# where Windows' SChannel gave up on TLS 1.3 (freerdp-59's ask): its System log's events,
# e.g. 36888 "fatal alert 80, internal error state N" (a report)
Get-WinEvent -FilterHashtable @{ LogName = "System"; ProviderName = "Schannel" } -MaxEvents 20 -ErrorAction SilentlyContinue |
    Format-List TimeCreated, Id, Message | Out-File "$Out\schannel-events.txt"
function SignOut {   # the test user's Remote Desktop session, and what it left running
    Get-Process notepad, firefox -IncludeUserName -ErrorAction SilentlyContinue | Where-Object { $_.UserName -like "*\$user" } |
        Stop-Process -Force -ErrorAction SilentlyContinue
    (quser 2>$null) -match "^\s*>?$user\s" | ForEach-Object {
        $id = ($_ -split "\s+" | Where-Object { $_ -match "^\d+$" })[0]; if ($id) { logoff $id } }
    Start-Sleep -Seconds 3
}

# the second video: FreeRDP Web to Windows' own Remote Desktop, through a websockify of
# its own (127.0.0.1:3391 to 127.0.0.2:3389); its sound comes through the session
if ($site) {
    $rdemo = "$Out\demo-rdp"
    New-Item -ItemType Directory -Force -Path $rdemo | Out-Null
    $rgw = Start-Process -FilePath python -PassThru -NoNewWindow -RedirectStandardOutput "$rdemo\websockify.log" `
        -RedirectStandardError "$rdemo\websockify.err" -ArgumentList "-m", "websockify", "127.0.0.1:3391", "127.0.0.2:3389"
    for ($i = 0; $i -lt 20 -and -not (Listening 3391); $i++) { Start-Sleep -Seconds 1 }
    Memory "before the Windows Remote Desktop demo"
    Defender "before the Windows Remote Desktop demo"
    $env:SERVER = "windows-rdp"
    & node "$KitTest\wasm-demo.mjs" "http://127.0.0.1:8082/index.html" "127.0.0.1:3391" $user $pass $rdemo "$rdemo\raw.mp4" 2>&1 |
        Tee-Object "$rdemo\driver.log"
    Remove-Item Env:\SERVER
    $peak = "none"
    if (Test-Path "$rdemo\raw.mp4") {
        $len = [double](& ffprobe -v error -show_entries format=duration -of csv=p=0 "$rdemo\raw.mp4")
        & ffmpeg -v error -y -i "$rdemo\raw.mp4" -vf "scale=1280:720:flags=lanczos,format=yuv420p" -c:v libx264 -crf 28 `
            -preset slow -c:a aac -b:a 96k -movflags +faststart "$Out\windows-rdp.mp4"
        & ffmpeg -v error -y -ss ("{0:F1}" -f ($len * 0.7)) -i "$rdemo\raw.mp4" -frames:v 1 `
            -vf "scale=1280:720:flags=lanczos" -q:v 4 "$Out\windows-rdp.jpg"
        # the last 30 s show the web video: its sound, as record-demos.sh measures it
        $vd = (& ffmpeg -hide_banner -sseof -30 -i "$rdemo\raw.mp4" -map 0:a -af volumedetect -f null - 2>&1) -join "`n"
        if ($vd -match "max_volume: (-?[0-9.]+) dB") { $peak = "$($Matches[1]) dB" }
    }
    Stop $rgw
    SignOut
    # a session, not only a file: the page got the desktop (as wasm-session.sh asks of the
    # Linux logins), else the video shows a failed connection (run 41176456545)
    $rx = try { (Get-Content "$rdemo\canvas.json" -Raw | ConvertFrom-Json).rx } catch { 0 }
    DemoCheck "demo: FreeRDP Web to Windows' own Remote Desktop, a session and its video" `
        ((Test-Path "$Out\windows-rdp.mp4") -and (Test-Path "$Out\windows-rdp.jpg") -and $rx -gt 300000) `
        "$(if (Test-Path "$Out\windows-rdp.mp4") { '{0:N1} MB' -f ((Get-Item "$Out\windows-rdp.mp4").Length / 1MB) }); $rx bytes in; sound peak $peak"
    (New-Object -ComObject Shell.Application).MinimizeAll()
}

# the third video: RDP Kit Client from the client's zip, to Windows' own Remote Desktop here
if ($ClientZip -and $site) {
    Defender "before the RDP Kit Client demo"
    # a failure there is its own check below, not the end of this test (run 41196854812)
    try { & "$KitTest\client-demo\windows.ps1" $ClientZip $user $pass $Out 2>&1 | Tee-Object "$Out\tk-demo.log" }
    catch { "the RDP Kit Client demo stopped: $($_.Exception.Message)" | Tee-Object -FilePath "$Out\tk-demo.log" -Append }
    $sound = (Get-Content "$Out\tk-demo\winrec.log" -Raw -ErrorAction SilentlyContinue) -replace "\s+", " "
    # both visits done (connect, Notepad, webdemo, disconnect; the saved connection again)
    $tkDone = (Get-Content "$Out\tk-demo\run.log" -Raw -ErrorAction SilentlyContinue) -match "done: True"
    $tkLog = Get-Content "$Out\tk-demo\run.log" -Raw -ErrorAction SilentlyContinue
    if (-not $tkDone -and $tkLog -match "not in front" -and $tkLog -match "unpacked: -1 files") {
        # nothing typed reached PowerShell: the test could not focus its window (a toast kept
        # the front), so rdp-kit-client was never started; the harness, not the product
        # a FAIL, not a SKIP: a SKIP hid for three rounds that this demo never ran (kit rounds
        # 44632298183, 44652675950, 44678408172), the PowerShell 7.6.10 Expand-Archive break among it
        DemoCheck "demo: RDP Kit Client to Windows' own Remote Desktop: PowerShell in front for the test" $false "a toast or another window kept the front"
    } else {
        DemoCheck "demo: RDP Kit Client to Windows' own Remote Desktop, both visits and a video" `
            ($tkDone -and (Test-Path "$Out\freerdp-tk-windows.mp4") -and (Test-Path "$Out\freerdp-tk-windows.jpg")) `
            "$(if (Test-Path "$Out\freerdp-tk-windows.mp4") { '{0:N1} MB' -f ((Get-Item "$Out\freerdp-tk-windows.mp4").Length / 1MB) }); $sound"
    }
    # the web demos before it pressed Win+R and Win+D on this console through the shadow
    # server, and their clients then left: none of their keys may still be held here
    # (FreeRDP#13958 lets go of a leaving client's keys; wininput.py release logs them)
    $held = [regex]::Match((Get-Content "$Out\tk-demo\run.log" -Raw -ErrorAction SilentlyContinue), "held: ([^\r\n]*)").Groups[1].Value
    if (-not $held) {
        # no "held:" line: the RDP Kit Client demo stopped before it let go of the keys, so nothing
        # was measured (kit run 45196232844, ARM64: "the term 'ffmpeg' is not recognized"); that is
        # the demo's failure, a record on ARM64 like the demo itself, not a held key
        DemoCheck "keys: none still held after the web clients left (FreeRDP#13958)" $false "not measured: the RDP Kit Client demo stopped before releasing the keys (tk-demo.log)"
    } else {
        Check "keys: none still held after the web clients left (FreeRDP#13958)" ($held -eq "none") "held: $held"
    }
    SignOut
    (New-Object -ComObject Shell.Application).MinimizeAll()
}
Stop $site
Stop $gw; Stop $http

if ($Part -ne "films") {
# the native client: an AV1 session, Ctrl+Alt+Del, the lock screen
$session = Client @("/p:$pass", "/gfx:AV1:on", "/size:1280x720", "/sound") "session" 0 -Window
Start-Sleep -Seconds 15
Shot "desktop"
Check "native: an AV1 session holds 15 s" (-not $session.HasExited)
$codecs = Codecs "session"
Check "native: the frames came in AV1" (GotAv1 "session") ($codecs -join ", ")
# its sound channel (a report: the desktop plays nothing now, so no samples need come)
"native rdpsnd: " + ((Select-String -Path "$Out\session.wlog" -Pattern "rdpsnd" -ErrorAction SilentlyContinue |
    Select-Object -First 12 | ForEach-Object { $_.Line }) -join " | ") | Out-File -Append "$Out\notes.txt"

# Ctrl+Alt+Del typed into the client's window: three ordinary keys there, which the client
# sends to the server. Posted to that window (PostMessage), not typed (keybd_event): a typed key
# goes to the window in front, which the test cannot choose (on windows-2025 the desktop,
# 'Program Manager', kept the front in most rounds whatever the test tried: kit run 45599655633,
# 3 of 4 attempts). SDL3 takes a posted WM_KEYDOWN as it takes a typed one: the scan code from
# lParam, Ctrl and Alt in its own modifier state, no check of the focus (SDL_windowsevents.c,
# WM_KEYDOWN; SDL_keyboard.c); and the client sends the server every key event SDL gives it
# (sdl_input.cpp, handleEvent). A posted key also never passes this console's input, so the
# server's own injection of the keys comes back into the client only if the client is in front
# (the echo loop of kit run 41549326887: 85,630 key events)
Add-Type -Namespace Kit -Name Keys -MemberDefinition @'
[DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(System.IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(System.IntPtr h, out uint pid);
[DllImport("user32.dll")] public static extern bool PostMessage(System.IntPtr h, uint msg, System.IntPtr w, System.IntPtr l);
[DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, System.UIntPtr extra);
'@
# one key posted, as Windows posts a typed one: WM_KEYDOWN (0x0100) or WM_KEYUP (0x0101); lParam =
# repeat count 1, the scan code in bits 16-23, bit 24 for an extended key (Delete), bits 30-31 on
# a release. WM_KEYDOWN for Alt too, not WM_SYSKEYDOWN: SDL reads both alike, and a WM_SYSKEYUP of
# Alt would open the window's menu
function PostKey($hwnd, [int]$vk, [int]$scan, [bool]$extended, [bool]$up) {
    [long]$l = 1 -bor ([long]$scan -shl 16)
    if ($extended) { $l = $l -bor 0x01000000 }
    if ($up) { $l = $l -bor 0xC0000000L }
    $msg = if ($up) { 0x0101 } else { 0x0100 }
    [Kit.Keys]::PostMessage($hwnd, $msg, [IntPtr]$vk, [IntPtr]$l)
}
# the window at the front and its process, as a record
function FrontWindow {
    $h = [Kit.Keys]::GetForegroundWindow(); $t = New-Object System.Text.StringBuilder 256
    [void][Kit.Keys]::GetWindowText($h, $t, 256)
    $id = [uint32]0; [void][Kit.Keys]::GetWindowThreadProcessId($h, [ref]$id)
    "'$($t.ToString())' ($((Get-Process -Id $id -ErrorAction SilentlyContinue).ProcessName) $id)"
}
# Delete presses the server took (its input log at DEBUG: Delete is an extended key, a key down
# with flags=0x0100; Ctrl and Alt are 0x0000, but so are other key events, so only Delete tells
# that the posted keys arrived)
function DeleteDowns { ([regex]::Matches((ServerLog), "shadow_input_keyboard_event\]: \[use\] flags=0x0100")).Count }
$session.Refresh()
$hwnd = $session.MainWindowHandle
if ($hwnd -eq [IntPtr]::Zero) {
    Check "Ctrl+Alt+Del: the client has a window to type into" $false
} else {
    $deletes = DeleteDowns
    # all the server's key events, to see a loop (a record)
    function KeyEvents { ([regex]::Matches((ServerLog), "shadow_input_keyboard_event\]: ")).Count }
    $keysBefore = KeyEvents
    # Ctrl, Alt, then Delete: the server takes the secure attention sequence only if Delete comes
    # while Ctrl and Alt are down (in run 41549326887 Delete came first and was typed). The six
    # messages queue in order on the client's thread, so they reach the server in order
    function PostSas {
        Start-Sleep -Seconds 1
        $posted = (PostKey $hwnd 0x11 0x1D $false $false) -and (PostKey $hwnd 0x12 0x38 $false $false) -and
            (PostKey $hwnd 0x2E 0x53 $true $false) -and (PostKey $hwnd 0x2E 0x53 $true $true) -and
            (PostKey $hwnd 0x12 0x38 $false $true) -and (PostKey $hwnd 0x11 0x1D $false $true)
        "Ctrl+Alt+Del: posted to the client's window: $posted; the front: $(FrontWindow)" | Out-File -Append "$Out\notes.txt"
        [void](Until 30 { (ServerLog) -match "asked freerdp-shadow-service for the secure attention sequence" })
    }
    PostSas
    $tries = 1
    if (-not ((ServerLog) -match "asked freerdp-shadow-service for the secure attention sequence")) {
        # once more: a fault in the product fails twice, a race in the test doesn't
        PostSas; $tries = 2
    }
    "Ctrl+Alt+Del: $tries tries; the server's key events: $keysBefore before, $(KeyEvents) after" | Out-File -Append "$Out\notes.txt"
    # the service and Winlogon answer after the server asked: wait for their lines too
    [void](Until 30 { ((Get-Content "$logs\service.log" -Raw -ErrorAction SilentlyContinue) -match "secure attention sequence sent") -and ((ServerLog) -match "follows the input desktop from \w+ to Winlogon") })
    $svcLog = Get-Content "$logs\service.log" -Raw -ErrorAction SilentlyContinue
    # three steps, so a failure says where: the keys reached the server, the server asked the
    # service, the service sent it (SendSAS returns nothing: "sent" is as far as it can tell)
    Check "Ctrl+Alt+Del: the keys reached the server" ((DeleteDowns) -gt $deletes) "$((DeleteDowns) - $deletes) Delete presses"
    Check "Ctrl+Alt+Del: the server asked the service" ((ServerLog) -match "asked freerdp-shadow-service for the secure attention sequence") "$tries tries"
    Check "Ctrl+Alt+Del: the service sent the secure attention sequence" ($svcLog -match "secure attention sequence sent")
    Check "Ctrl+Alt+Del: the server followed to Winlogon" ((ServerLog) -match "follows the input desktop from \w+ to Winlogon")
    Check "Ctrl+Alt+Del: the session holds" (-not $session.HasExited)
    Shot "after-sas"
    [Kit.Keys]::keybd_event(0x1B, 0x01, 0, [UIntPtr]::Zero)   # Esc: leave the Ctrl+Alt+Del screen
    [Kit.Keys]::keybd_event(0x1B, 0x01, 2, [UIntPtr]::Zero)
    Start-Sleep -Seconds 5
}

$before = ([regex]::Matches((ServerLog), "to Winlogon")).Count
& rundll32.exe user32.dll,LockWorkStation
Start-Sleep -Seconds 10
Check "locked: the server followed to Winlogon" (([regex]::Matches((ServerLog), "to Winlogon")).Count -gt $before)
Check "locked: the session holds" (-not $session.HasExited)
Stop $session

# the service's stop: it asks its server to end (win_stop.h), so a client on QUIC, which has no
# connection the system closes for it, is told at once instead of waiting for its own timeout (30 s)
$s = Client @("/p:$pass", "/gfx:AV2:off", "/transport:quic", "-auto-reconnect", "/size:1024x768") "service-stop" 0 -Window
$seen = Until 40 { [bool](InLog "service-stop" "Got GFX RDPGFX_CODECID_") }
Check "service stop: a QUIC client is connected to the service's server" ($seen -and -not $s.HasExited)
$t = Get-Date
Stop-Service FreeRDPShadow -ErrorAction SilentlyContinue
$took = ((Get-Date) - $t).TotalSeconds
# the client's log says when it was told: its process stays after that, its "connection lost" window waits for a click
$told = Until 10 { [bool](InLog "service-stop" "the connection ended: QUIC: the server closed the connection") }
$after = ((Get-Date) - $t).TotalSeconds
Check "service stop: the service stopped" ((Get-Service FreeRDPShadow -ErrorAction SilentlyContinue).Status -eq "Stopped") ("{0:N1} s" -f $took)
$said = Get-Content "$logs\service.log" -Raw -ErrorAction SilentlyContinue
Check "service stop: its server ended as asked, not by force" (($said -match "ended as asked") -and -not ($said -match "by force"))
Check "service stop: the QUIC client was told (within 10 s, its own timeout is 30 s)" ($seen -and $told) `
    ("{0:N1} s after the stop; {1}" -f $after, (InLog "service-stop" "the connection ended: .*" | ForEach-Object { $_.Matches[0].Value } | Select-Object -First 1))
Stop $s
# and a server that no longer answers (every thread of it suspended): ended by force after 5 s, so the stop
# always ends and no server is left behind
Add-Type -Namespace Kit -Name Hang -MemberDefinition '[DllImport("ntdll.dll")] public static extern int NtSuspendProcess(IntPtr process);' -ErrorAction SilentlyContinue
Start-Service FreeRDPShadow -ErrorAction SilentlyContinue
$up = Until 30 { Listening $port }
$cli = Get-Process freerdp-shadow-cli -ErrorAction SilentlyContinue | Select-Object -First 1
$hung = if ($cli) { [Kit.Hang]::NtSuspendProcess($cli.Handle) } else { "no server" }
$t = Get-Date
Stop-Service FreeRDPShadow -ErrorAction SilentlyContinue
$took = ((Get-Date) - $t).TotalSeconds
$left = @(Get-Process freerdp-shadow-cli -ErrorAction SilentlyContinue).Count
Check "service stop: a server that hangs is ended by force after 5 s, none is left" `
    ($up -and $hung -eq 0 -and $left -eq 0 -and $took -ge 4 -and $took -lt 15 -and
     (Get-Service FreeRDPShadow -ErrorAction SilentlyContinue).Status -eq "Stopped" -and
     (Get-Content "$logs\service.log" -Raw -ErrorAction SilentlyContinue) -match "did not end as asked: by force") ("{0:N1} s; suspend {1}; {2} left" -f $took, $hung, $left)
}   # -Part films

& "$HostDir\freerdp-shadow-service.exe" uninstall 2>&1 | Tee-Object -Append "$Out\install.txt"
Remove-LocalUser -Name $user -ErrorAction SilentlyContinue
# the AV1 encoder's own numbers (FreeRDP's shadow server logs them every 5 s per client:
# frames, fps, encode ms avg/max, kbit/s), from every server log of this run, as a record
Get-ChildItem $Out -Recurse -Include *.wlog, *.log -ErrorAction SilentlyContinue |
    Select-String -Pattern "AV1 [0-9]+x[0-9]+ (I420|I444): [0-9]+ frames in .*" |
    ForEach-Object { "$($_.Filename): $($_.Matches[0].Value)" } | Tee-Object "$Out\av1-stats.txt"
Get-Content "$Out\checks.txt"
if ($fails) { exit 1 }
