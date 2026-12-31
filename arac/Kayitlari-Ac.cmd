@echo off
setlocal
chcp 65001 >nul
set "dizin=%APPDATA%\Godot\app_userdata\Kac Lira"
if exist "%dizin%\" (
    start "" explorer.exe "%dizin%"
    exit /b 0
)
echo Bu sürümün kayıtları henüz oluşmamış. Önce Oyna.cmd veya FPS-Testi.cmd ile başlat.
pause
exit /b 1
