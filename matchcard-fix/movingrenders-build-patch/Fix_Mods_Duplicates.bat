@echo off
rem Moves refused mods, older duplicates and extra match-card bakes from mods to mods_off. Never deletes.
rem Shows the list first and asks before moving anything.
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=[IO.File]::ReadAllText('%~f0'); Invoke-Expression ($s.Substring($s.IndexOf('#PS-START#') + 10))"
pause
exit /b
#PS-START#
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
if (Get-Process -Name 'WWE2K26_x64' -ErrorAction SilentlyContinue) { Write-Host 'Close WWE 2K26 first.' -ForegroundColor Red; return }
$mods = Join-Path $game 'mods'; $off = Join-Path $game 'mods_off'
$all = @(Get-ChildItem -LiteralPath $mods -File -Filter '*.cak')
$move = [ordered]@{}
function Add($f, $why) { if (-not $move.Contains($f.Name)) { $move[$f.Name] = @($f, $why) } }

# 1. Refused: in mods but never COMMITTED in CakeHook's last report.
$rep = Join-Path $game 'Plugins\cakehook_load_report.txt'
if (Test-Path -LiteralPath $rep) {
  $txt = Get-Content -LiteralPath $rep -Raw
  if ($txt -match 'COMMITTED order=') {
    $ok = @{}
    foreach ($m in [regex]::Matches($txt, 'COMMITTED order=\d+ \[[^\]]*\] (.+?\.cak)')) { $ok[[IO.Path]::GetFileName($m.Groups[1].Value).ToLower()] = 1 }
    foreach ($f in $all) { if (-not $ok.ContainsKey($f.Name.ToLower())) { Add $f 'refused by the game (never loaded in the last session)' } }
  }
} else { Write-Host 'No cakehook_load_report.txt yet: skipping the refused-mods check.' -ForegroundColor Yellow }

# 2. Same mod saved with and without a -YYYYMMDD-HHMMSS bake stamp: keep the newest file.
$groups = $all | Group-Object { ($_.BaseName -replace '-\d{8}-\d{6}$', '').ToLower() }
foreach ($g in $groups) {
  if ($g.Count -lt 2) { continue }
  $keep = $g.Group | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  foreach ($f in $g.Group) { if ($f.FullName -ne $keep.FullName) { Add $f ('older copy of ' + $keep.Name) } }
}

# 3. Match card bakes: only the newest TITAVUSREVATCHCARD bake stays; old Movingrendersarenas bakes go.
$cards = @($all | Where-Object { $_.Name -like 'TITAVUSREVATCHCARD*' } | Sort-Object LastWriteTime -Descending)
if ($cards.Count -ge 1) {
  foreach ($f in ($cards | Select-Object -Skip 1)) { Add $f ('older card bake; keeping ' + $cards[0].Name) }
  foreach ($f in ($all | Where-Object { $_.Name -like 'Movingrendersarenas*' })) { Add $f ('old card bake; keeping ' + $cards[0].Name) }
}

# 4. Known older copy.
$kt = $all | Where-Object { $_.Name -ieq 'KENNY TRY.cak' }
if ($kt -and ($all | Where-Object { $_.Name -like 'KENNY TRY 2*' })) { Add $kt 'older copy of KENNY TRY 2' }

Write-Host ''
if ($move.Count -eq 0) { Write-Host 'Nothing to move: no refused mods or duplicates found.' -ForegroundColor Green; return }
Write-Host ('These ' + $move.Count + ' file(s) would move from mods to mods_off:') -ForegroundColor Cyan
foreach ($k in $move.Keys) { Write-Host ('  ' + $k) -NoNewline; Write-Host ('   - ' + $move[$k][1]) -ForegroundColor DarkGray }
Write-Host ''
$a = Read-Host 'Move them now? (Y/N)'
if ($a -notmatch '^[yY]') { Write-Host 'Nothing moved.'; return }
New-Item -ItemType Directory -Force -Path $off | Out-Null
foreach ($k in $move.Keys) { Move-Item -LiteralPath $move[$k][0].FullName -Destination (Join-Path $off $k) -Force }
Write-Host ('Moved ' + $move.Count + ' file(s) to ' + $off + '. Nothing was deleted; move any back by hand if needed.') -ForegroundColor Green
