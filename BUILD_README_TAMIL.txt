UNIVERSAL BILLING - PHASE 1 TO 7 SOURCE / WINDOWS INSTALLER

இந்த Project-ல் Windows Desktop-ஐ முதன்மை இலக்காகக் கொண்டு Flutter + SQLite Offline Billing Software source சேர்க்கப்பட்டுள்ளது. Android APK build workflow-மும் உள்ளது.

உள்ளடக்கிய முக்கிய வசதிகள்:
- Owner setup, Login, Role foundation, Business Settings
- Product add/edit/delete, SKU, Barcode, GST, price, stock
- USB/Bluetooth HID barcode scanner
- Android camera barcode scan
- POS cart, quantity change, Cash/UPI/Card/Bank payment
- Partial payment, Due collection
- Invoice history, GST calculation, 80mm print dialog
- Purchase stock receiving, Sales Return, Stock Adjustment
- Customer/Supplier master, Expenses
- Basic ledger postings and reports
- Local SQLite Backup + same-schema Restore
- GitHub Actions Windows Installer + Android APK

Windows Build செய்ய:
1. ZIP Extract செய்யவும்.
2. Flutter stable மற்றும் Dart 3.5+ install செய்து PATH-ல் சேர்க்கவும்.
3. Visual Studio 2022-ல் Desktop development with C++ workload install செய்யவும்.
4. Inno Setup 6 install செய்யவும் (Setup EXE வேண்டுமெனில்).
5. Project folder-ல் PowerShell திறந்து:
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   flutter analyze
   flutter test
   flutter build windows --release
6. BUILD_WINDOWS_EXE.bat பயன்படுத்தியும் build செய்யலாம்.
7. GitHub-ல் push செய்து Actions → Build Windows Installer இயக்கலாம்.

Android APK:
GitHub Actions → Build Android APK workflow run செய்யவும். Artifact-ல் app-release.apk கிடைக்கும்.

முக்கியம்:
இந்த சூழலில் Flutter SDK இல்லை. எனவே இங்கு Windows EXE/APK build செய்து சோதிக்க முடியவில்லை. GitHub Actions green ஆகவும், உங்கள் PC-ல் manual test முடிந்த பிறகே Live business data-க்கு பயன்படுத்தவும்.

Defender / Chrome:
Defender அல்லது Chrome எச்சரிக்கவே மாட்டாது என்று எந்த software-க்கும் உறுதி தர முடியாது. Genuine Authenticode Code Signing Certificate வாங்கி app மற்றும் installer sign செய்யவும். Security protections-ஐ disable செய்ய வேண்டாம்.

தரவு:
Windows/Android data OS application-support folder-ல் SQLite வடிவில் சேமிக்கப்படும். Backup screen மூலம் backup உருவாக்கவும். Restore செய்யும் முன் தற்போதைய data-க்கும் backup எடுக்கவும். ஒரே application schema version backup-ஐ மட்டுமே restore செய்யவும்.

இன்னும் production release-க்கு முன் செய்ய வேண்டியவை README.md மற்றும் docs/PROJECT_STATUS.md-ல் பட்டியலிடப்பட்டுள்ளன.
