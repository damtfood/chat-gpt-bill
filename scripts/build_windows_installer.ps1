$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

if (!(Get-Command flutter -ErrorAction SilentlyContinue)) {
  throw 'Flutter SDK was not found. Install Flutter and add flutter\bin to PATH.'
}

flutter config --enable-windows-desktop
if (!(Test-Path 'windows/CMakeLists.txt')) {
  flutter create --platforms=windows,android,web --project-name universal_billing .
}
flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
dart run build_runner build --delete-conflicting-outputs
if ($LASTEXITCODE -ne 0) { throw 'Drift code generation failed.' }
flutter analyze
if ($LASTEXITCODE -ne 0) { throw 'flutter analyze failed.' }
flutter test
if ($LASTEXITCODE -ne 0) { throw 'flutter test failed.' }
flutter build windows --release
if ($LASTEXITCODE -ne 0) { throw 'Windows release build failed.' }

$iscc = @(
  "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
  "$env:ProgramFiles\Inno Setup 6\ISCC.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (!$iscc) { throw 'Install Inno Setup 6 before creating the installer.' }
& $iscc '/DMyAppVersion=0.2.0' 'installer/UniversalBilling.iss'
if ($LASTEXITCODE -ne 0) { throw 'Installer creation failed.' }
Write-Host 'SUCCESS: dist\Universal-Billing-Setup-x64.exe'
