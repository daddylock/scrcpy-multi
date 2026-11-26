#Requires -Version 5.1
<#
.SYNOPSIS
    scrcpy-multi — wireless android mirror driver (Windows)

.DESCRIPTION
    Auto-detects android devices (USB or Wi-Fi), promotes USB to Wi-Fi,
    spawns one scrcpy window per device.

.PARAMETER List
    List detected devices and exit.

.PARAMETER Stop
    Kill all running scrcpy sessions.

.PARAMETER Install
    Copy self into %LOCALAPPDATA%\scrcpy-multi and add to User PATH.

.PARAMETER Help
    Show usage.

.PARAMETER Version
    Print version.

.EXAMPLE
    .\scrcpy-multi.ps1
    .\scrcpy-multi.ps1 -Install
    .\scrcpy-multi.ps1 -List

.LINK
    https://github.com/daddylock/scrcpy-multi
#>

[CmdletBinding()]
param(
    [switch]$List,
    [switch]$Stop,
    [switch]$Install,
    [switch]$Help,
    [switch]$Version
)

$ErrorActionPreference = 'Stop'
$ScriptVersion = '2.0.0'
$LogDir        = Join-Path $env:TEMP 'scrcpy-multi'
$PidFile       = Join-Path $LogDir 'scrcpy-multi.pids'
$Scrcpy        = $null

# ── ui ────────────────────────────────────────────────────────────────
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

function Show-Usage {
    @"
usage: scrcpy-multi.ps1 [flag]

  (none)      scan devices, promote USB -> Wi-Fi, launch scrcpy
  -List       list detected devices and exit
  -Stop       kill all running scrcpy sessions
  -Install    copy self to LOCALAPPDATA and add to User PATH
  -Help       this text
  -Version    print version

env:
  SCRCPY_BIN         path to scrcpy.exe (default: auto-detect)
  SCRCPY_MAX_SIZE    long-edge resolution cap (default: 1280)
  SCRCPY_BITRATE     video bitrate (default: 4M)

requirements:
  adb                Android platform-tools
  scrcpy             >=1.22 (2.0+ recommended)
  PowerShell         >=5.1

supported pm: winget
"@ | Write-Host
}

# ── deps ──────────────────────────────────────────────────────────────
function Install-Dependency {
    param([string]$Id, [string]$Name)
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Die "winget not found; install '$Id' manually and re-run"
    }
    Write-Warn "$Name missing — installing via winget"
    winget install --id $Id -e --silent --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) {
        Write-Die "winget install $Id failed (exit $LASTEXITCODE)"
    }
    # refresh PATH so freshly-installed bins are visible in this session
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
        if ($first -match 'scrcpy\s+([0-9]+\.[0-9]+\.[0-9]+)') {
            return $Matches[1]
        }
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
    if (Test-VersionGe $Ver '2.0') {
        $f += "--video-bit-rate=$bitrate"
    } else {
        $f += "--bit-rate=$bitrate"
    }
    return $f
}

# ── devices ───────────────────────────────────────────────────────────
function Get-UsbDevices {
    $lines = adb devices 2>$null | Select-Object -Skip 1
    foreach ($l in $lines) {
        $parts = ($l -split '\s+') | Where-Object { $_ -ne '' }
        if ($parts.Count -ge 2 -and $parts[1] -eq 'device' -and $parts[0] -notmatch ':') {
            $parts[0]
        }
    }
}

function Get-WifiDevices {
    $lines = adb devices 2>$null | Select-Object -Skip 1
    foreach ($l in $lines) {
        $parts = ($l -split '\s+') | Where-Object { $_ -ne '' }
        if ($parts.Count -ge 2 -and $parts[1] -eq 'device' -and $parts[0] -match ':') {
            $parts[0]
        }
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
    if (-not $ip) {
        Write-Warn "$Serial : no wlan ip (not on wifi?)"
        return $null
    }
    Write-Info "promote $Serial -> $($ip):5555"
    adb -s $Serial tcpip 5555 2>$null | Out-Null
    Start-Sleep -Milliseconds 700
    $res = adb connect "$($ip):5555" 2>$null
    if ($res -notmatch 'connected') {
        Write-Warn "adb connect $ip failed"
        return $null
    }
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
    param([string[]]$Targets, [string[]]$Flags, [string]$Bin)

    New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
    Remove-Item $PidFile -ErrorAction SilentlyContinue

    $procs = @()
    $i = 0
    foreach ($t in $Targets) {
        $i++
        $log = Join-Path $LogDir "scrcpy-multi-$i.log"
        Write-Info "spawn [$i] $t  ->  $log"
        $argList = @('-s', $t, '--window-title', "phone-$i") + $Flags
        $proc = Start-Process -FilePath $Bin -ArgumentList $argList `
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
            if (Test-Path $l) {
                Get-Content $l -Tail 15 | ForEach-Object { "    $_" }
            }
        } else { $alive++ }
    }

    if ($alive -eq 0) { Write-Die 'all sessions died — see logs above' }

    Write-Ok "$alive session(s) live"
    Write-Ok "logs: $LogDir\scrcpy-multi-N.log"
    Write-Ok "kill: scrcpy-multi -Stop"

    try {
        while ($true) {
            Start-Sleep -Seconds 2
            $stillAlive = $procs | Where-Object { -not $_.HasExited }
            if (-not $stillAlive) { break }
        }
    } finally {
        foreach ($p in $procs) {
            if (-not $p.HasExited) { try { $p.Kill() } catch {} }
        }
    }
}

function Stop-Sessions {
    if (Test-Path $PidFile) {
        Get-Content $PidFile | ForEach-Object {
            $id = ($_ -split '\s+')[0]
            try { Stop-Process -Id $id -Force -ErrorAction SilentlyContinue } catch {}
        }
        Remove-Item $PidFile -Force
        Write-Ok 'killed'
    } else {
        $found = Get-Process scrcpy -ErrorAction SilentlyContinue
        if ($found) {
            $found | Stop-Process -Force
            Write-Ok 'killed (fallback)'
        } else {
            Write-Warn 'nothing to kill'
        }
    }
}

# ── install ───────────────────────────────────────────────────────────
function Install-Self {
    $src       = (Resolve-Path $PSCommandPath).Path
    $targetDir = Join-Path $env:LOCALAPPDATA 'scrcpy-multi'
    $targetPs1 = Join-Path $targetDir 'scrcpy-multi.ps1'
    $targetCmd = Join-Path $targetDir 'scrcpy-multi.cmd'

    if ($src -eq $targetPs1) {
        Write-Ok "already installed at $targetPs1"
    } else {
        New-Item -ItemType Directory -Force -Path $targetDir | Out-Null
        Copy-Item $src $targetPs1 -Force
        Write-Ok "installed: $targetPs1"
    }

    # .cmd wrapper — lets you call `scrcpy-multi` from anywhere
    $cmdContent = "@echo off`r`npowershell -NoProfile -ExecutionPolicy Bypass -File `"$targetPs1`" %*`r`n"
    Set-Content -Path $targetCmd -Value $cmdContent -Encoding ASCII -NoNewline
    Write-Ok "wrapper: $targetCmd"

    $userPath = [Environment]::GetEnvironmentVariable('Path','User')
    if ($userPath -notlike "*$targetDir*") {
        [Environment]::SetEnvironmentVariable('Path', "$userPath;$targetDir", 'User')
        Write-Ok "added $targetDir to User PATH"
        Write-Warn "reopen terminal for PATH to take effect"
    } else {
        Write-Ok "PATH already contains $targetDir"
    }
}

# ── main ──────────────────────────────────────────────────────────────
function Invoke-Main {
    if ($Help)    { Show-Usage; return }
    if ($Version) { Write-Host "scrcpy-multi.ps1 $ScriptVersion"; return }
    if ($Install) { Install-Self; return }
    if ($Stop)    { Stop-Sessions; return }
    if ($List) {
        adb start-server 2>$null | Out-Null
        Write-Host "`n── usb ──"  -ForegroundColor DarkGray
        Get-UsbDevices  | ForEach-Object { "  $_" }
        Write-Host "`n── wifi ──" -ForegroundColor DarkGray
        Get-WifiDevices | ForEach-Object { "  $_" }
        return
    }

    Write-Banner
    Write-Info 'checking dependencies'

    if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
        Install-Dependency -Id 'Google.PlatformTools' -Name 'adb'
    }
    if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
        Write-Die 'adb still missing after install'
    }
    Write-Ok 'adb'

    $Scrcpy = Get-ScrcpyPath
    if (-not $Scrcpy) {
        Install-Dependency -Id 'Genymobile.scrcpy' -Name 'scrcpy'
        $Scrcpy = Get-ScrcpyPath
    }
    if (-not $Scrcpy) { Write-Die 'scrcpy still missing after install' }
    Write-Ok "scrcpy -> $Scrcpy"

    $ver = Get-ScrcpyVersion -Bin $Scrcpy
    if (-not (Test-VersionGe $ver '2.0')) {
        Write-Warn "scrcpy $ver < 2.0 — camera mode unavailable, mirror only"
    }

    adb start-server 2>$null | Out-Null

    Write-Info 'scanning devices'
    $targets = New-Object System.Collections.ArrayList

    foreach ($s in @(Get-UsbDevices)) {
        $p = Invoke-PromoteUsb -Serial $s
        if ($p) { [void]$targets.Add($p) }
    }
    foreach ($w in @(Get-WifiDevices)) {
        $existingIp = ($w -split ':')[0]
        $dup = $false
        foreach ($t in $targets) {
            if (($t -split ':')[0] -eq $existingIp) { $dup = $true; break }
        }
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
        Write-Die "no devices found — plug in USB or join phone's hotspot"
    }

    Write-Ok "targets ($($targets.Count)):"
    for ($i = 0; $i -lt $targets.Count; $i++) {
        Write-Host "    [$($i+1)] $($targets[$i])" -ForegroundColor DarkGray
    }

    $flags = Get-ScrcpyFlags -Ver $ver
    Start-Sessions -Targets $targets.ToArray() -Flags $flags -Bin $Scrcpy
}

Invoke-Main
