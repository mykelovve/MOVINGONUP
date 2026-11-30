@echo off
rem Plugin test switch for WWE 2K26. Moves plugins out of Plugins (never deletes) so you can find a clash.
rem CakeHook and Moving Renders always stay. Everything moved goes to WWE 2K26\Plugins_test_off.
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText('%~f0'); Invoke-Expression ($s.Substring($s.IndexOf('#PS-START#') + 10))"
pause
exit /b
#PS-START#
$ErrorActionPreference = 'Stop'
$roots = @('C:\Program Files (x86)\Steam')
try { $reg = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath; if ($reg) { $roots += ($reg -replace '/', '\') } } catch {}
$libs = @()
foreach ($r in ($roots | Select-Object -Unique)) {
  $libs += $r
  $vdf = Join-Path $r 'steamapps\libraryfolders.vdf'
  if (Test-Path -LiteralPath $vdf) { foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"')) { $libs += ($m.Groups[1].Value -replace '\\\\', '\') } }
}
$game = $libs | Select-Object -Unique | ForEach-Object { Join-Path $_ 'steamapps\common\WWE 2K26' } | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'WWE2K26_x64.exe') } | Select-Object -First 1
if (-not $game) { Write-Host 'Could not find the WWE 2K26 folder.' -ForegroundColor Red; return }
$plugins = Join-Path $game 'Plugins'; $off = Join-Path $game 'Plugins_test_off'
$keep = @('cakehook.dlp', 'WWE2K26_MovingRenders.dlp')
if (Get-Process -Name 'WWE2K26_x64' -ErrorAction SilentlyContinue) { Write-Host 'Close WWE 2K26 first.' -ForegroundColor Red; return }
function Loaded { Get-ChildItem -LiteralPath $plugins -File | Where-Object { $_.Extension -in '.asi', '.dlp' } }
function Parked { if (Test-Path -LiteralPath $off) { Get-ChildItem -LiteralPath $off -File | Where-Object { $_.Extension -in '.asi', '.dlp' } } }
while ($true) {
  Write-Host ''
  Write-Host 'WWE 2K26 plugin test switch' -ForegroundColor Cyan
  Write-Host ('Loading now: ' + ((@(Loaded) | ForEach-Object Name) -join ', '))
  $p = @(Parked); if ($p.Count) { Write-Host ('Moved out:   ' + (($p | ForEach-Object Name) -join ', ')) -ForegroundColor DarkGray }
  Write-Host ''
  Write-Host '  1 = Test mode (keep only CakeHook + Moving Renders)'
  Write-Host '  2 = Put ONE plugin back'
  Write-Host '  3 = Put ALL plugins back'
  Write-Host '  Q = Quit'
  $c = Read-Host 'Choose'
  if ($c -eq '1') {
    New-Item -ItemType Directory -Force -Path $off | Out-Null
    foreach ($f in @(Loaded)) { if ($keep -notcontains $f.Name) { Move-Item -LiteralPath $f.FullName -Destination (Join-Path $off $f.Name) -Force; Write-Host ('  moved out: ' + $f.Name) } }
    Write-Host 'Test mode on. Play a 1v1 in All Out / Dynamite now.' -ForegroundColor Green
  } elseif ($c -eq '2') {
    $p = @(Parked); if (-not $p.Count) { Write-Host 'Nothing is moved out.'; continue }
    for ($i = 0; $i -lt $p.Count; $i++) { Write-Host ('  ' + ($i + 1) + ' = ' + $p[$i].Name) }
    $n = Read-Host 'Number to put back'
    if ($n -match '^\d+$' -and [int]$n -ge 1 -and [int]$n -le $p.Count) { $f = $p[[int]$n - 1]; Move-Item -LiteralPath $f.FullName -Destination (Join-Path $plugins $f.Name) -Force; Write-Host ('  put back: ' + $f.Name + ' - now test again.') -ForegroundColor Green }
  } elseif ($c -eq '3') {
    foreach ($f in @(Parked)) { Move-Item -LiteralPath $f.FullName -Destination (Join-Path $plugins $f.Name) -Force; Write-Host ('  put back: ' + $f.Name) }
    Write-Host 'Everything is back as it was.' -ForegroundColor Green
  } elseif ($c -match '^[qQ]$') { return }
}
