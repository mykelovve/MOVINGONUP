@echo off
rem Moving Renders 4.30 fix for the 6 Nov 2026 WWE 2K26 build. Double-click me.
rem 1) build table: 12 bytes so 4.30 knows this game build.
rem 2) slot order: renders follow the game's match slot list (1P left, 2P right; referee and
rem    others no longer counted). Works on an original 4.30 dlp or one with fix 1 already in.
rem Patches the game Plugins copy + Gorilla Studio's engine\plugin copy. Originals kept as .430original.
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText('%~f0'); $m='#PS'+'-START#'; Invoke-Expression ($s.Substring($s.IndexOf($m) + $m.Length))"
pause
exit /b
#PS-START#
$ErrorActionPreference = 'Stop'
$Patched = 'C950F0914C85E90E'; $BuildOnly = '5F5AEEFEBEF4E4DE'; $Original = '43061CF2C38C3B72'
$SlotEdits = @(@(0x188,'66cc','00ce'),@(0xA683,'4a8b1cf34885db74c4','e8252a000074c69090'),@(0xA904,'4f8b34ee4d85f6','e8c92700009090'),@(0xA9BE,'488b3f4885ff','e8fd26000090'),@(0xAC87,'4489e8488b1cc34885db','e8592400009090909090'),@(0xD070,'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc','525189c98b0502fb0200480305475b00003b8800080000731f8b4cc80481f9ff00000073138b15e5fa0200480315265b0000488b04caeb0231c0595ac350514489f1e8b9ffffff4889c359584885dbc3505131c9e8a7ffffff4889c759584885ffc350514489e9e894ffffff4989c659584d85f6c3514489e9e882ffffff4889c3594489e84885dbc3'))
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
  if ($now -ne $Original -and $now -ne $BuildOnly) { if ($t -like '*\WWE 2K26\Plugins\*') { Write-Host ('Skipped (not Moving Renders 4.30 - tell Claude): ' + $t) -ForegroundColor Yellow }; continue }
  $b = [IO.File]::ReadAllBytes($t)
  if ($now -eq $Original) {
    foreach ($x in $Edits) { if ([BitConverter]::ToUInt32($b, $x[0]) -ne $x[1]) { Write-Host ('Unexpected file, left alone: ' + $t) -ForegroundColor Yellow; $b = $null; break } }
    if ($b -eq $null) { continue }
    foreach ($x in $Edits) { [BitConverter]::GetBytes([uint32]$x[2]).CopyTo($b, $x[0]) }
  }
  foreach ($x in $SlotEdits) {
    $new = [byte[]]($x[2] -split '(..)' | Where-Object { $_ } | ForEach-Object { [Convert]::ToByte($_, 16) })
    $old = [byte[]]($x[1] -split '(..)' | Where-Object { $_ } | ForEach-Object { [Convert]::ToByte($_, 16) })
    for ($k = 0; $k -lt $old.Length; $k++) { if ($b[$x[0] + $k] -ne $old[$k]) { $b = $null; break } }
    if ($b -eq $null) { Write-Host ('Unexpected file, left alone: ' + $t) -ForegroundColor Yellow; break }
    $new.CopyTo($b, $x[0])
  }
  if ($b -eq $null) { continue }
  (Get-Item -LiteralPath $t).IsReadOnly = $false
  if (-not (Test-Path -LiteralPath "$t.430original")) { Copy-Item -LiteralPath $t -Destination "$t.430original" }
  [IO.File]::WriteAllBytes($t, $b)
  if ((FP $t) -eq $Patched) { Write-Host ('Fixed:          ' + $t) -ForegroundColor Green } else { Write-Host ('FAILED:         ' + $t) -ForegroundColor Red }
}
Write-Host ''
if ((FP (Join-Path $games[0] 'Plugins\WWE2K26_MovingRenders.dlp')) -eq $Patched) {
  Write-Host 'DONE. The game now loads the fixed Moving Renders.' -ForegroundColor Green
  Write-Host 'Start the game, play a 1v1: each render should stay on its own wrestler''s side.'
} else { Write-Host 'The game''s Plugins folder is NOT fixed. Send Claude a screenshot of this window.' -ForegroundColor Red }
Write-Host 'Originals are kept as WWE2K26_MovingRenders.dlp.430original. Run this again after a new Studio version.'
