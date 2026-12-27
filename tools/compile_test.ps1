# Automatic test on a LAN dedicated server (no graphics needed): installs the scripts
# loose in storage\t6\scripts\mp, starts a free-for-all, waits for the map to load (or
# an error), prints the script errors and the mod's log lines ("BR;...") and stops.
# Only the server side runs here; the HUD and the client script need a real player.
#   .\tools\compile_test.ps1                          -> do the scripts load?
#   .\tools\compile_test.ps1 -RunSec 300 -ExtraArgs '+set br_testbots 6 +set br_lobbytime 5'
#                                                     -> play up to 300 s, or one whole match
# br_debug is 1, so the test dvars at the top of br_tests.gsc work, and the script errors
# that the game normally hides are shown (developer 1).
param(
    [string[]]$Files = @('mod\scripts\mp'),   # .gsc files, or folders copied with their tree
    [string]$Map = 'mp_raid',
    [string]$GameDir = '',
    [int]$TimeoutSec = 90,
    [string]$ExtraArgs = '',
    [int]$RunSec = 0
)
. (Join-Path $PSScriptRoot 'common.ps1')
try { $game = Get-BrGameDir $GameDir } catch { Write-Host $_; exit 1 }
$dest = Join-Path $BrT6 'scripts\mp'
$console = Join-Path $BrPluto 'console.log'
$gamelog = Join-Path $BrT6 'main\games_mp.log'

Stop-BrServer
Remove-BrLooseScripts
New-Item -ItemType Directory -Force $dest | Out-Null
$copied = @()
foreach ($f in $Files) {
    if (-not (Test-Path $f)) { $f = Join-Path $BrRoot $f }
    if (Test-Path $f -PathType Container) { $items = Get-ChildItem $f } else { $items = Get-Item $f }
    foreach ($i in $items) {
        Copy-Item $i.FullName $dest -Recurse -Force
        $copied += Join-Path $dest $i.Name
    }
}
Remove-Item $gamelog -Force -ErrorAction SilentlyContinue

$status = 'TIMEOUT'
try {
    $p = Start-BrServer "t6mp `"$game`" -dedicated -lan +set g_gametype dm +set br_debug 1 $BrDevArgs +set g_log games_mp.log +set g_logsync 2 $ExtraArgs +map $Map"
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 2
        if ($p.HasExited) { $status = "EXITED($($p.ExitCode))"; break }
        $c = Get-Content $console -Raw -ErrorAction SilentlyContinue
        if ($c -match 'script error\(s\)|Unresolved external|COM_ERROR') { $status = 'SCRIPT_ERROR'; Start-Sleep 2; break }
        if ((Test-Path $gamelog) -and ((Get-Content $gamelog -Raw) -match 'InitGame')) {
            $status = 'LOADED'
            if ($RunSec -le 0) { Start-Sleep 5; break }
            $end = (Get-Date).AddSeconds($RunSec)
            while ((Get-Date) -lt $end -and -not $p.HasExited) {
                Start-Sleep 2
                if ((Get-Content $gamelog -Raw) -match 'ShutdownGame|BR;endgame') { Start-Sleep 8; $status = 'ENDED'; break }
                if ((Get-Content $console -Raw) -match 'script runtime error|Unresolved external') { $status = 'RUNTIME_ERROR'; break }
            }
            break
        }
    }
} catch { Write-Host $_ }
finally {
    Stop-BrServer
    Remove-Item $copied -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host "=== [$status] $($Files -join ', ')"
# The game itself asks for the zm_ scripts, which are not in multiplayer
Select-String -Path $console -Pattern 'Unresolved|script error|runtime error|COM_ERROR|scripts/mp/|bad syntax|compile|\^1' -ErrorAction SilentlyContinue |
    Where-Object { $_.Line -notmatch 'zm_init|zm_dog_init|zm_scripted' } |
    Select-Object -Unique -First 25 | ForEach-Object { Write-Host "  console: $($_.Line)" }
if (Test-Path $gamelog) {
    Select-String -Path $gamelog -Pattern 'BR;' | ForEach-Object { Write-Host "  log: $($_.Line)" }
}
if ($status -notin 'LOADED', 'ENDED') { exit 1 }
