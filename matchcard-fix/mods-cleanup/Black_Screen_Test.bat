@echo off
rem Black-screen test. 1 = all plugins off except mod_menu + Gorilla_Finder + CakeHook + BloodOverhaul. 2 = put them back.
rem 3 = move the NEWEST mods (made/added 9 Dec 2026 or later) out.  5 = move entrance/camera/movie mods out.
rem 4 = put every mod this bat moved back.
rem Only what THIS bat switched off is put back. Nothing is deleted.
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
$plug = Join-Path $game 'plugins'; $mods = Join-Path $game 'mods'
$plugList = Join-Path $plug '_blacktest_off.txt'
$modBak = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'WWE2K26 black test (mods out)'
$keepRx = '^(mod_menu|gorilla_finder)\.dlp$|cake|blood'
Write-Host "Game: $game"; Write-Host ''
Write-Host '1 = all plugins OFF except mod_menu + Gorilla_Finder + CakeHook + BloodOverhaul'
Write-Host '2 = plugins back ON (the ones option 1 turned off)'
Write-Host '3 = move the NEWEST mods (9 Dec 2026 or later) OUT of mods'
Write-Host '4 = put back every mod this bat moved out'
Write-Host '5 = move entrance / camera / entrance-movie mods OUT of mods'
$a = Read-Host 'Choose 1-5'
switch ($a) {
 '1' {
   $done = @()
   Get-ChildItem -LiteralPath $plug -File | Where-Object { $_.Name -match '\.(asi|dlp)$' -and ($_.Name -notmatch $keepRx) } | ForEach-Object {
     Rename-Item -LiteralPath $_.FullName -NewName ($_.Name + '.off'); $done += $_.Name; Write-Host "off  $($_.Name)" }
   Add-Content -LiteralPath $plugList -Value $done
   Write-Host ''; Write-Host "$($done.Count) plugin(s) off. Play a 1v1 WITH entrances, then run me again and pick 2." -ForegroundColor Green
 }
 '2' {
   if (-not (Test-Path -LiteralPath $plugList)) { Write-Host 'Nothing to put back.'; return }
   foreach ($n in (Get-Content -LiteralPath $plugList | Where-Object { $_ })) {
     $f = Join-Path $plug ($n + '.off')
     if (Test-Path -LiteralPath $f) { Rename-Item -LiteralPath $f -NewName $n; Write-Host "on   $n" } }
   Remove-Item -LiteralPath $plugList
   Write-Host 'Plugins back on.' -ForegroundColor Green
 }
 { $_ -eq '3' -or $_ -eq '5' } {
   if ($a -eq '5') { $files = @(Get-ChildItem -LiteralPath $mods -Filter *.cak -File | Where-Object { $_.Name -match '^(_entrances|CameraTaunt|discovery_movies)' }) }
   else { $cut = Get-Date '2026-12-09'; $files = @(Get-ChildItem -LiteralPath $mods -Filter *.cak -File | Where-Object { $_.LastWriteTime -ge $cut -or $_.CreationTime -ge $cut -or $_.Name -match '-202612(09|[1-3]\d)-\d{6}' }) }
   if ($files) { Write-Host 'Will move out:'; $files | ForEach-Object { Write-Host "  $($_.Name)   ($($_.LastWriteTime))" }; if ((Read-Host 'OK? (Y/N)') -notmatch '^[Yy]') { Write-Host 'Nothing moved.'; return } }
   if (-not $files) { Write-Host 'None of those mods are in the mods folder.'; return }
   New-Item -ItemType Directory -Path $modBak -Force | Out-Null
   foreach ($f in $files) { Move-Item -LiteralPath $f.FullName -Destination $modBak; Write-Host "out  $($f.Name)" }
   Write-Host ''; Write-Host "Moved to: $modBak" -ForegroundColor Green
   Write-Host 'Play a 1v1 WITH entrances to the end of the match, then run me again and pick 4.'
 }
 '4' {
   if (-not (Test-Path -LiteralPath $modBak)) { Write-Host 'Nothing to put back.'; return }
   foreach ($f in Get-ChildItem -LiteralPath $modBak -Filter *.cak -File) {
     if (Test-Path -LiteralPath (Join-Path $mods $f.Name)) { Write-Host "already in mods: $($f.Name)" -ForegroundColor Yellow; continue }
     Move-Item -LiteralPath $f.FullName -Destination $mods; Write-Host "back $($f.Name)" }
   Write-Host 'Mods back in place.' -ForegroundColor Green
 }
 default { Write-Host 'Nothing done.' }
}
