UNIVERSAL BILLING - WINDOWS EXE உருவாக்குவது எப்படி

குறிப்பு: இந்த ZIP-ல் Flutter source code உள்ளது. இங்கு நேரடியாக Windows EXE compile செய்யப்படவில்லை.

தேவையானவை:
1. Windows 10/11 64-bit PC
2. Flutter SDK 3.24 அல்லது அதற்கு மேல்
3. Flutter Windows desktop development-க்கு தேவையான Visual Studio 2022 - Desktop development with C++ workload
4. Internet connection (முதல் முறை packages download செய்ய)

செய்முறை:
1. இந்த project folder-ஐ Windows PC-ல் Extract செய்யவும்.
2. Flutter install செய்து flutter\bin-ஐ PATH-ல் சேர்க்கவும்.
3. Command Prompt திறந்து flutter doctor -v இயக்கவும். Windows toolchain error இல்லாமல் இருக்க வேண்டும்.
4. BUILD_WINDOWS_EXE.bat-ஐ double-click செய்யவும்.
5. Build வெற்றியடைந்தால் EXE மற்றும் தேவையான DLL-கள் இந்த இடத்தில் இருக்கும்:
   build\windows\x64\runner\Release\
6. அந்த Release folder முழுவதையும் மற்ற PC-க்கு copy செய்ய வேண்டும். EXE மட்டும் copy செய்தால் இயங்காது.

இந்த Phase 1-ல் உள்ளவை: Login/Owner setup, Dashboard, Business Settings, SQLite local database.
Sales, Stock, Invoice போன்ற முழு billing modules அடுத்த phases-ல் சேர்க்கப்பட வேண்டியவை.
