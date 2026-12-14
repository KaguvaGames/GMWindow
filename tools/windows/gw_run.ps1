# Builds GMWindow.dll and the demo with Igor, then runs its autotest (GMWINDOW_AUTOTEST=1). Must run in the desktop
# session (see gw_task.ps1). gw_probe_helper.ps1 runs beside the game for the pixel / click / hotkey / tray checks;
# -NoHelper leaves it out (those checks are then SKIP).
# Usage: gw_run.ps1 -Root <repo folder> -Work <scratch folder> [-NoHelper]
param([string]$Root = (Resolve-Path "$PSScriptRoot\..\..").Path, [string]$Work = 'C:\gmx\gmwindow\work', [switch]$NoHelper)
$ErrorActionPreference = 'Continue'
$proj = "$Root\source\GMWindow_gml\GMWindow.yyp"
$out = "$Work\out"
New-Item -ItemType Directory -Force $Work, $out | Out-Null
Get-ChildItem $out -File | Remove-Item -Force
$rtRoot = 'C:\ProgramData\GameMakerStudio2\Cache\runtimes'
$rt = (Get-ChildItem $rtRoot -Directory -Filter 'runtime-*' | Sort-Object { [version]($_.Name -replace 'runtime-', '') } -Descending | Select-Object -First 1).FullName
$igor = Join-Path $rt 'bin\igor\windows\x64\Igor.exe'
$runner = Join-Path $rt 'windows\x64\Runner.exe'
$uf = Get-ChildItem "$env:APPDATA\GameMakerStudio2" -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'licence.plist') } | Select-Object -First 1
"runtime: $rt"
& "$PSScriptRoot\gw_build.ps1" -Root $Root
if (-not (Test-Path "$Root\source\GMWindow_gml\extensions\GMWindow\GMWindow.dll")) { 'DLL BUILD FAILED'; exit 1 }
# a stale Igor cache runs old GML: always start clean
Remove-Item -Recurse -Force "$Work\cache", "$Work\temp", "$Work\game.zip" -ErrorAction SilentlyContinue
$bin = "$Work\bin"
Remove-Item -Recurse -Force $bin -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $bin | Out-Null
Push-Location $Work
& $igor -j=8 "--project=$proj" "--rp=$rt" "--uf=$($uf.FullName)" "--cache=$Work\cache" "--temp=$Work\temp" "--of=$bin\game.win" "--tf=$Work\game.zip" -r=VM -- windows PackageZip *> "$out\igor.log"
Pop-Location
if (-not (Test-Path "$Work\game.zip")) {
    'COMPILE FAILED'
    Select-String -Path "$out\igor.log" -Pattern 'error|Error' | ForEach-Object { $_.Line } | Select-Object -Unique -First 40
    Get-Content "$out\igor.log" -Tail 25
    exit 1
}
'build ok'
Expand-Archive "$Work\game.zip" -DestinationPath $bin -Force
Get-ChildItem $bin -Filter *.dll | ForEach-Object { "  bin: $($_.Name) $($_.Length)" }
$save = Join-Path $env:LOCALAPPDATA 'GMWindow'
Get-ChildItem $save -Filter 'gmwindow_autotest_*' -ErrorAction SilentlyContinue | Remove-Item -Force
# other projects' GUI tests share this desktop: their windows would cover the probe's backdrop, so wait for them
$t0 = Get-Date
while ((Get-Process Runner -ErrorAction SilentlyContinue) -and ((Get-Date) - $t0).TotalSeconds -lt 600) { Start-Sleep -Seconds 5 }
if (Get-Process Runner -ErrorAction SilentlyContinue) { 'WARNING: another Runner is still running (its windows may cover the backdrop)' }
$env:GMWINDOW_AUTOTEST = '1'
$helper = $null
if (-not $NoHelper) {
    $helper = Start-Process -FilePath powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\gw_probe_helper.ps1`" -Save `"$save`" -Log `"$out\probe_helper.log`"" -WindowStyle Hidden -PassThru
    Start-Sleep -Seconds 3
}
$p = Start-Process -FilePath $runner -ArgumentList "-game `"$bin\data.win`" -debugoutput `"$out\runner.log`"" -WorkingDirectory $bin -PassThru
if (-not $p.WaitForExit(240000)) { $p.Kill(); 'TIMEOUT' }
if ($helper) { Stop-Process -Id $helper.Id -Force -ErrorAction SilentlyContinue; if (Test-Path "$out\probe_helper.log") { 'probe helper:'; Get-Content "$out\probe_helper.log" } }
"exit code: $($p.ExitCode)"
Get-ChildItem $save -Filter 'gmwindow_autotest_*' -ErrorAction SilentlyContinue | Copy-Item -Destination $out
if (Test-Path "$out\gmwindow_autotest_log.txt") { Get-Content "$out\gmwindow_autotest_log.txt" } else { 'NO gmwindow_autotest_log.txt' }
Select-String -Path "$out\runner.log" -Pattern 'ERROR|exception|Exception|not found|failed to load' | ForEach-Object { $_.Line } | Select-Object -First 30
