@echo off
rem Turns WWE 2K26 plugins off / on one at a time, to find the one that causes a crash or black screen.
rem "Off" = the file is renamed to name.off (nothing is deleted). R puts every plugin back on.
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
$here = Split-Path -Parent $p
$cands = @((Join-Path $here 'plugins'), $here, 'C:\Program Files (x86)\Steam\steamapps\common\WWE 2K26\plugins')
foreach ($lib in 'D:','E:','F:','G:') { $cands += "$lib\SteamLibrary\steamapps\common\WWE 2K26\plugins" }
$dir = $null
foreach ($c in $cands) { if ((Test-Path -LiteralPath $c) -and ((Split-Path -Leaf $c) -eq 'plugins')) { $dir = $c; break } }
if (-not $dir) { Write-Host 'WWE 2K26\plugins folder not found. Put this bat in the WWE 2K26 folder.' -ForegroundColor Red; return }
while ($true) {
  if (Get-Process -Name 'WWE2K26_x64' -ErrorAction SilentlyContinue) {
    Write-Host 'WWE 2K26 is running. Close it, then press Enter.' -ForegroundColor Yellow; [void](Read-Host); continue
  }
  $list = @(Get-ChildItem -LiteralPath $dir -File | Where-Object { $_.Name -match '\.(asi|dlp)(\.off)?$' } | Sort-Object { $_.Name -replace '\.off$','' })
  Clear-Host
  Write-Host "Plugins in $dir" ; Write-Host ''
  for ($i = 0; $i -lt $list.Count; $i++) {
    $off = $list[$i].Name -like '*.off'
    $name = $list[$i].Name -replace '\.off$',''
    if ($off) { Write-Host ("{0,3}  OFF  {1}" -f ($i+1), $name) -ForegroundColor DarkGray }
    else      { Write-Host ("{0,3}  on   {1}" -f ($i+1), $name) -ForegroundColor Green }
  }
  Write-Host ''
  $a = Read-Host 'Number = switch that plugin off/on   R = all back on   Q = quit'
  if ($a -match '^[Qq]') { break }
  if ($a -match '^[Rr]') {
    foreach ($f in $list) { if ($f.Name -like '*.off') { Rename-Item -LiteralPath $f.FullName -NewName ($f.Name -replace '\.off$','') } }
    continue
  }
  $n = 0
  if ([int]::TryParse($a, [ref]$n) -and $n -ge 1 -and $n -le $list.Count) {
    $f = $list[$n-1]
    if ($f.Name -like '*.off') { $new = $f.Name -replace '\.off$','' } else { $new = $f.Name + '.off' }
    if (Test-Path -LiteralPath (Join-Path $dir $new)) { Write-Host "$new already exists; not renamed." -ForegroundColor Red; Start-Sleep 2 }
    else { Rename-Item -LiteralPath $f.FullName -NewName $new }
  }
}
Write-Host 'Done. Start the game to test.'
