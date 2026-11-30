# Installs the Moving Renders 4.30 fix for the 6 Nov 2026 game build into the game AND into
# every Gorilla Studio copy of the original 4.30 plugin (so Studio cannot put the original back).
# Only files that are exactly the original 4.30 are replaced; each original is kept as .430original.
$ErrorActionPreference = 'Stop'
$Patched  = '5F5AEEFEBEF4E4DE'
$Original = '43061CF2C38C3B72'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$src  = Join-Path $here 'WWE2K26_MovingRenders.dlp'
function Print([string]$p) { if (Test-Path -LiteralPath $p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.Substring(0,16) } else { '' } }
Write-Host ''
Write-Host 'Moving Renders fix for your game build (6 Nov 2026)' -ForegroundColor Cyan
Write-Host ''
if ((Print $src) -ne $Patched) { Write-Host 'The patched file next to this script is missing or damaged. Extract the whole zip first.' -ForegroundColor Red; return }
if (Get-Process -Name 'WWE2K26_x64' -ErrorAction SilentlyContinue) { Write-Host 'Close WWE 2K26 first, then run Install.bat again.' -ForegroundColor Red; return }

# Find the game: default Steam folder plus every Steam library listed in libraryfolders.vdf.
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

$targets = @()
foreach ($g in $games) { $targets += (Join-Path $g 'Plugins\WWE2K26_MovingRenders.dlp') }
# Gorilla Studio's own copies of the plugin (the ones it copies back into the game).
$search = @("$env:USERPROFILE\Downloads", "$env:USERPROFILE\Desktop", "$env:USERPROFILE\Documents", "$env:LOCALAPPDATA\GorillaStudio", "$env:LOCALAPPDATA\Programs")
foreach ($s in $search) {
  if (-not (Test-Path -LiteralPath $s)) { continue }
  Get-ChildItem -LiteralPath $s -Recurse -Filter 'WWE2K26_MovingRenders.dlp' -ErrorAction SilentlyContinue |
    Where-Object { $_.DirectoryName -match '\\(engine\\)?plugin$' } | ForEach-Object { $targets += $_.FullName }
}

$done = 0
foreach ($t in ($targets | Select-Object -Unique)) {
  $now = Print $t
  if ($now -eq $Patched) { Write-Host ('Already fixed:  ' + $t) -ForegroundColor Green; $done++; continue }
  if ($now -ne $Original) {
    if ($t -like '*\WWE 2K26\Plugins\*') { Write-Host ('Skipped (not Moving Renders 4.30 - tell Claude): ' + $t) -ForegroundColor Yellow }
    continue   # other Studio versions keep their own plugin
  }
  $item = Get-Item -LiteralPath $t
  $item.IsReadOnly = $false
  if (-not (Test-Path -LiteralPath "$t.430original")) { Copy-Item -LiteralPath $t -Destination "$t.430original" }
  Copy-Item -LiteralPath $src -Destination $t -Force
  if ((Print $t) -eq $Patched) { Write-Host ('Fixed:          ' + $t) -ForegroundColor Green; $done++ } else { Write-Host ('FAILED:         ' + $t) -ForegroundColor Red }
}
Write-Host ''
$gamePlugin = Join-Path $games[0] 'Plugins\WWE2K26_MovingRenders.dlp'
if ((Print $gamePlugin) -eq $Patched) {
  Write-Host 'DONE. The game now loads the fixed Moving Renders.' -ForegroundColor Green
  Write-Host 'Start the game, play a 1v1: GorillaRenders\_status.txt should say "game version: OK".'
} else {
  Write-Host 'The game''s Plugins folder is NOT fixed. Send Claude a screenshot of this window.' -ForegroundColor Red
}
Write-Host 'Originals are kept next to each file as WWE2K26_MovingRenders.dlp.430original.'
Write-Host 'If you install a NEW Gorilla Studio version later, just run Install.bat again.'
