@echo off
setlocal
chcp 65001 >nul
title Kaç Lira? FPS testi
set "dizin=%APPDATA%\Godot\app_userdata\Kac Lira"
set "rapor=%dizin%\fps-raporu.txt"
if not exist "%~dp0KacLira.exe" goto eksik
if not exist "%~dp0KacLira.pck" goto eksik
if not exist "%rapor%" goto basla
move /y "%rapor%" "%rapor%.onceki" >nul
if errorlevel 1 goto erisim
:basla
echo Test lobiyi, kapıyı ve salonu kendi gezecek.
echo Bitene kadar oyun penceresini önde tut, tuşlara basma.
start "" /wait "%~dp0KacLira.exe" --verbose --rendering-method mobile --rendering-driver vulkan --fullscreen -- --kare-testi --fps-raporu
if errorlevel 1 goto hata
if not exist "%rapor%" goto hata
findstr /B /C:"Rota " "%rapor%" >nul
if errorlevel 1 goto hata
echo.
findstr /B /C:"KareDeneme" /C:"Rota " /C:"100 ms" /C:"Tüm rota" /C:"Başlangıç " "%rapor%"
echo.
echo Rapor "%rapor%"
start "" explorer.exe /select,"%rapor%"
pause
exit /b 0
:eksik
echo Oyun bu klasörde yok. Önce Oyna.cmd ile bir kez aç.
goto son
:erisim
echo Önceki rapor taşınamadı. Dosyayı kapatıp tekrar dene.
goto son
:hata
echo Bu test geçerli bir ölçüm üretmedi.
echo Kayıt klasöründeki en yeni takilma-*.txt dosyasını paylaş.
if exist "%dizin%\" start "" explorer.exe "%dizin%"
:son
pause
exit /b 1
