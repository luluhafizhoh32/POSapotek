@echo off
setlocal

REM Skrip build APK rilis universal PharmaPOS (Mode Lokal - tanpa API_BASE_URL)
cd /d "%~dp0"

echo === PharmaPOS: Build APK Rilis Universal (Mode Lokal) ===
call flutter clean
if errorlevel 1 exit /b 1

call flutter pub get
if errorlevel 1 exit /b 1

call flutter build apk --release --android-skip-build-dependency-validation
if errorlevel 1 exit /b 1

if not exist dist mkdir dist
copy /Y "build\app\outputs\flutter-apk\app-release.apk" "dist\PharmaPOS-v1.0.0.apk" >nul
if errorlevel 1 exit /b 1

for %%A in ("dist\PharmaPOS-v1.0.0.apk") do set "SIZE_BYTES=%%~zA"
echo.
echo === Build Berhasil ===
echo Lokasi : %~dp0dist\PharmaPOS-v1.0.0.apk
echo Ukuran : %SIZE_BYTES% bytes
endlocal
