#Requires -Version 5.1
<#
.SYNOPSIS   scrcpy-multi — wireless android mirror driver (Windows)
.LINK       https://github.com/daddylock/scrcpy-multi
#>

[CmdletBinding()]
param(
    [switch]$List,
    [switch]$Stop,
    [switch]$Install,
    [switch]$Help,
    [switch]$Version,
    [switch]$Pair,
    [string]$Connect,
    [switch]$Watch,
    [string]$Logs,
    [int]$Interval = 3
)

$ErrorActionPreference = 'Stop'
$ScriptVersion = '2.1.0'
$LogDir        = Join-Path $env:TEMP 'scrcpy-multi'
$PidFile       = Join-Path $LogDir 'scrcpy-multi.pids'
$Scrcpy        = $null
$LaunchFlags   = @()

function Write-Banner {
    Write-Host @"

    ▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄
    █  scrcpy-multi  ·  wireless android  █
    █  mirror driver                v$ScriptVersion █
    ▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀

"@ -ForegroundColor Magenta
}
function Write-Info { param($m) Write-Host "[*] $m" -ForegroundColor Cyan   }
function Write-Ok   { param($m) Write-Host "[+] $m" -ForegroundColor Green  }
function Write-Warn { param($m) Write-Host "[!] $m" -ForegroundColor Yellow }
function Write-Fail { param($m) Write-Host "[x] $m" -ForegroundColor Red    }
function Write-Die  { param($m) Write-Fail $m; exit 1 }

function Show-Controls {
    Write-Host ""
    Write-Host "─── controls ───" -ForegroundColor DarkGray
    Write-Host "  another terminal:"
    Write-Host "    scrcpy-multi -Stop           kill all sessions"        -ForegroundColor Cyan
    Write-Host "    scrcpy-multi -Logs 1         tail logs of session 1"   -ForegroundColor Cyan
    Write-Host "    scrcpy-multi -List           list detected devices"    -ForegroundColor Cyan
    Write-Host "    scrcpy-multi -Watch          auto-launch on plug-in"   -ForegroundColor Cyan
    Write-Host "    scrcpy-multi -Pair           pair new device (A11+)"   -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  inside scrcpy window:"
    Write-Host "    Ctrl+H  Home        Ctrl+B  Back        Ctrl+S  Recent"
    Write-Host "    Ctrl+P  Screen off  Ctrl+O  Black+keep  Ctrl+R  Rotate"
    Write-Host "    Alt+F   Fullscreen  Ctrl+Q  Close       Ctrl+V  Paste"
    Write-Host "─────────────────" -ForegroundColor DarkGray
    Write-Host ""
}

function Show-Usage {
    @"
usage: scrcpy-multi.ps1 [flag]

  (none)                scan devices, promote USB -> Wi-Fi, launch
  -Pair                 pair new device via wireless debugging (Android 11+)
  -Connect <IP:PORT>    connect to wireless-debugging address
  -Watch [-Interval N]  watch mode (default interval 3s)
  -Logs <N>             tail logs of session N
  -List                 list detected devices
  -Stop                 kill all running scrcpy sessions
  -Install              copy self to LOCALAPPDATA + add to User PATH
  -Help                 this text
  -Version              print version

env:
  SCRCPY_BIN         path to scrcpy.exe (default: auto-detect)
  SCRCPY_MAX_SIZE    long-edge resolution cap (default: 1280)
  SCRCPY_BITRATE     video bitrate (default: 4M)

requirements: adb, scrcpy >=1.22, PowerShell >=5.1
supported pm: winget
"@ | Write-Host
}

# ── deps ──────────────────────────────────────────────────────────────
function Install-Dependency {
    param([string]$Id, [string]$Name)
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Die "winget not found; install '$Id' manually"
    }
    Write-Warn "$Name missing — installing via winget"
    winget install --id $Id -e --silent --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) { Write-Die "winget install $Id failed" }
    $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' +
                [Environment]::GetEnvironmentVariable('Path','User')
}

function Get-ScrcpyPath {
    if ($env:SCRCPY_BIN -and (Test-Path $env:SCRCPY_BIN)) {
        return (Resolve-Path $env:SCRCPY_BIN).Path
    }
    $candidates = @(
        (Join-Path $env:USERPROFILE 'scrcpy\scrcpy.exe'),
        (Join-Path $env:USERPROFILE 'scrcpy-win*\scrcpy.exe'),
        (Join-Path $env:USERPROFILE 'scrcpy-multi\scrcpy.exe'),
        '.\scrcpy.exe',
        '.\scrcpy-win*\scrcpy.exe'
    )
    foreach ($p in $candidates) {
        $found = Get-ChildItem $p -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) { return $found.FullName }
    }
    $cmd = Get-Command scrcpy -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $null
}

function Get-ScrcpyVersion {
    param([string]$Bin)
    try {
        $first = & $Bin --version 2>$null | Select-Object -First 1
        if ($first -match 'scrcpy\s+([0-9]+\.[0-9]+\.[0-9]+)') { return $Matches[1] }
    } catch {}
    return '0.0.0'
}

function Test-VersionGe {
    param([string]$A, [string]$B)
    try { return ([version]$A) -ge ([version]$B) } catch { return $false }
}

function Get-ScrcpyFlags {
    param([string]$Ver)
    $maxSize = if ($env:SCRCPY_MAX_SIZE) { $env:SCRCPY_MAX_SIZE } else { '1280' }
    $bitrate = if ($env:SCRCPY_BITRATE) { $env:SCRCPY_BITRATE } else { '4M' }
    $f = @()
    if (Test-VersionGe $Ver '1.22') { $f += '--no-audio' }
    $f += "--max-size=$maxSize"
    if (Test-VersionGe $Ver '2.0') { $f += "--video-bit-rate=$bitrate" }
    else                           { $f += "--bit-rate=$bitrate" }
    return $f
}

# ── devices ───────────────────────────────────────────────────────────
function Get-UsbDevices {
    $lines = adb devices 2>$null | Select-Object -Skip 1
    foreach ($l in $lines) {
        $p = ($l -split '\s+') | Where-Object { $_ -ne '' }
        if ($p.Count -ge 2 -and $p[1] -eq 'device' -and $p[0] -notmatch ':') { $p[0] }
    }
}
function Get-WifiDevices {
    $lines = adb devices 2>$null | Select-Object -Skip 1
    foreach ($l in $lines) {
        $p = ($l -split '\s+') | Where-Object { $_ -ne '' }
        if ($p.Count -ge 2 -and $p[1] -eq 'device' -and $p[0] -match ':') { $p[0] }
    }
}
function Get-WlanIp {
    param([string]$Serial)
    try {
        $route = adb -s $Serial shell ip route 2>$null | Where-Object { $_ -match 'wlan' }
        if ($route -match 'src\s+([0-9.]+)') { return $Matches[1] }
    } catch {}
    return $null
}
function Invoke-PromoteUsb {
    param([string]$Serial)
    $ip = Get-WlanIp -Serial $Serial
    if (-not $ip) { Write-Warn "$Serial : no wlan ip"; return $null }
    Write-Info "promote $Serial -> $($ip):5555"
    adb -s $Serial tcpip 5555 2>$null | Out-Null
    Start-Sleep -Milliseconds 700
    $res = adb connect "$($ip):5555" 2>$null
    if ($res -notmatch 'connected') { Write-Warn "adb connect $ip failed"; return $null }
    return "$($ip):5555"
}
function Get-GatewayIp {
    try {
        $r = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop |
             Sort-Object RouteMetric | Select-Object -First 1
        if ($r) { return $r.NextHop }
    } catch {}
    return $null
}

# ── launch ────────────────────────────────────────────────────────────
function Start-Sessions {
    param([string[]]$Targets)

    New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
    Remove-Item $PidFile -ErrorAction SilentlyContinue
    $procs = @()
    $i = 0
    foreach ($t in $Targets) {
        $i++
        $log = Join-Path $LogDir "scrcpy-multi-$i.log"
        Write-Info "spawn [$i] $t  ->  $log"
        $argList = @('-s', $t, '--window-title', "phone-$i") + $LaunchFlags
        $proc = Start-Process -FilePath $Scrcpy -ArgumentList $argList `
            -RedirectStandardOutput $log -RedirectStandardError "$log.err" `
            -PassThru
        $procs += $proc
        "$($proc.Id) $log" | Add-Content -Path $PidFile
    }
    Start-Sleep -Seconds 2
    $alive = 0
    for ($k = 0; $k -lt $procs.Count; $k++) {
        if ($procs[$k].HasExited) {
            Write-Warn "session $($k+1) DIED — log tail:"
            $l = Join-Path $LogDir "scrcpy-multi-$($k+1).log"
            if (Test-Path $l) { Get-Content $l -Tail 15 | ForEach-Object { "    $_" } }
        } else { $alive++ }
    }
    if ($alive -eq 0) { Write-Die 'all sessions died' }
    Write-Ok "$alive session(s) live"
    Show-Controls
    try {
        while ($true) {
            Start-Sleep -Seconds 2
            if (-not ($procs | Where-Object { -not $_.HasExited })) { break }
        }
    } finally {
        foreach ($p in $procs) {
            if (-not $p.HasExited) { try { $p.Kill() } catch {} }
        }
    }
}

function Start-WatchMode {
    param([int]$Sec = 3)
    $active = @{}
    $counter = 0
    Write-Info "watch mode — ${Sec}s interval, ctrl-c to stop"
    Show-Controls
    try {
        while ($true) {
            $current = @()
            foreach ($s in @(Get-UsbDevices)) {
                $p = Invoke-PromoteUsb -Serial $s
                if ($p) { $current += $p }
            }
            $current += @(Get-WifiDevices)
            $current = $current | Select-Object -Unique

            foreach ($d in $current) {
                if (-not $active.ContainsKey($d)) {
                    $counter++
                    Write-Ok "new device: $d  ->  session $counter"
                    $log = Join-Path $LogDir "scrcpy-multi-w$counter.log"
                    New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
                    $argList = @('-s', $d, '--window-title', "phone-$counter") + $LaunchFlags
                    $proc = Start-Process -FilePath $Scrcpy -ArgumentList $argList `
                        -RedirectStandardOutput $log -RedirectStandardError "$log.err" -PassThru
                    $active[$d] = $proc
                }
            }
            foreach ($k in @($active.Keys)) {
                if ($current -notcontains $k) {
                    Write-Warn "gone: $k"
                    $active.Remove($k) | Out-Null
                }
            }
            Start-Sleep -Seconds $Sec
        }
    } finally {
        foreach ($p in $active.Values) {
            if (-not $p.HasExited) { try { $p.Kill() } catch {} }
        }
    }
}

# ── pair / connect ────────────────────────────────────────────────────
function Invoke-Pair {
    Write-Info "wireless pairing (Android 11+)"
    Write-Host ""
    Write-Warn "on the phone first:"
    Write-Host "    Settings -> Developer options -> Wireless debugging"
    Write-Host "    -> Pair device with pairing code"
    Write-Host "    (возьми IP:PORT и 6-значный код)"
    Write-Host ""
    $endpoints = adb mdns services 2>$null | Where-Object { $_ -match '_adb-tls-pairing' }
    if ($endpoints) {
        Write-Ok "mDNS discovered pairing endpoints:"
        $endpoints | ForEach-Object { "    $_" }
    }
    Write-Host ""
    Write-Info "запускаю adb pair (интерактивно)"
    adb pair
    if ($LASTEXITCODE -eq 0) {
        Write-Ok "paired"
        Write-Host ""
        Write-Warn "теперь: scrcpy-multi.ps1 -Connect <IP:PORT>"
    } else {
        Write-Die "pairing failed"
    }
}

function Invoke-Connect {
    param([string]$Addr)
    if (-not $Addr) { Write-Die "usage: scrcpy-multi.ps1 -Connect <IP>:<PORT>" }
    Write-Info "connecting to $Addr"
    $res = adb connect $Addr 2>&1
    if ($res -match 'connected') { Write-Ok "connected — run scrcpy-multi.ps1" }
    else                         { Write-Die "connect failed: $res" }
}

function Show-Logs {
    param([string]$N)
    if ($N) {
        $f = Join-Path $LogDir "scrcpy-multi-$N.log"
        if (-not (Test-Path $f)) { Write-Die "no log for session $N" }
        Get-Content $f -Wait
    } else {
        $files = Get-ChildItem (Join-Path $LogDir 'scrcpy-multi-*.log') -ErrorAction SilentlyContinue
        if (-not $files) { Write-Die "no logs yet" }
        $files | ForEach-Object { "=== $($_.Name) ==="; Get-Content $_.FullName }
    }
}

# ── install ───────────────────────────────────────────────────────────
function Install-Self {
    $src       = (Resolve-Path $PSCommandPath).Path
    $targetDir = Join-Path $env:LOCALAPPDATA 'scrcpy-multi'
    $targetPs1 = Join-Path $targetDir 'scrcpy-multi.ps1'
    $targetCmd = Join-Path $targetDir 'scrcpy-multi.cmd'
    if ($src -ne $targetPs1) {
        New-Item -ItemType Directory -Force -Path $targetDir | Out-Null
        Copy-Item $src $targetPs1 -Force
        Write-Ok "installed: $targetPs1"
    } else { Write-Ok "already installed" }
    $cmdContent = "@echo off`r`npowershell -NoProfile -ExecutionPolicy Bypass -File `"$targetPs1`" %*`r`n"
    Set-Content -Path $targetCmd -Value $cmdContent -Encoding ASCII -NoNewline
    Write-Ok "wrapper: $targetCmd"
    $userPath = [Environment]::GetEnvironmentVariable('Path','User')
    if ($userPath -notlike "*$targetDir*") {
        [Environment]::SetEnvironmentVariable('Path', "$userPath;$targetDir", 'User')
        Write-Ok "added to User PATH — reopen terminal"
    } else { Write-Ok "PATH already contains $targetDir" }
}

# ── main ──────────────────────────────────────────────────────────────
if ($Help)    { Show-Usage; return }
if ($Version) { Write-Host "scrcpy-multi.ps1 $ScriptVersion"; return }
if ($Install) { Install-Self; return }
if ($Logs)    { Show-Logs -N $Logs; return }
if ($Pair)    { Invoke-Pair; return }
if ($Connect) { Invoke-Connect -Addr $Connect; return }

if ($Stop) {
    if (Test-Path $PidFile) {
        Get-Content $PidFile | ForEach-Object {
            $id = ($_ -split '\s+')[0]
            try { Stop-Process -Id $id -Force -ErrorAction SilentlyContinue } catch {}
        }
        Remove-Item $PidFile -Force
        Write-Ok 'killed'
    } else {
        $found = Get-Process scrcpy -ErrorAction SilentlyContinue
        if ($found) { $found | Stop-Process -Force; Write-Ok 'killed (fallback)' }
        else        { Write-Warn 'nothing to kill' }
    }
    return
}

if ($List) {
    adb start-server 2>$null | Out-Null
    Write-Host "`n-- usb --"  -ForegroundColor DarkGray
    Get-UsbDevices  | ForEach-Object { "  $_" }
    Write-Host "`n-- wifi --" -ForegroundColor DarkGray
    Get-WifiDevices | ForEach-Object { "  $_" }
    return
}

# full launch path
Write-Banner
Write-Info 'checking dependencies'
if (-not (Get-Command adb -ErrorAction SilentlyContinue)) { Install-Dependency 'Google.PlatformTools' 'adb' }
if (-not (Get-Command adb -ErrorAction SilentlyContinue)) { Write-Die 'adb still missing' }
Write-Ok 'adb'

$Scrcpy = Get-ScrcpyPath
if (-not $Scrcpy) {
    Install-Dependency 'Genymobile.scrcpy' 'scrcpy'
    $Scrcpy = Get-ScrcpyPath
}
if (-not $Scrcpy) { Write-Die 'scrcpy still missing' }
Write-Ok "scrcpy -> $Scrcpy"

$ver = Get-ScrcpyVersion -Bin $Scrcpy
if (-not (Test-VersionGe $ver '2.0')) { Write-Warn "scrcpy $ver < 2.0 — mirror only" }
$LaunchFlags = Get-ScrcpyFlags -Ver $ver

adb start-server 2>$null | Out-Null

if ($Watch) { Start-WatchMode -Sec $Interval; return }

Write-Info 'scanning devices'
$targets = New-Object System.Collections.ArrayList
foreach ($s in @(Get-UsbDevices)) {
    $p = Invoke-PromoteUsb -Serial $s
    if ($p) { [void]$targets.Add($p) }
}
foreach ($w in @(Get-WifiDevices)) {
    $existingIp = ($w -split ':')[0]; $dup = $false
    foreach ($t in $targets) { if (($t -split ':')[0] -eq $existingIp) { $dup = $true; break } }
    if (-not $dup) { [void]$targets.Add($w) }
}
if ($targets.Count -eq 0) {
    $gw = Get-GatewayIp
    if ($gw) {
        Write-Info "no devices; probing gateway $($gw):5555"
        adb connect "$($gw):5555" 2>$null | Out-Null
        [void]$targets.Add("$($gw):5555")
    }
}
if ($targets.Count -eq 0) {
    Write-Warn "no devices found"
    Write-Host ""
    Write-Warn "если телефон в wireless debugging без USB:"
    Write-Host "    scrcpy-multi.ps1 -Pair"
    Write-Host "    scrcpy-multi.ps1 -Connect <IP>:<PORT>"
    Write-Host ""
    Write-Die "или подключи USB / зайди в хотспот телефона"
}

Write-Ok "targets ($($targets.Count)):"
for ($i = 0; $i -lt $targets.Count; $i++) { Write-Host "    [$($i+1)] $($targets[$i])" -ForegroundColor DarkGray }

Start-Sessions -Targets $targets.ToArray()
