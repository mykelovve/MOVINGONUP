@echo off
rem Moves OLDER copies of the same mod export out of WWE 2K26\mods (keeps the newest one).
rem "AJ STYLES PACK-20261111-151711.cak" and "AJ STYLES PACK-20261210-201755.cak" are the
rem same project exported twice: both load and fight over the same files -> crashes.
rem Nothing is deleted: older copies go to Documents\WWE2K26 mods backup\<date>\ .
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
if (Get-Process -Name 'WWE2K26_x64' -ErrorAction SilentlyContinue) {
  Write-Host 'Close WWE 2K26 first, then run this again.' -ForegroundColor Yellow; return
}
$cands = @()
$cands += (Join-Path (Split-Path -Parent $p) 'mods')
$cands += (Split-Path -Parent $p)
$cands += 'C:\Program Files (x86)\Steam\steamapps\common\WWE 2K26\mods'
foreach ($lib in 'D:','E:','F:','G:') { $cands += "$lib\SteamLibrary\steamapps\common\WWE 2K26\mods" }
$mods = $null
foreach ($c in $cands) { if ($c -and (Test-Path -LiteralPath $c) -and (Get-ChildItem -LiteralPath $c -Filter *.cak -File | Select-Object -First 1) -and ((Split-Path -Leaf $c) -eq 'mods')) { $mods = $c; break } }
if (-not $mods) { Write-Host 'WWE 2K26\mods folder not found. Put this bat in the WWE 2K26 folder and run it there.' -ForegroundColor Red; return }
Write-Host "Mods folder: $mods"
$files = Get-ChildItem -LiteralPath $mods -Filter *.cak -File
$groups = $files | Group-Object { ($_.BaseName -replace '-\d{8}-\d{6}$','').Trim().ToLowerInvariant() } | Where-Object { $_.Count -gt 1 }
if (-not $groups) { Write-Host 'No duplicate exports found. Nothing to do.' -ForegroundColor Green; return }
$move = @()
foreach ($g in $groups) {
  $sorted = $g.Group | Sort-Object LastWriteTime -Descending
  Write-Host ''
  Write-Host ("KEEP  {0}   ({1})" -f $sorted[0].Name, $sorted[0].LastWriteTime) -ForegroundColor Green
  foreach ($f in $sorted | Select-Object -Skip 1) {
    Write-Host ("move  {0}   ({1})" -f $f.Name, $f.LastWriteTime) -ForegroundColor Yellow
    $move += $f
  }
}
Write-Host ''
$ans = Read-Host ("Move these {0} older file(s) to the backup folder? (Y/N)" -f $move.Count)
if ($ans -notmatch '^[Yy]') { Write-Host 'Nothing moved.'; return }
$docs = [Environment]::GetFolderPath('MyDocuments')
$dest = Join-Path $docs ('WWE2K26 mods backup\' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $dest -Force | Out-Null
foreach ($f in $move) { Move-Item -LiteralPath $f.FullName -Destination $dest; Write-Host "moved $($f.Name)" }
Write-Host ''
Write-Host "Done. Backup: $dest" -ForegroundColor Green
Write-Host 'To undo, move the files from that folder back into mods.'
