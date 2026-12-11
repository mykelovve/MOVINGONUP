@echo off
rem Finds the ONE mod that causes the black screen by halving (about 7-8 test matches for 130 mods).
rem 0 = all mods out (is it a mod at all?)   S = start halving   B = it went black   N = not black
rem R = put every mod back.   Mods are only moved (to <drive>:\WWE2K26 mod halving), never deleted.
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
$out = Join-Path ([IO.Path]::GetPathRoot($game)) 'WWE2K26 mod halving'
$state = Join-Path $out '_state.json'
New-Item -ItemType Directory -Path $out -Force | Out-Null

function Save($st) { $st | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $state -Encoding UTF8 }
function Load { if (Test-Path -LiteralPath $state) { Get-Content -LiteralPath $state -Raw | ConvertFrom-Json } else { $null } }
function ToOut([string[]]$names) { foreach ($n in $names) { $f = Join-Path $mods $n; if (Test-Path -LiteralPath $f) { Move-Item -LiteralPath $f -Destination $out } } }
function ToMods([string[]]$names) { foreach ($n in $names) { $f = Join-Path $out $n; if (Test-Path -LiteralPath $f) { Move-Item -LiteralPath $f -Destination $mods } } }
function AllOut { ToOut @(Get-ChildItem -LiteralPath $mods -Filter *.cak -File | ForEach-Object Name) }
function NextRound($sus) {
  $sus = @($sus)
  if ($sus.Count -eq 1) {
    $bad = $sus[0]
    ToMods @(Get-ChildItem -LiteralPath $out -Filter *.cak -File | Where-Object { $_.Name -ne $bad } | ForEach-Object Name)
    Remove-Item -LiteralPath $state -ErrorAction SilentlyContinue
    Write-Host ''; Write-Host "FOUND IT: $bad" -ForegroundColor Red
    Write-Host "It stays out in: $out   - every other mod is back in mods." -ForegroundColor Green
    Write-Host 'Play a match with entrances to confirm, and tell Claude the name.'
    return
  }
  $half = @($sus | Select-Object -First ([math]::Ceiling($sus.Count / 2)))
  ToMods $half
  Save @{ suspects = $sus; testing = $half }
  Write-Host ''; Write-Host ("{0} mods still suspected. {1} of them are now IN mods for this test:" -f $sus.Count, $half.Count) -ForegroundColor Cyan
  $half | ForEach-Object { Write-Host "  $_" }
  Write-Host ''; Write-Host 'Play a 1v1 WITH entrances to the end of the match (use stock wrestlers and a stock arena),'
  Write-Host 'then run me again: B if it went black, N if it did not.'
}

Write-Host "mods: $mods"; Write-Host "out:  $out"; Write-Host ''
Write-Host '0 = ALL mods out (test with no mods at all)'
Write-Host 'S = start halving'
Write-Host 'B = the last test went BLACK'
Write-Host 'N = the last test was NOT black'
Write-Host 'R = put every mod back'
$a = (Read-Host 'Choose').Trim().ToUpper()
switch ($a) {
 '0' { AllOut; Write-Host 'All mods are out. Play a 1v1 with entrances (stock wrestlers, stock arena).' -ForegroundColor Green
       Write-Host 'Still black with NO mods = it is not a mod. Not black = run me again and pick S.' }
 'S' { AllOut; $sus = @(Get-ChildItem -LiteralPath $out -Filter *.cak -File | Sort-Object Name | ForEach-Object Name)
       if (-not $sus) { Write-Host 'No mods found.'; return }; NextRound $sus }
 'B' { $st = Load; if (-not $st) { Write-Host 'Start with S first.'; return }
       ToOut @($st.testing); NextRound @($st.testing) }
 'N' { $st = Load; if (-not $st) { Write-Host 'Start with S first.'; return }
       $rest = @($st.suspects | Where-Object { @($st.testing) -notcontains $_ }); NextRound $rest }
 'R' { ToMods @(Get-ChildItem -LiteralPath $out -Filter *.cak -File | ForEach-Object Name); Remove-Item -LiteralPath $state -ErrorAction SilentlyContinue
       Write-Host 'Every mod is back in mods.' -ForegroundColor Green }
 default { Write-Host 'Nothing done.' }
}
