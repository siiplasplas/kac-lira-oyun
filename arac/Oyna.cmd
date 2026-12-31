@echo off
setlocal
chcp 65001 >nul
title Kaç Lira?
cd /d "%~dp0"
if not exist "KacLira.pck" if exist "KacLira.pck.1" if exist "Birlestir.cmd" call "Birlestir.cmd"
if not exist "Guncelle.ps1" curl.exe -fsSL -o "Guncelle.ps1" "https://raw.githubusercontent.com/siiplasplas/kac-lira-oyun/main/arac/Guncelle.ps1"
if exist "Guncelle.ps1" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "Guncelle.ps1"
if not exist "KacLira.exe" goto olmadi
if not exist "KacLira.pck" goto olmadi
start "" "KacLira.exe" --rendering-method mobile --rendering-driver vulkan --fullscreen
exit /b 0
:olmadi
echo Oyun henüz inmedi. İnternetini kontrol edip bu dosyayı yeniden aç.
pause
exit /b 1
