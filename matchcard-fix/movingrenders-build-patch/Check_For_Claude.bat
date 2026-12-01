@echo off
rem Double-click while the game is on the matchup screen. Writes WWE_check_for_Claude.txt to your Desktop.
rem It only READS files; it changes nothing.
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
$out = Join-Path ([Environment]::GetFolderPath('Desktop')) 'WWE_check_for_Claude.txt'
$t = New-Object System.Collections.Generic.List[string]
$t.Add('Checked ' + (Get-Date) + '   game running: ' + [bool](Get-Process -Name 'WWE2K26_x64' -ErrorAction SilentlyContinue))
$t.Add('Game folder: ' + $game)
$p = Join-Path $game 'Plugins'
$t.Add(''); $t.Add('=== _status.txt ===')
$st = Join-Path $p 'GorillaRenders\_status.txt'
if (Test-Path -LiteralPath $st) { Get-Content -LiteralPath $st | ForEach-Object { $t.Add($_) } } else { $t.Add('(missing)') }
$t.Add(''); $t.Add('=== Moving Renders file ===')
$mr = Join-Path $p 'WWE2K26_MovingRenders.dlp'
if (Test-Path -LiteralPath $mr) { $t.Add((Get-FileHash -LiteralPath $mr -Algorithm SHA256).Hash.Substring(0,16) + '  (5F5AEEFEBEF4E4DE = patched)') } else { $t.Add('(missing)') }
$t.Add(''); $t.Add('=== Plugins loading (.asi / .dlp) ===')
Get-ChildItem -LiteralPath $p -File | Where-Object { $_.Extension -in '.asi', '.dlp' } | ForEach-Object { $t.Add($_.Name) }
$t.Add(''); $t.Add('=== mods (.cak, load order) ===')
Get-ChildItem -LiteralPath (Join-Path $game 'mods') -File -Filter '*.cak' | Sort-Object Name | ForEach-Object { $t.Add(('{0,-60} {1,8:N1} MB  {2}' -f $_.Name, ($_.Length / 1MB), $_.LastWriteTime)) }
$t.Add(''); $t.Add('=== game folder .cak ===')
Get-ChildItem -LiteralPath $game -File -Filter '*.cak' | ForEach-Object { $t.Add($_.Name) }
$t.Add(''); $t.Add('=== last 15 lines of cakehook_load_report.txt ===')
$ck = Join-Path $p 'cakehook_load_report.txt'
if (Test-Path -LiteralPath $ck) { Get-Content -LiteralPath $ck -Tail 15 | ForEach-Object { $t.Add($_) } }
[IO.File]::WriteAllLines($out, $t)
Write-Host ''
Write-Host ('Saved: ' + $out) -ForegroundColor Green
Write-Host 'Send that file to Claude.'
