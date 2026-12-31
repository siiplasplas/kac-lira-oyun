@echo off
setlocal
chcp 65001 >nul
title Kac Lira?
cd /d "%~dp0"
echo "%~dp0" | findstr /I /C:"AppData\\Local\\Temp" >nul && goto zipte
if not exist "KacLira.pck" if exist "KacLira.pck.1" if exist "Birlestir.cmd" call "Birlestir.cmd"
curl.exe -fsSL -m 10 -o "Guncelle.yeni" "https://raw.githubusercontent.com/siiplasplas/kac-lira-oyun/main/arac/Guncelle.ps1"
if not errorlevel 1 move /y "Guncelle.yeni" "Guncelle.ps1" >nul
if exist "Guncelle.yeni" del "Guncelle.yeni"
if exist "Guncelle.ps1" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "Guncelle.ps1"
if not exist "KacLira.exe" goto olmadi
if not exist "KacLira.pck" goto olmadi
start "" "KacLira.exe" --rendering-method mobile --rendering-driver vulkan --fullscreen
exit /b 0
:olmadi
echo Oyun henuz inmedi. Internetini kontrol edip bu dosyayi yeniden ac.
pause
exit /b 1
:zipte
echo Bu dosya zip'in icinden acildi. Zip'e sag tikla, Tumunu ayikla de, cikan klasordeki Oyna.cmd dosyasini ac.
pause
exit /b 1
