#define MyAppName "StockFlow Pro"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "Pavitra Moradiya"
#define MyAppExeName "inventory_app.exe"

[Setup]
AppId={{8D79BFE2-1234-4567-89AB-CDEF12345678}}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}

DefaultDirName={autopf64}\{#MyAppName}
DefaultGroupName={#MyAppName}

OutputDir=Output
OutputBaseFilename=StockFlowPro_Setup

Compression=lzma2
SolidCompression=yes
WizardStyle=modern

PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

CreateAppDir=yes
DisableProgramGroupPage=no
DisableDirPage=no
DisableReadyMemo=no
DisableWelcomePage=no

VersionInfoVersion=1.0.0.0
VersionInfoCompany={#MyAppPublisher}
VersionInfoDescription={#MyAppName}
VersionInfoCopyright=Copyright © 2026 Pavitra Moradiya

Password=jivi@pavi

UninstallDisplayIcon={app}\{#MyAppExeName}

SetupLogging=yes

; Uncomment if you have an icon
; SetupIconFile=C:\Users\admin\OneDrive\Desktop\my app\StockFlowPro\logo.ico

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create Desktop Shortcut"; GroupDescription: "Additional Icons:"; Flags: unchecked

[Files]
Source: "C:\Users\admin\OneDrive\Desktop\my app\StockFlowPro\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; \
Description: "Launch {#MyAppName}"; \
Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: filesandordirs; Name: "{app}"