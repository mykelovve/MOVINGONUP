@echo off
rem Moving Renders 4.30 fix for the 6 Nov 2026 WWE 2K26 build. Double-click me.
rem Patches 12 bytes in every ORIGINAL 4.30 WWE2K26_MovingRenders.dlp it finds (game Plugins +
rem Gorilla Studio's engine\plugin copy). Each original is kept as .430original. Nothing else changes.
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
$Patched = '5F5AEEFEBEF4E4DE'; $Original = '43061CF2C38C3B72'
$Edits = @(@(0x1B86,0x6AB5B298,0x6AED7585),@(0x1B8D,0x3B559000,0x3C760000),@(0x1BA0,0x04AB3390,0x04AC0530),@(0x1BAA,0x04A37D80,0x04A44DF0))
function FP([string]$p) { if (Test-Path -LiteralPath $p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.Substring(0,16) } else { '' } }
Write-Host ''; Write-Host 'Moving Renders fix for your game build (6 Nov 2026)' -ForegroundColor Cyan; Write-Host ''
if (Get-Process -Name 'WWE2K26_x64' -ErrorAction SilentlyContinue) { Write-Host 'Close WWE 2K26 first, then run this again.' -ForegroundColor Red; return }
$roots = @('C:\Program Files (x86)\Steam')
try { $reg = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath; if ($reg) { $roots += ($reg -replace '/', '\') } } catch {}
$libs = @()
foreach ($r in ($roots | Select-Object -Unique)) {
  $libs += $r
  $vdf = Join-Path $r 'steamapps\libraryfolders.vdf'
  if (Test-Path -LiteralPath $vdf) { foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"')) { $libs += ($m.Groups[1].Value -replace '\\\\', '\') } }
}
$games = @($libs | Select-Object -Unique | ForEach-Object { Join-Path $_ 'steamapps\common\WWE 2K26' } | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'WWE2K26_x64.exe') })
if ($games.Count -eq 0) { Write-Host 'Could not find the WWE 2K26 folder.' -ForegroundColor Red; return }
$targets = @(); foreach ($g in $games) { $targets += (Join-Path $g 'Plugins\WWE2K26_MovingRenders.dlp') }
foreach ($s in @("$env:USERPROFILE\Downloads", "$env:USERPROFILE\Desktop", "$env:USERPROFILE\Documents", "$env:LOCALAPPDATA\GorillaStudio", "$env:LOCALAPPDATA\Programs")) {
  if (-not (Test-Path -LiteralPath $s)) { continue }
  Get-ChildItem -LiteralPath $s -Recurse -Filter 'WWE2K26_MovingRenders.dlp' -ErrorAction SilentlyContinue |
    Where-Object { $_.DirectoryName -match '\\(engine\\)?plugin$' } | ForEach-Object { $targets += $_.FullName }
}
foreach ($t in ($targets | Select-Object -Unique)) {
  $now = FP $t
  if ($now -eq $Patched) { Write-Host ('Already fixed:  ' + $t) -ForegroundColor Green; continue }
  if ($now -ne $Original) { if ($t -like '*\WWE 2K26\Plugins\*') { Write-Host ('Skipped (not Moving Renders 4.30 - tell Claude): ' + $t) -ForegroundColor Yellow }; continue }
  $b = [IO.File]::ReadAllBytes($t)
  foreach ($x in $Edits) { if ([BitConverter]::ToUInt32($b, $x[0]) -ne $x[1]) { Write-Host ('Unexpected file, left alone: ' + $t) -ForegroundColor Yellow; $b = $null; break } }
  if ($b -eq $null) { continue }
  foreach ($x in $Edits) { [BitConverter]::GetBytes([uint32]$x[2]).CopyTo($b, $x[0]) }
  (Get-Item -LiteralPath $t).IsReadOnly = $false
  if (-not (Test-Path -LiteralPath "$t.430original")) { Copy-Item -LiteralPath $t -Destination "$t.430original" }
  [IO.File]::WriteAllBytes($t, $b)
  if ((FP $t) -eq $Patched) { Write-Host ('Fixed:          ' + $t) -ForegroundColor Green } else { Write-Host ('FAILED:         ' + $t) -ForegroundColor Red }
}
Write-Host ''
if ((FP (Join-Path $games[0] 'Plugins\WWE2K26_MovingRenders.dlp')) -eq $Patched) {
  Write-Host 'DONE. The game now loads the fixed Moving Renders.' -ForegroundColor Green
  Write-Host 'Start the game, play a 1v1: GorillaRenders\_status.txt should say "game version: OK".'
} else { Write-Host 'The game''s Plugins folder is NOT fixed. Send Claude a screenshot of this window.' -ForegroundColor Red }
Write-Host 'Originals are kept as WWE2K26_MovingRenders.dlp.430original. Run this again after a new Studio version.'
