@echo off
rem Keeps ONLY character mods (+ discovery_data, moves, referee) in WWE 2K26\mods; everything else is
rem moved to <drive>:\WWE2K26 characters-only test.  Run again and pick 2 to put everything back.
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$p='%~f0'; $s=[IO.File]::ReadAllText($p); $m='#PS'+'-START#'; Invoke-Expression ($s.Substring($s.IndexOf($m) + $m.Length))"
pause
exit /b
#PS-START#
$ErrorActionPreference = 'Stop'
if (Get-Process -Name 'WWE2K26_x64' -ErrorAction SilentlyContinue) { Write-Host 'Close WWE 2K26 first, then run this again.' -ForegroundColor Yellow; return }
$here = Split-Path -Parent $p
$roots = @($here, (Split-Path -Parent $here), 'C:\Program Files (x86)\Steam\steamapps\common\WWE 2K26')
foreach ($lib in 'D:','E:','F:','G:') { $roots += "$lib\SteamLibrary\steamapps\common\WWE 2K26" }
$game = $null
foreach ($r in $roots) { if ($r -and (Test-Path -LiteralPath (Join-Path $r 'WWE2K26_x64.exe'))) { $game = $r; break } }
if (-not $game) { Write-Host 'WWE 2K26 folder not found. Put this bat in the WWE 2K26 folder.' -ForegroundColor Red; return }
$mods = Join-Path $game 'mods'
$out = Join-Path ([IO.Path]::GetPathRoot($game)) 'WWE2K26 characters-only test'
$halving = Join-Path ([IO.Path]::GetPathRoot($game)) 'WWE2K26 mod halving'
# character mods: names with character/charcter/charchter/chararcter, packs (AJ/Roman/Jeff), ports, single-wrestler tests
$keepRx = 'charac|charct|charch|charar|pack-|ported_|port_|port test|portyport|kenny|wheeler|swerve|strawnie|^grix\.cak$|^discovery_data\.cak$|^_moves|^referee'
$skipRx = '_MF\.cak$|_CC64\.cak$'
Write-Host "mods: $mods"; Write-Host ''
Write-Host '1 = keep ONLY character mods in mods (everything else moved out)'
Write-Host '2 = put everything back'
$a = (Read-Host 'Choose 1 or 2').Trim()
if ($a -eq '1') {
  if ((Test-Path -LiteralPath $halving) -and @(Get-ChildItem -LiteralPath $halving -Filter *.cak -File).Count) {
    Write-Host "Some mods are still in $halving from Find_Bad_Mod. Run Put_All_Mods_Back.bat first." -ForegroundColor Yellow; return }
  $all = @(Get-ChildItem -LiteralPath $mods -Filter *.cak -File | Sort-Object Name)
  $keep = @($all | Where-Object { $_.Name -match $keepRx -and $_.Name -notmatch $skipRx })
  $move = @($all | Where-Object { $keep -notcontains $_ })
  Write-Host ("KEEP in mods ({0}):" -f $keep.Count) -ForegroundColor Green; $keep | ForEach-Object { Write-Host "  $($_.Name)" }
  Write-Host ''; Write-Host ("MOVE OUT ({0}):" -f $move.Count) -ForegroundColor Yellow; $move | ForEach-Object { Write-Host "  $($_.Name)" }
  Write-Host ''
  if ((Read-Host 'OK? (Y/N)') -notmatch '^[Yy]') { Write-Host 'Nothing moved.'; return }
  New-Item -ItemType Directory -Path $out -Force | Out-Null
  foreach ($f in $move) { Move-Item -LiteralPath $f.FullName -Destination $out }
  Write-Host ''; Write-Host "Done. Moved out to: $out" -ForegroundColor Green
  Write-Host 'Play a 1v1 WITH entrances using your custom characters in a STOCK arena (default entrances will play).'
  Write-Host 'Then run me again and pick 2.'
} elseif ($a -eq '2') {
  if (-not (Test-Path -LiteralPath $out)) { Write-Host 'Nothing to put back.'; return }
  foreach ($f in Get-ChildItem -LiteralPath $out -Filter *.cak -File) {
    if (Test-Path -LiteralPath (Join-Path $mods $f.Name)) { Write-Host "already in mods: $($f.Name)" -ForegroundColor Yellow; continue }
    Move-Item -LiteralPath $f.FullName -Destination $mods }
  Write-Host ("Everything is back. Mods in the mods folder: {0}" -f @(Get-ChildItem -LiteralPath $mods -Filter *.cak -File).Count) -ForegroundColor Green
} else { Write-Host 'Nothing done.' }
