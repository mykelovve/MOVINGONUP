# Builds Install_CrashLogger.bat with CrashLogger.asi packed inside (base64).
import base64, hashlib, textwrap
asi = open('CrashLogger.asi', 'rb').read()
b64 = base64.b64encode(asi).decode()
sha = hashlib.sha256(asi).hexdigest().upper()
lines = '\n'.join(textwrap.wrap(b64, 120))
bat = r'''@echo off
rem CrashLogger 1.0 for WWE 2K26 - catches EVERY crash, with or without MatchCast.
rem  1 = install: puts CrashLogger.asi in plugins, and turns on Windows crash dumps for the game
rem  2 = remove both
rem Crash reports: WWE 2K26\plugins\CrashLogger\  (CrashLogger.log + crash-<date>.txt + .dmp)
rem Windows dumps:  Documents\WWE2K26 crash dumps\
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
$roots = @($here, (Split-Path -Parent $here), 'C:\Program Files (x86)\Steam\steamapps\common\WWE 2K26')
foreach ($lib in 'D:','E:','F:','G:') { $roots += "$lib\SteamLibrary\steamapps\common\WWE 2K26" }
$game = $null
foreach ($r in $roots) { if ($r -and (Test-Path -LiteralPath (Join-Path $r 'WWE2K26_x64.exe'))) { $game = $r; break } }
if (-not $game) { Write-Host 'WWE 2K26 folder not found. Put this bat in the WWE 2K26 folder.' -ForegroundColor Red; return }
$plug = Join-Path $game 'plugins'; $asi = Join-Path $plug 'CrashLogger.asi'
$wer = 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps\WWE2K26_x64.exe'
$dumps = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'WWE2K26 crash dumps'
Write-Host "Game: $game"; Write-Host ''
Write-Host '1 = install CrashLogger + Windows crash dumps'
Write-Host '2 = remove both'
$a = (Read-Host 'Choose 1 or 2').Trim()
if ($a -eq '1') {
  if (Get-Process -Name 'WWE2K26_x64' -ErrorAction SilentlyContinue) { Write-Host 'Close WWE 2K26 first.' -ForegroundColor Yellow; return }
  $b64 = ($s.Substring($s.IndexOf('#ASI'+'-BEGIN#') + 11, $s.IndexOf('#ASI'+'-END#') - $s.IndexOf('#ASI'+'-BEGIN#') - 11)) -replace '[^A-Za-z0-9+/=]',''
  $bytes = [Convert]::FromBase64String($b64)
  $sha = -join ([Security.Cryptography.SHA256]::Create().ComputeHash($bytes) | ForEach-Object { $_.ToString('X2') })
  if ($sha -ne '@@SHA@@') { Write-Host 'The packed plugin is damaged (checksum). Download the bat again.' -ForegroundColor Red; return }
  New-Item -ItemType Directory -Path $plug -Force | Out-Null
  [IO.File]::WriteAllBytes($asi, $bytes)
  Write-Host "installed $asi" -ForegroundColor Green
  New-Item -ItemType Directory -Path $dumps -Force | Out-Null
  New-Item -Path $wer -Force | Out-Null
  New-ItemProperty -Path $wer -Name DumpFolder -PropertyType ExpandString -Value $dumps -Force | Out-Null
  New-ItemProperty -Path $wer -Name DumpType -PropertyType DWord -Value 1 -Force | Out-Null
  New-ItemProperty -Path $wer -Name DumpCount -PropertyType DWord -Value 10 -Force | Out-Null
  Write-Host "Windows crash dumps on: $dumps" -ForegroundColor Green
  Write-Host ''
  Write-Host 'After a crash, send Claude: plugins\CrashLogger\CrashLogger.log (and the newest crash-*.txt).'
  Write-Host 'The .dmp files are only needed if Claude asks for them.'
} elseif ($a -eq '2') {
  if (Test-Path -LiteralPath $asi) { Remove-Item -LiteralPath $asi -Force; Write-Host "removed $asi" }
  if (Test-Path -LiteralPath $wer) { Remove-Item -Path $wer -Force; Write-Host 'Windows crash dumps for the game turned off' }
  Write-Host 'Done. (Old reports stay in plugins\CrashLogger and Documents\WWE2K26 crash dumps.)'
} else { Write-Host 'Nothing done.' }
return
<#
#ASI-BEGIN#
@@B64@@
#ASI-END#
#>
'''
bat = bat.replace('@@SHA@@', sha).replace('@@B64@@', lines)
open('Install_CrashLogger.bat', 'wb').write(bat.replace('\r\n', '\n').replace('\n', '\r\n').encode())
print('asi', len(asi), 'sha', sha[:16], 'bat', len(bat))
