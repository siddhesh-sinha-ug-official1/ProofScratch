; Inno Setup 6 installer script for ProofScratch (Windows x64)
; Builds a single-file per-user installer (no UAC admin prompt required) that
; upgrades in place while preserving user progress in %APPDATA%\ProofScratch.

#ifndef AppVersion
  #define AppVersion "1.3.1"
#endif

#ifndef StageDir
  #define StageDir "..\dist\proofscratch-windows-x64"
#endif

#ifndef OutputDir
  #define OutputDir ".."
#endif

#ifndef OutputBaseName
  #define OutputBaseName "proofscratch-windows-x64-setup"
#endif

[Setup]
AppId={{9A7F4D1C-6E2B-4F81-A8C3-2D5B7E914C01}
AppName=ProofScratch
AppVersion={#AppVersion}
AppVerName=ProofScratch {#AppVersion}
AppPublisher=ProofScratch Contributors
AppPublisherURL=https://github.com/siddhesh-sinha-ug-official1/ProofScratch
AppSupportURL=https://github.com/siddhesh-sinha-ug-official1/ProofScratch/issues
AppUpdatesURL=https://github.com/siddhesh-sinha-ug-official1/ProofScratch/releases
DefaultDirName={localappdata}\Programs\ProofScratch
DefaultGroupName=ProofScratch
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
LicenseFile=..\LICENSE
SetupIconFile=..\app\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\proofscratch_app.exe
OutputDir={#OutputDir}
OutputBaseFilename={#OutputBaseName}
Compression=lzma2/normal
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#StageDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\ProofScratch"; Filename: "{app}\proofscratch_app.exe"
Name: "{autodesktop}\ProofScratch"; Filename: "{app}\proofscratch_app.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\proofscratch_app.exe"; Description: "{cm:LaunchProgram,ProofScratch}"; Flags: nowait postinstall skipifsilent
