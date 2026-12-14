@echo off
setlocal
cd /d "%~dp0"
echo Deskflow - Windows client for Mac keyboard and mouse
echo Enter the Mac address shown in the sharing menu, e.g. 192.168.1.20
set /p "SHARE_MAC_IP=Mac IPv4: "
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; $ip=$env:SHARE_MAC_IP; $a=[System.Net.IPAddress]::Parse($ip); if ($a.ToString() -ne $ip -or $ip -notmatch '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.)') {throw 'Expected a private IPv4 address'}; $dir=Join-Path $env:USERPROFILE 'AppData\Roaming\Deskflow'; $file=Join-Path $dir 'Deskflow.conf'; if ((Test-Path $file) -or (Test-Path (Join-Path $env:ProgramData 'Deskflow\Deskflow.conf')) -or (Get-Process -Name deskflow,deskflow-core -ErrorAction SilentlyContinue)) {throw 'Existing Deskflow setup detected. Use the manual instructions.'}; $cfg=[IO.File]::ReadAllText((Join-Path (Get-Location).Path 'client.ini')).Replace('MAC_ADDRESS',$ip); [void][IO.Directory]::CreateDirectory($dir); $out=[IO.File]::Open($file,[IO.FileMode]::CreateNew); try {$data=[Text.Encoding]::UTF8.GetBytes($cfg); $out.Write($data,0,$data.Length)} finally {$out.Dispose()}; Write-Host 'Client settings created. Open Deskflow after installation and compare fingerprints.'"
if errorlevel 1 goto done
if not exist "deskflow-1.27.0-win-x64.msi" goto done
powershell.exe -NoProfile -Command "if ((Get-FileHash -LiteralPath '.\deskflow-1.27.0-win-x64.msi' -Algorithm SHA256).Hash -ne '0ca5668c4731f5477d0b189bdb11196a2ca51281985d9d8c0757bf7f3b782d64') {exit 1}"
if errorlevel 1 (
 echo Installer hash mismatch. Stopping.
 goto done
)
msiexec.exe /i "%~dp0deskflow-1.27.0-win-x64.msi"
:done
pause
