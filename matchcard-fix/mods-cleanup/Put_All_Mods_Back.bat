@echo off
rem Finds every mod (.cak) the test bats moved out and puts them ALL back into WWE 2K26\mods.
rem Also lists every other folder on your drives that holds .cak files.
rem (Older duplicate copies from Clean_Duplicate_Mods are only listed, not put back.)
net session >nul 2>&1
if %errorlevel% neq 0 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$p='%~f0'; $s=[IO.File]::ReadAllText($p); $m='#PS'+'-START#'; Invoke-Expression ($s.Substring($s.IndexOf($m) + $m.Length))"
pause
exit /b
#PS-START#
$ErrorActionPreference = 'Continue'
if (Get-Process -Name 'WWE2K26_x64' -ErrorAction SilentlyContinue) { Write-Host 'Close WWE 2K26 first, then run this again.' -ForegroundColor Yellow; return }
$here = Split-Path -Parent $p
$roots = @($here, (Split-Path -Parent $here), 'C:\Program Files (x86)\Steam\steamapps\common\WWE 2K26')
foreach ($lib in 'D:','E:','F:','G:') { $roots += "$lib\SteamLibrary\steamapps\common\WWE 2K26" }
$game = $null
foreach ($r in $roots) { if ($r -and (Test-Path -LiteralPath (Join-Path $r 'WWE2K26_x64.exe'))) { $game = $r; break } }
if (-not $game) { Write-Host 'WWE 2K26 folder not found. Put this bat in the WWE 2K26 folder.' -ForegroundColor Red; return }
$mods = Join-Path $game 'mods'
$docs = [Environment]::GetFolderPath('MyDocuments')
$places = @()
foreach ($d in [IO.DriveInfo]::GetDrives()) { if ($d.IsReady -and $d.DriveType -eq 'Fixed') {
  $places += (Join-Path $d.RootDirectory.FullName 'WWE2K26 mod halving')
  $places += (Join-Path $d.RootDirectory.FullName 'WWE2K26 characters-only test') } }
$places += (Join-Path $docs 'WWE2K26 black test (mods out)')
# wider search: any folder (4 levels deep) on the fixed drives that holds .cak files, outside the game itself
Write-Host 'Searching your drives for .cak files (can take a minute)...'
$skip = '\\Windows\\|\\WinSxS\\|\\\$Recycle|steamapps\\common\\WWE 2K26\\(mods\\|[^\\]+\.cak$)'
$extra = @{}
foreach ($d in [IO.DriveInfo]::GetDrives()) { if ($d.IsReady -and $d.DriveType -eq 'Fixed') {
  Get-ChildItem -LiteralPath $d.RootDirectory.FullName -Filter *.cak -File -Recurse -Depth 4 -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch $skip } | ForEach-Object { $extra[$_.DirectoryName] = 1 + [int]$extra[$_.DirectoryName] } } }
foreach ($k in $docs, [Environment]::GetFolderPath('Desktop'), (Join-Path $env:USERPROFILE 'Downloads')) {
  Get-ChildItem -LiteralPath $k -Filter *.cak -File -Recurse -Depth 3 -ErrorAction SilentlyContinue | ForEach-Object { $extra[$_.DirectoryName] = 1 + [int]$extra[$_.DirectoryName] } }
if ($extra.Count) { Write-Host ''; Write-Host 'Folders with .cak files found on your PC:' -ForegroundColor Cyan
  foreach ($k in ($extra.Keys | Sort-Object)) { Write-Host ("  {0,4} file(s)  {1}" -f $extra[$k], $k) } }
Write-Host "Game mods folder: $mods"
Write-Host ("Mods in it right now: {0}" -f @(Get-ChildItem -LiteralPath $mods -Filter *.cak -File).Count)
Write-Host ''
$found = @()
foreach ($pl in $places) {
  if (Test-Path -LiteralPath $pl) {
    $c = @(Get-ChildItem -LiteralPath $pl -Filter *.cak -File)
    Write-Host ("FOUND {0} mod(s) in: {1}" -f $c.Count, $pl) -ForegroundColor Cyan
    $found += $c
  }
}
$dup = Join-Path $docs 'WWE2K26 mods backup'
if (Test-Path -LiteralPath $dup) {
  $c = @(Get-ChildItem -LiteralPath $dup -Filter *.cak -File -Recurse)
  Write-Host ("(older duplicate copies, NOT put back: {0} in {1})" -f $c.Count, $dup) -ForegroundColor DarkGray
}
if (-not $found) { Write-Host ''; Write-Host 'No moved-out mods found: they are all in the mods folder already.' -ForegroundColor Green; return }
Write-Host ''
if ((Read-Host ("Put these {0} mod(s) back into mods? (Y/N)" -f $found.Count)) -notmatch '^[Yy]') { Write-Host 'Nothing moved.'; return }
foreach ($f in $found) {
  $dst = Join-Path $mods $f.Name
  if (Test-Path -LiteralPath $dst) { Write-Host "already in mods: $($f.Name)" -ForegroundColor Yellow; continue }
  Move-Item -LiteralPath $f.FullName -Destination $mods; Write-Host "back $($f.Name)"
}
foreach ($pl in $places) { $st = Join-Path $pl '_state.json'; if (Test-Path -LiteralPath $st) { Remove-Item -LiteralPath $st } }
Write-Host ''
Write-Host ("Done. Mods in the mods folder now: {0}" -f @(Get-ChildItem -LiteralPath $mods -Filter *.cak -File).Count) -ForegroundColor Green
