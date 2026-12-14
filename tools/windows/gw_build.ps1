# Builds GMWindow.dll with CMake (preset win-x64-release, VS 2022). Run on the Windows PC:
#   powershell -ExecutionPolicy Bypass -File tools\windows\gw_build.ps1 [-Root <repo>] [-Tools C:\SDKs\tools]
param([string]$Root = (Resolve-Path "$PSScriptRoot\..\..").Path, [string]$Tools = 'C:\SDKs\tools')
$ErrorActionPreference = 'Continue'
$env:PATH = "$Tools\cmake-4.5.1-windows-x86_64\bin;$Tools\ninja;$env:PATH"
Set-Location "$Root\source\GMWindow_gml\extensions\GMWindow\source"
cmd /c "cmake --preset win-x64-release 2>&1" | Select-Object -Last 4
cmd /c "cmake --build --preset win-x64-release 2>&1" | Select-String -Pattern 'error|warning C|-> |Build succeeded|FAILED' | Select-Object -First 60
Get-ChildItem ..\*.dll | Select-Object Name, Length, LastWriteTime | Format-Table -AutoSize | Out-String
