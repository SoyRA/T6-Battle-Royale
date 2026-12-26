# Builds the mod and installs it in %LOCALAPPDATA%\Plutonium\storage\t6\mods\mp_br:
#   mod.ff        client assets (LUI, materials), from mod\zone_source\mod.zone and mod\raw
#   mp_br.iwd     client script and images, from mod\iwd and mod\raw\images
#   mod.json      name, author and version
#   scripts\mp\   server scripts (_br.gsc and br\), from mod\scripts\mp
# With "+set fs_game mods/mp_br" the server runs the scripts from that folder and
# clients download the other three files (sv_wwwBaseURL, see serve.ps1). The server
# requires all of them, mod.json too; the .gsc files are not part of the download.
#   .\tools\build_mod.ps1            -> build and install
#   .\tools\build_mod.ps1 -Remove    -> remove the installed mod
# Needs BO2, Python 3 and OpenAssetTools in tools\oat\bin (see README.md).
param([switch]$Remove, [string]$GameDir = '')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
$src = Join-Path $BrRoot 'mod'
$web = Join-Path $BrWebRoot 'mods\mp_br'

if ($Remove) {
    Remove-Item $BrModDir, $web -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Removed $BrModDir"
    return
}
$game = Get-BrGameDir $GameDir
$linker = Join-Path $PSScriptRoot 'oat\bin\Linker.exe'
if (-not (Test-Path $linker)) { throw "OpenAssetTools not found: $linker (see README.md)." }

# 0) The rules in br_rules.gsc and in server\gamesettings\br.cfg must match
python -I (Join-Path $PSScriptRoot 'check_rules.py')
if ($LASTEXITCODE -ne 0) { throw 'br_rules.gsc and br.cfg do not match' }

# A HUD module that brhud.lua requires but the zone does not list would leave the
# players without HUD, and the Linker does not notice
$hud = Get-Content (Join-Path $src 'raw\ui_mp\t6\hud\brhud.lua') -Raw
$required = [regex]::Matches($hud, 'require\("T6\.HUD\.br\.(\w+)"\)') | ForEach-Object { $_.Groups[1].Value }
$zone = Get-Content (Join-Path $src 'zone_source\mod.zone') -Raw
$listed = [regex]::Matches($zone, '(?m)^rawfile,ui_mp/t6/hud/br/(\w+)\.lua') | ForEach-Object { $_.Groups[1].Value }
$onDisk = (Get-ChildItem (Join-Path $src 'raw\ui_mp\t6\hud\br\*.lua')).BaseName
$wanted = ($required | Sort-Object) -join ' '
if ($wanted -ne (($listed | Sort-Object) -join ' ') -or $wanted -ne (($onDisk | Sort-Object) -join ' ')) {
    throw 'The HUD modules in hud\br, brhud.lua and mod.zone do not match'
}

# The models of the zone wall are not in the repository
python -I (Join-Path $PSScriptRoot 'make_wall.py')
if ($LASTEXITCODE -ne 0) { throw 'make_wall.py failed' }

# 1) mod.ff (ui_mp and common_mp give the base assets the zone refers to)
$out = Join-Path $src 'zone_out\mod'
Remove-Item $out -Recurse -Force -ErrorAction SilentlyContinue
Push-Location $src
try {
    & $linker --load "$game\zone\all\ui_mp.ff" --load "$game\zone\all\common_mp.ff" mod | Select-Object -Last 1
    if ($LASTEXITCODE -ne 0) { throw 'Linker failed' }
} finally { Pop-Location }

# 2) mp_br.iwd: a zip with mod\iwd plus the images, which the Linker does not embed
$iwd = Join-Path $src 'zone_out\mp_br.iwd'
python -I (Join-Path $PSScriptRoot 'make_zip.py') $iwd "$src\iwd=" "$src\raw\images=images"
if ($LASTEXITCODE -ne 0) { throw 'mp_br.iwd failed' }

# 3) Install (the scripts are replaced as a whole, so deleted modules do not linger)
New-Item -ItemType Directory -Force $BrModDir | Out-Null
Remove-Item (Join-Path $BrModDir 'scripts') -Recurse -Force -ErrorAction SilentlyContinue
Copy-Item (Join-Path $out 'mod.ff'), $iwd, (Join-Path $src 'mod.json') $BrModDir -Force
New-Item -ItemType Directory -Force (Join-Path $BrModDir 'scripts\mp') | Out-Null
Copy-Item (Join-Path $src 'scripts\mp\*') (Join-Path $BrModDir 'scripts\mp') -Recurse -Force

# 4) Download copy: only the files clients need (not the .gsc sources or other mods)
Remove-Item $web -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $web | Out-Null
Copy-Item (Join-Path $BrModDir 'mod.ff'), (Join-Path $BrModDir 'mp_br.iwd'), (Join-Path $BrModDir 'mod.json') $web -Force

Get-ChildItem $BrModDir -File | ForEach-Object { "{0,-12} {1,8} bytes" -f $_.Name, $_.Length }
Write-Host "mp_br $(Get-BrVersion) installed in $BrModDir"
