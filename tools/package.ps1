# Builds the mod and makes the two files of a release, in dist\:
#   mp_br_v<version>.zip              the mod: goes in storage\t6\mods\
#   mp_br_server_cfg_v<version>.zip   example server configs: go in storage\t6\
# The configs are apart so that updating the mod never overwrites a server's own.
# The version comes from mod\mod.json, the only place where it is written.
#   .\tools\package.ps1
param([string]$GameDir = '')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')
& (Join-Path $PSScriptRoot 'build_mod.ps1') -GameDir $GameDir

$version = Get-BrVersion
$mod = Join-Path $BrRoot 'mod'
$dist = Join-Path $BrRoot 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
$zip = Join-Path $PSScriptRoot 'make_zip.py'

$modZip = Join-Path $dist "mp_br_v$version.zip"
python -I $zip $modZip "$mod\zone_out\mod\mod.ff=mp_br/mod.ff" "$mod\zone_out\mp_br.iwd=mp_br/mp_br.iwd" "$mod\mod.json=mp_br/mod.json" "$mod\scripts=mp_br/scripts" "$BrRoot\LICENSE=mp_br/LICENSE"
if ($LASTEXITCODE -ne 0) { throw "$modZip failed" }

$cfgZip = Join-Path $dist "mp_br_server_cfg_v$version.zip"
python -I $zip $cfgZip "$BrRoot\server="
if ($LASTEXITCODE -ne 0) { throw "$cfgZip failed" }

Get-Item $modZip, $cfgZip | ForEach-Object { "{0,9} bytes  {1}" -f $_.Length, $_.FullName }
Write-Host "Release tag: v$version"
