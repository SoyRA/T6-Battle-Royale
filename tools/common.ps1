# Shared by the other scripts in this folder: paths and small helpers.
# Machine-specific settings go in tools\local.ps1 (not in the repository), e.g.:
#   $BrGameDir = 'D:\Games\Call of Duty Black Ops II'
#   $BrLogDir  = 'D:\br_logs'
$BrRoot    = Split-Path -Parent $PSScriptRoot
$BrPluto   = Join-Path $env:LOCALAPPDATA 'Plutonium'
$BrT6      = Join-Path $BrPluto 'storage\t6'
$BrModDir  = Join-Path $BrT6 'mods\mp_br'
$BrWebRoot = Join-Path $PSScriptRoot 'fastdl'         # what the download server serves
$BrLogDir  = Join-Path $BrRoot 'logs'                 # serve.ps1 keeps match logs here
$BrGameDir = $env:BO2_DIR                             # BO2 folder (the one with t6rmp.exe and zone\)
$BrPidFile = Join-Path $env:TEMP 'br_t6_server.pid'   # the server started by these scripts

$local = Join-Path $PSScriptRoot 'local.ps1'
if (Test-Path $local) { . $local }

# The BO2 folder: the parameter, else local.ps1 / the BO2_DIR variable
function Get-BrGameDir([string]$fromParam) {
    $dir = if ($fromParam) { $fromParam } else { $BrGameDir }
    if (-not $dir) { throw 'BO2 folder not set: use -GameDir, the BO2_DIR environment variable or tools\local.ps1.' }
    if (-not (Test-Path (Join-Path $dir 'zone\all'))) { throw "No zone\all in '$dir': that is not a BO2 folder." }
    return $dir
}

# Version of the mod: mod\mod.json is the only place where it is written
function Get-BrVersion {
    (Get-Content -Raw -Encoding UTF8 (Join-Path $BrRoot 'mod\mod.json') | ConvertFrom-Json).version
}

# Stops the server started by these scripts, and only that one
function Stop-BrServer {
    if (-not (Test-Path $BrPidFile)) { return }
    $id = [int](Get-Content $BrPidFile)
    $p = Get-Process -Id $id -ErrorAction SilentlyContinue
    if ($p -and $p.ProcessName -eq 'plutonium-bootstrapper-win32') {
        Stop-Process -Id $id -Force
        $p.WaitForExit(5000) | Out-Null
    }
    Remove-Item $BrPidFile -Force
}

# Starts Plutonium with the given arguments and remembers its PID. A second
# instance would share console.log and the scripts folder, so it must be closed.
function Start-BrServer([string]$argLine) {
    $other = Get-Process -Name 'plutonium-bootstrapper-win32' -ErrorAction SilentlyContinue
    if ($other) { throw "Plutonium is already running (PID $($other.Id -join ', ')). Close it first." }
    $p = Start-Process -FilePath (Join-Path $BrPluto 'bin\plutonium-bootstrapper-win32.exe') -ArgumentList $argLine -WorkingDirectory $BrPluto -PassThru -WindowStyle Minimized
    $p.Id | Set-Content $BrPidFile
    return $p
}

# Goes with br_debug 1. The game hides script errors unless "developer" is on, and it has
# to be on the command line: set from a script, it only works from the next map on.
# Not 2: the server then opens a window and freezes at the first error.
# developer_script runs the /# #/ blocks of the game's scripts.
$BrDevArgs = '+set developer 1 +set developer_script 1'

# Prints the script errors in console.log, grouped, and returns nothing
function Show-BrScriptErrors([string]$path) {
    $c = @(Get-Content $path -ErrorAction SilentlyContinue)
    $errors = @(for ($i = 0; $i -lt $c.Count; $i++) {
        if ($c[$i] -match 'script runtime error') { ($c[($i + 1)..($i + 3)] | ForEach-Object { "$_".Trim() }) -join ' | ' }
    })
    Write-Host "Script errors: $($errors.Count)"
    $errors | Group-Object | Sort-Object Count -Descending | Select-Object -First 15 | ForEach-Object { Write-Host "  $($_.Count)x $($_.Name)" }
}

# Loose copies of the mod's scripts in storage\t6\scripts\mp (compile_test.ps1
# puts them there) would run a second time next to the ones in mods\mp_br.
function Remove-BrLooseScripts {
    $dest = Join-Path $BrT6 'scripts\mp'
    Remove-Item (Join-Path $dest '_br.gsc'), (Join-Path $dest 'br') -Recurse -Force -ErrorAction SilentlyContinue
}
