; Inno Setup script untuk membuat installer WorshipDesk (FR-001).
; Build aplikasi terlebih dahulu:  flutter build windows --release
; Lalu kompilasi skrip ini dengan Inno Setup (iscc installer\worshipdesk.iss).

#define AppName "WorshipDesk"
#define AppVersion "0.1.0"
#define AppExe "worshipdesk.exe"
#define BuildDir "..\build\windows\x64\runner\Release"

[Setup]
AppId={{B4C0F1E2-7A55-4D5E-9E0B-3F7D2A6C1E10}
AppName={#AppName}
AppVersion={#AppVersion}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
OutputDir=output
OutputBaseFilename=WorshipDesk-Setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
WizardStyle=modern

[Files]
Source: "{#BuildDir}\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Tasks]
Name: "desktopicon"; Description: "Buat shortcut di Desktop"; Flags: unchecked

[Run]
Filename: "{app}\{#AppExe}"; Description: "Jalankan {#AppName}"; Flags: nowait postinstall skipifsilent
