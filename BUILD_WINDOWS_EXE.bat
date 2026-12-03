@echo off
setlocal
cd /d "%~dp0"

echo ==============================================
echo Universal Billing - Windows EXE Builder
echo ==============================================

where flutter >nul 2>nul
if errorlevel 1 (
  echo ERROR: Flutter SDK not found. Install Flutter 3.24+ and add flutter\bin to PATH.
  pause
  exit /b 1
)

flutter --version
if errorlevel 1 goto :failed

if not exist windows\CMakeLists.txt (
  echo Creating Windows desktop platform files...
  flutter create --platforms=windows,android,web --project-name universal_billing .
  if errorlevel 1 goto :failed
)

echo.
echo Getting packages...
flutter pub get
if errorlevel 1 goto :failed

echo.
echo Generating Drift database code...
dart run build_runner build --delete-conflicting-outputs
if errorlevel 1 goto :failed

echo.
echo Building Windows release...
flutter build windows --release
if errorlevel 1 goto :failed

echo.
echo BUILD SUCCESSFUL!
echo EXE and required files are in:
echo %CD%\build\windows\x64\runner\Release\
echo.
echo IMPORTANT: Distribute the entire Release folder, not only the EXE.
explorer "%CD%\build\windows\x64\runner\Release"
pause
exit /b 0

:failed
echo.
echo BUILD FAILED. Read the error shown above and fix the listed issue.
pause
exit /b 1
