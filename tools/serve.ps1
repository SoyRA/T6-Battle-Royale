# LAN dedicated server with the mod, for playing or testing from other PCs.
#   .\tools\serve.ps1                   -> builds and installs the mod, starts the server
#   .\tools\serve.ps1 -Map mp_turbine -Extra '+set br_minplayers 1 +set br_lobbytime 10'
#   .\tools\serve.ps1 -Stop             -> stops both servers and removes the installed mod
# Players need a clean Plutonium started in LAN mode: connect <ip>:4976 in the console.
#
# Config: storage\t6\br_dedicated.cfg and storage\t6\gamesettings\br.cfg, copied from
# server\ the first time (your own versions are never overwritten).
# Downloads: clients get mod.ff, mp_br.iwd and mod.json over HTTP. This script serves tools\fastdl
# on port 8000 and writes sv_wwwBaseURL to storage\t6\br_fastdl.cfg.
# The mod is loaded with "+set fs_game mods/mp_br". Never "loadmod" in the rotation: it
# reloads the mod at every map change and drops all the clients.
# With br_debug 1 (in -Extra or in the cfg) the game also writes the script errors it
# normally hides to console.log; stopping the server counts them.
# For an internet server use server\br_dedicated.cfg as a guide instead (see README.md).
param(
    [string]$Map = '',                 # empty = the rotation of the cfg
    [int]$Port = 4976,
    [string]$GameDir = '',
    [string]$Cfg = 'br_dedicated.cfg',
    [string]$Extra = '',
    [switch]$Stop,
    [int]$TimeoutSec = 120,
    [string]$WwwIp = ''                # address clients download from; empty = automatic
)
. (Join-Path $PSScriptRoot 'common.ps1')
$console = Join-Path $BrPluto 'console.log'
$gamelog = Join-Path $BrModDir 'games_mp.log'
$webPidFile = Join-Path $env:TEMP 'br_t6_fastdl.pid'
$devFlag = Join-Path $env:TEMP 'br_t6_dev.flag'     # the running server was started with $BrDevArgs

function Stop-Web {
    if (Test-Path $webPidFile) {
        $w = Get-Process -Id (Get-Content $webPidFile) -ErrorAction SilentlyContinue
        if ($w -and $w.ProcessName -like 'python*') { Stop-Process -Id $w.Id -Force }
        Remove-Item $webPidFile -Force
    }
}

function Get-LanAddress {
    Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' }
}

Stop-BrServer
Stop-Web
# Stopping removes the mod folder and starting deletes the old log: keep a copy first
if (Test-Path $gamelog) {
    New-Item -ItemType Directory -Force $BrLogDir | Out-Null
    $copy = Join-Path $BrLogDir ('serve_' + (Get-Date -Format 'yyyy-MM-dd_HHmmss') + '.log')
    Copy-Item $gamelog $copy -Force
    Write-Host "Match log kept: $copy"
}
if (Test-Path $devFlag) {
    Show-BrScriptErrors $console
    Remove-Item $devFlag -Force
}
Remove-BrLooseScripts
if ($Stop) {
    & (Join-Path $PSScriptRoot 'build_mod.ps1') -Remove
    Write-Host 'Server stopped.'
    return
}

try { $game = Get-BrGameDir $GameDir } catch { Write-Host $_; exit 1 }
foreach ($f in 'br_dedicated.cfg', 'gamesettings\br.cfg') {
    if (-not (Test-Path (Join-Path $BrT6 $f))) {
        New-Item -ItemType Directory -Force (Split-Path -Parent (Join-Path $BrT6 $f)) | Out-Null
        Copy-Item (Join-Path $BrRoot "server\$f") (Join-Path $BrT6 $f)
        Write-Host "Installed storage\t6\$f"
    }
}
if (-not (Test-Path (Join-Path $BrT6 $Cfg))) { Write-Host "Missing storage\t6\$Cfg"; exit 1 }
try { & (Join-Path $PSScriptRoot 'build_mod.ps1') -GameDir $game } catch { Write-Host "Mod build failed: $_"; exit 1 }

# Address for the downloads. With several interfaces the first one may not be
# reachable by every player: a ZeroTier (VPN) address goes first, and -WwwIp picks any.
$local = @(Get-LanAddress)
if ($WwwIp) {
    if ($local.IPAddress -notcontains $WwwIp) { Write-Host "$WwwIp is not an address of this PC ($($local.IPAddress -join ', '))."; exit 1 }
    $ip = $WwwIp
} else {
    $vpn = $local | Where-Object InterfaceAlias -like 'ZeroTier*' | Select-Object -First 1
    $ip = if ($vpn) { $vpn.IPAddress } else { ($local | Select-Object -First 1).IPAddress }
}
if (-not $ip) { Write-Host 'No LAN IPv4 address found.'; exit 1 }
@(
    '// Written by tools\serve.ps1 at every start. In the console "//" starts a',
    '// comment, so the URL needs the quotes (and cannot go on the command line).',
    "set sv_wwwBaseURL `"http://${ip}:8000/`""
) | Set-Content -Encoding ascii (Join-Path $BrT6 'br_fastdl.cfg')
$webProc = Start-Process -FilePath 'python' -ArgumentList '-I -m http.server 8000 --bind 0.0.0.0 --directory', "`"$BrWebRoot`"" -PassThru -WindowStyle Hidden
$webProc.Id | Set-Content $webPidFile
Write-Host "Download server: http://${ip}:8000/ (PID $($webProc.Id))"

Remove-Item $gamelog -Force -ErrorAction SilentlyContinue
$rot = if ($Map) { "+set sv_maprotation `"execgts br.cfg map $Map`" " } else { '' }
# -Extra goes after the cfg, so the last br_debug found is the one that counts
$cfgText = (Get-Content (Join-Path $BrT6 $Cfg)) -replace '//.*' -join "`n"
$debug = [regex]::Matches("$cfgText`n$Extra", '(?im)\bsets?\s+br_debug\s+"?(\d+)') | Select-Object -Last 1
$dev = if ($debug -and [int]$debug.Groups[1].Value) { "$BrDevArgs " } else { '' }
$argLine = "t6mp `"$game`" -dedicated -lan +set net_port $Port +set fs_game mods/mp_br +exec br_fastdl.cfg +exec $Cfg $rot$dev$Extra +map_rotate"
Write-Host "Starting: $argLine"
try { $p = Start-BrServer $argLine } catch { Write-Host $_; Stop-Web; exit 1 }
if ($dev) { New-Item -ItemType File -Force $devFlag | Out-Null }

$deadline = (Get-Date).AddSeconds($TimeoutSec)
while ((Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 2
    if ($p.HasExited) { Write-Host "The server exited (code $($p.ExitCode)). Check $console"; exit 1 }
    if ((Get-Content $console -Raw -ErrorAction SilentlyContinue) -match 'script error\(s\)|Unresolved external|COM_ERROR') {
        Write-Host "Script error. Check $console"; exit 1
    }
    if ((Test-Path $gamelog) -and ((Get-Content $gamelog -Raw) -match 'InitGame')) { break }
}
# The server decides which files clients must have: any of them missing in the
# download folder stops everybody from joining
if ((Get-Content $console -Raw -ErrorAction SilentlyContinue) -match 'found (\d+) files required for mod download') {
    $need = [int]$Matches[1]
    $have = @(Get-ChildItem (Join-Path $BrWebRoot 'mods\mp_br') -File).Count
    if ($need -ne $have) { Write-Host "WARNING: clients must download $need files and $have are served ($BrWebRoot)." }
    else { Write-Host "Downloads: the $need files clients need are served." }
}
if (Get-NetUDPEndpoint -OwningProcess $p.Id -ErrorAction SilentlyContinue | Where-Object LocalPort -eq $Port) {
    Write-Host "Server ready (PID $($p.Id)), listening on UDP $Port. In the game console:"
    foreach ($a in $local.IPAddress) { Write-Host "  connect ${a}:$Port" }
    Write-Host 'To stop it: .\tools\serve.ps1 -Stop'
} else {
    Write-Host "The process is alive (PID $($p.Id)) but is not listening on UDP $Port yet."
}
