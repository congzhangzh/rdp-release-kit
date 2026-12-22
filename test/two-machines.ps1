# The ready link between two machines, on a Windows CI runner (thrown away afterwards; never on a machine of yours):
#
#   test/two-machines.ps1 -Wheels <folder with rdp-kit-server's win_amd64 wheel> -Rootfs <Ubuntu's WSL rootfs.tar.gz> -Out <folder>
#                         [-Client <the kit's Linux client, .tar.xz>] [-Before <an older freerdp-shadow-cli.exe>]
#
# The other machine is WSL2: a virtual machine with a kernel, a network stack and an address of its own, so what it
# sends passes a network and Windows' firewall (test/windows-host.ps1's browser is on the server's own machine).
# rdp-kit-server is installed as a user does it, on the address WSL2 sees; before --open-firewall nothing gets in;
# after it Chrome in WSL2 opens the link install printed, on the public web page, logs in and gets the picture;
# once more after `restart`. The server's own log must name the other machine's address.
#
# With -Client also how fast the server sends over QUIC when an answer takes 20 ms, as from another town: the
# client in WSL2 pastes text the Windows clipboard holds; with -Before the same with that server's program.
param([string]$Wheels, [string]$Rootfs, [string]$Out, [string]$Client = "", [string]$Before = "")
$ErrorActionPreference = "Continue"
$env:PYTHONUTF8 = "1"; $env:WSL_UTF8 = "1"
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path $Out).Path
$fails = 0
function Say([string]$Line) { $Line | Tee-Object -FilePath "$Out\checks.txt" -Append | Out-Host }
function Check([string]$Name, [bool]$Ok, [string]$Detail = "") {
    Say "$(if ($Ok) { 'PASS' } else { 'FAIL' })  two machines: $Name$(if ($Detail) { "  ($Detail)" })"
    if (-not $Ok) { $script:fails++ }
}
# a Windows path as WSL2 has it
function Inside([string]$Path) { "/mnt/" + $Path.Substring(0, 1).ToLower() + ($Path.Substring(2) -replace '\\', '/') }
# wsl.exe with a time limit of its own (its set-up can hang): the exit code, 124 when the time was up; what it said is in <Log>.log
function Wsl([int]$Seconds, [string]$Log, [string[]]$More) {
    $p = Start-Process wsl.exe -ArgumentList $More -PassThru -NoNewWindow -RedirectStandardOutput "$Out\$Log.log" -RedirectStandardError "$Out\$Log.err"
    $null = $p.Handle
    if (-not $p.WaitForExit($Seconds * 1000)) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue; return 124 }
    $p.WaitForExit()
    return $p.ExitCode
}
function Said([string]$Log) { "$(Get-Content "$Out\$Log.log", "$Out\$Log.err" -ErrorAction SilentlyContinue | Select-Object -Last 2)" }

# the other machine
"[wsl2]`nnetworkingMode=nat`nmemory=6GB`n" | Out-File -Encoding ascii "$env:USERPROFILE\.wslconfig"
[void](Wsl 60 "wsl-version" @("--version"))
Say "INFO  WSL: $((Get-Content "$Out\wsl-version.log" -ErrorAction SilentlyContinue) -join '; ')"
New-Item -ItemType Directory -Force C:\kit-wsl | Out-Null
$rc = Wsl 300 "wsl-import" @("--import", "kit", "C:\kit-wsl", (Resolve-Path $Rootfs).Path, "--version", "2")
$up = if ($rc -eq 0) { Wsl 120 "wsl-uname" @("-d", "kit", "-u", "root", "--exec", "uname", "-r") } else { $rc }
Check "WSL2 runs on this machine" ($up -eq 0) "exit $up; $(Said $(if ($rc -eq 0) { 'wsl-uname' } else { 'wsl-import' }))"
if ($up -ne 0) { exit 1 }
# it and its network stay up while something runs in it
$awake = Start-Process wsl.exe -PassThru -WindowStyle Hidden -ArgumentList "-d", "kit", "-u", "root", "--exec", "sleep", "3600"
$tools = "$Out\tools"
New-Item -ItemType Directory -Force "$tools\demo-groups" | Out-Null
foreach ($f in "two-machines-browser.sh", "webtransport-session.mjs", "demo-groups\cdp.mjs") {
    [IO.File]::WriteAllText("$tools\$f", ([IO.File]::ReadAllText("$PSScriptRoot\$f") -replace "`r", ""))  # git on Windows wrote CRLF
}
$sh = @("-d", "kit", "-u", "root", "--exec", "bash", (Inside "$tools\two-machines-browser.sh"))
$rc = Wsl 480 "prepare" ($sh + "prepare")
Check "the other machine has a browser" ($rc -eq 0) "exit $rc; $(Said 'prepare')"
if ($rc -ne 0) { exit 1 }
$there = if ((Get-Content "$Out\prepare.log" -Raw) -match "addresses (\d+\.\d+\.\d+\.\d+)") { $Matches[1] } else { "?" }
$net = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceAlias -like "vEthernet (WSL*" } | Select-Object -First 1
$ip = $net.IPAddress
Check "the two machines have a network of their own" ([bool]$ip -and $there -ne "?" -and $there -ne $ip) "Windows $ip, the other $there"
if (-not $ip) { exit 1 }

# how long a wait of 1 ms takes here (test/clock-tick.ps1): QUIC's sender waits that long between two bursts. A
# record; a session on one machine doesn't show it, the answers wake the sender early
foreach ($l in @(powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\clock-tick.ps1" 2>&1)) { Say "INFO  $l" }

# this machine: the firewall on, as on anyone's Windows; the server as a user installs it
Say "INFO  the firewall was: $((Get-NetFirewallProfile | ForEach-Object { "$($_.Name) $($_.Enabled)" }) -join ', ')"
Set-NetFirewallProfile -All -Enabled True
$user = "kit"
$pass = "Shadow-7" + -join ((1..12) | ForEach-Object { '{0:x}' -f (Get-Random -Maximum 16) })
New-LocalUser -Name $user -Password (ConvertTo-SecureString $pass -AsPlainText -Force) -PasswordNeverExpires | Out-Null
uv venv "$Out\venv" 2>&1 | Out-File "$Out\pip.log"
uv pip install --python "$Out\venv" --no-index --find-links $Wheels rdp-kit-server 2>&1 | Out-File -Append "$Out\pip.log"
$tool = "$Out\venv\Scripts\rdp-kit-server.exe"
function Reach { (Wsl 30 "reach" ($sh + @("reach", $ip, "3388"))) -eq 0 }
& $tool install --bind $ip --enable-quic 2>&1 | Tee-Object "$Out\install.log"
Check "install --bind $ip --enable-quic" ($LASTEXITCODE -eq 0) "exit $LASTEXITCODE"
Check "the firewall not opened: the other machine can't connect" (-not (Reach))
& $tool install --bind $ip --enable-quic --open-firewall 2>&1 | Tee-Object "$Out\install-open.log"
Check "install with --open-firewall" ($LASTEXITCODE -eq 0) "exit $LASTEXITCODE"
$link = (Select-String -LiteralPath "$Out\install-open.log" -Pattern "https://\S+#wt=\S+" | Select-Object -First 1).Matches.Value
Check "install printed a ready link" ([bool]$link) (($link -split "&hashes=")[0])
if (-not $link) { exit 1 }
# the rule is for private and domain networks; Windows may count WSL2's as public, or give it no category at all
$kind = (Get-NetConnectionProfile -InterfaceAlias $net.InterfaceAlias -ErrorAction SilentlyContinue).NetworkCategory
Say "INFO  Windows counts this network as: $(if ($kind) { $kind } else { 'none (no connection profile)' })"
if ("$kind" -eq "Public") { Set-NetConnectionProfile -InterfaceAlias $net.InterfaceAlias -NetworkCategory Private }  # what install says to do
$open = Reach
if (-not $open) {
    Say "INFO  the server's own rule does not cover this network: the test adds one for this interface alone"
    foreach ($proto in "TCP", "UDP") {
        New-NetFirewallRule -DisplayName "two-machines $proto" -Direction Inbound -Action Allow -Protocol $proto -LocalPort 3388 `
            -InterfaceAlias $net.InterfaceAlias -Profile Any | Out-Null
    }
    $open = Reach
}
Check "the firewall opened: the other machine connects" $open

function Visit([string]$When) {
    $dir = "$Out\visit-$($When -replace ' ', '-')"
    New-Item -ItemType Directory -Force $dir | Out-Null
    foreach ($x in @("link", $link), @("user", $user), @("pass", $pass)) { [IO.File]::WriteAllText("$dir\$($x[0]).txt", $x[1]) }
    $rc = Wsl 300 "visit-$($When -replace ' ', '-')" ($sh + @("visit", (Inside $dir)))
    Remove-Item "$dir\pass.txt"
    $lines = @(Get-Content "$Out\visit-$($When -replace ' ', '-').log" -ErrorAction SilentlyContinue)
    foreach ($l in $lines) {
        if ($l -match "^(PASS|FAIL)  webtransport session: ([^(]*?)(  \((.*)\))?$") { Check "${When}: $($Matches[2])" ($Matches[1] -eq "PASS") $Matches[4] } else { Say $l }
    }
    Check "${When}: the visit ended well" ($rc -eq 0 -and ($lines -match "^PASS").Count -ge 6) "exit $rc; $($(if ($rc) { Said "visit-$($When -replace ' ', '-')" }))"
}
Visit "first visit"
& $tool restart 2>&1 | Tee-Object "$Out\restart.log"
Check "restart" ($LASTEXITCODE -eq 0) "exit $LASTEXITCODE"
Visit "after a restart"

$logs = "$env:ProgramData\rdp-kit-server\logs"
$from = @(Get-ChildItem $logs -Filter *.log -Recurse -ErrorAction SilentlyContinue | Select-String -Pattern "QUIC connection \(a browser, WebTransport\).* from (\d+\.\d+\.\d+\.\d+) port" |
          ForEach-Object { $_.Matches[0].Groups[1].Value })
Check "the server's log: both visits came from the other machine" ($from.Count -ge 2 -and -not ($from | Where-Object { $_ -ne $there })) "$($from -join ', ')"

# how fast it sends, the middle of three. The goal is half of what a Linux server reaches with 8 MiB and 20 ms: 184
# Mbit/s on a simulated network (2026-12-22); with Windows' clock tick in its waits the same code reached 4
$goal = 92
if ($Client) {
    Copy-Item $Client "$tools\client.tar.xz"
    $rc = Wsl 240 "client" ($sh + @("client", (Inside "$tools\client.tar.xz")))
    Check "speed: the other machine has the kit's client and a network of 20 ms" ($rc -eq 0) "exit $rc; $(Said 'client')"
    $letters = [char[]]"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_"
    $random = [Random]::new(7)
    # what the client pasted of <chars> characters: Mbit/s, or -1 when not all of it came
    function Paste([string]$Name, [int]$Chars) {
        Set-Clipboard -Value ([string]::new([char[]]@(for ($i = 0; $i -lt 65536; $i++) { $letters[$random.Next(64)] })) * ($Chars / 65536))
        $dir = "$Out\speed"
        New-Item -ItemType Directory -Force $dir | Out-Null
        foreach ($x in @("user", $user), @("pass", $pass)) { [IO.File]::WriteAllText("$dir\$($x[0]).txt", $x[1]) }
        [void](Wsl 120 "speed-$Name" ($sh + @("copy", (Inside $dir), $ip, $Name)))
        Remove-Item "$dir\pass.txt"
        $said = "$(Get-Content "$Out\speed-$Name.log" -ErrorAction SilentlyContinue | Select-Object -Last 1)"
        Say "INFO  speed, ${Name}: $said"
        if ($said -match "^copied (\d+) characters in \d+ ms: (\d+) Mbit/s" -and [int]$Matches[1] -ge $Chars) { return [int]$Matches[2] }
        return -1
    }
    $small = Paste "2-MiB" 1048576
    $large = @(foreach ($i in 1..3) { Paste "8-MiB-$i" 4194304 }) | Sort-Object
    Check "speed: 8 MiB from the server at $goal Mbit/s or more, the middle of three" ($large[1] -ge $goal) `
        "$($large -join ', ') Mbit/s; 2 MiB: $small Mbit/s; -1: not all of it came"
    if ($Before) {
        Stop-Service FreeRDPShadow
        Copy-Item -Force $Before "$env:ProgramFiles\rdp-kit-server\server\freerdp-shadow-cli.exe"
        Start-Service FreeRDPShadow
        for ($i = 0; $i -lt 30 -and -not (Get-NetTCPConnection -State Listen -LocalPort 3388 -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Seconds 1 }
        [void](Paste "2-MiB-before" 1048576)
        [void](Paste "8-MiB-before" 4194304)
    }
}
Copy-Item -Recurse $logs "$Out\server-logs" -ErrorAction SilentlyContinue
& $tool uninstall 2>&1 | Out-File "$Out\uninstall.log"
Remove-LocalUser -Name $user -ErrorAction SilentlyContinue
if (-not $awake.HasExited) { Stop-Process -Id $awake.Id -Force -ErrorAction SilentlyContinue }
Remove-Item -Recurse -Force "$Out\venv", $tools -ErrorAction SilentlyContinue
if ($fails) { exit 1 }
