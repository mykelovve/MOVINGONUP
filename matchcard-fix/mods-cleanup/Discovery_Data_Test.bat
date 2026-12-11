@echo off
rem Black screen test inside your Discovery data (discovery_data folder).
rem Takes the files Gorilla Studio saved on 9 Dec out of discovery_data, so the next bake uses the
rem game's own versions. Re-bake, test, then put them back with option 4. Nothing is deleted.
rem Put this bat INSIDE your discovery_data folder, or drag the discovery_data folder onto it.
set "DD=%~1"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$p='%~f0'; $dd=$env:DD; $s=[IO.File]::ReadAllText($p); $m='#PS'+'-START#'; Invoke-Expression ($s.Substring($s.IndexOf($m) + $m.Length))"
pause
exit /b
#PS-START#
$ErrorActionPreference = 'Stop'
function IsDD($d) { $d -and (Test-Path -LiteralPath (Join-Path $d 'CreateShow')) -and (Test-Path -LiteralPath (Join-Path $d 'Arena')) }
if (-not (IsDD $dd)) { $dd = Split-Path -Parent $p }
if (-not (IsDD $dd)) { $dd = (Read-Host 'Paste the full path of your discovery_data folder').Trim('"',' ') }
if (-not (IsDD $dd)) { Write-Host 'That is not a discovery_data folder (no CreateShow / Arena inside).' -ForegroundColor Red; return }
$bak = Join-Path (Split-Path -Parent $dd) 'discovery_data (black test - files out)'
$groups = @{
 '1' = @('CreateShow\TransitionMenuAssetData.jsfb','CreateShow\ReplayData.jsfb','CreateShow\ReplayMenuAssetData.jsfb','CreateShow\ShowLoadData.jsfb','CreateShow\ShowLoadMenuAssetData.jsfb','CreateShow\MatchupMenuAssetData.jsfb','CreateShow\NameplateData.jsfb','CreateShow\NameplateAnimeData.jsfb','CreateShow\EtcDesignData.jsfb','CreateShow\EtcDesignMenuAssetData.jsfb','CreateShow\CopyrightData.jsfb','CreateShow\MusicData.jsfb');
 '2' = @('Cutscene\ListData\CutsceneArenaChangeList.jsfb','Audio\CommentatorBooths.jsfb','Arena\SpecialArenasData.jsfb','CreateShow\MatchUpScreenAsset.jsfb')
}
Write-Host "discovery_data: $dd"; Write-Host ''
Write-Host '1 = take out the Create-a-Show files saved 9 Dec 01:49 (show transitions, replays, show load, nameplates...)'
Write-Host '2 = take out the arena-save extras saved 9 Dec 03:40 (cutscene arena list, commentator booths, special arenas, matchup screen)'
Write-Host '4 = put back everything this bat took out'
$a = Read-Host 'Choose 1, 2 or 4'
if ($groups.ContainsKey($a)) {
  New-Item -ItemType Directory -Path $bak -Force | Out-Null
  foreach ($rel in $groups[$a]) {
    $src = Join-Path $dd $rel
    if (-not (Test-Path -LiteralPath $src)) { Write-Host "not there: $rel" -ForegroundColor DarkGray; continue }
    $dst = Join-Path $bak $rel
    New-Item -ItemType Directory -Path (Split-Path -Parent $dst) -Force | Out-Null
    if (Test-Path -LiteralPath $dst) { Write-Host "already out: $rel" -ForegroundColor Yellow; continue }
    Move-Item -LiteralPath $src -Destination $dst; Write-Host "out  $rel"
  }
  Write-Host ''; Write-Host "Saved in: $bak" -ForegroundColor Green
  Write-Host 'Now BAKE in Gorilla Studio, put the new discovery_data.cak in mods, and play a 1v1 WITH entrances to the end.'
  Write-Host 'Then run me again and pick 4, and bake again to get your normal data back.'
} elseif ($a -eq '4') {
  if (-not (Test-Path -LiteralPath $bak)) { Write-Host 'Nothing to put back.'; return }
  foreach ($f in Get-ChildItem -LiteralPath $bak -Recurse -File) {
    $rel = $f.FullName.Substring($bak.Length).TrimStart('\')
    $dst = Join-Path $dd $rel
    if (Test-Path -LiteralPath $dst) { Write-Host "kept the one in discovery_data (newer?): $rel" -ForegroundColor Yellow; continue }
    New-Item -ItemType Directory -Path (Split-Path -Parent $dst) -Force | Out-Null
    Move-Item -LiteralPath $f.FullName -Destination $dst; Write-Host "back $rel"
  }
  Write-Host 'Done. Bake again to get your normal data back.' -ForegroundColor Green
} else { Write-Host 'Nothing done.' }
