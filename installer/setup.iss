; Inno Setup script for Battlelog Campaign Launcher.
; Built automatically by .github/workflows/release.yml when a version tag (v1.2.3) is pushed.
; Local build: build launcher\Launcher.cs into src\ first (see release.yml), then
;   "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" /DAppVersion=1.0.0 installer\setup.iss

#define AppName "Battlelog Campaign Launcher"
#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef RepoUrl
  #define RepoUrl ""
#endif
#define AppExe "{app}\Battlelog Campaign Launcher.exe"

[Setup]
AppId={{8F3C2A51-6B7E-4D2A-9C1E-5A4B3D2F1E07}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
VersionInfoVersion={#AppVersion}
VersionInfoProductName={#AppName}
VersionInfoProductVersion={#AppVersion}
VersionInfoDescription={#AppName} Setup
AppPublisher=Battlelog Campaign Launcher contributors
AppPublisherURL={#RepoUrl}
AppSupportURL={#RepoUrl}
DefaultDirName={localappdata}\Programs\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
DisableDirPage=auto
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
LicenseFile=..\LICENSE
OutputDir=..\dist
OutputBaseFilename=BattlelogCampaignLauncher-Setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName={#AppName}
SetupIconFile=..\src\app\assets\app.ico
UninstallDisplayIcon={#AppExe}

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut to the setup assistant"; GroupDescription: "Shortcuts:"

[Files]
Source: "..\src\*"; DestDir: "{app}"; Excludes: "Setup.cmd,cookie.dat,battlelog-cookie.txt,config.json,*.log"; Flags: recursesubdirs ignoreversion
Source: "..\README.md"; DestDir: "{app}\app"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}\app"; Flags: ignoreversion

[Icons]
Name: "{group}\{#AppName}"; Filename: "{#AppExe}"; WorkingDir: "{app}"; Comment: "Set up and launch the Battlefield campaigns"
Name: "{group}\Uninstall {#AppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{#AppExe}"; WorkingDir: "{app}"; Comment: "Set up and launch the Battlefield campaigns"; Tasks: desktopicon

[Run]
Filename: "{#AppExe}"; WorkingDir: "{app}"; Description: "Open the setup assistant now"; Flags: postinstall nowait skipifsilent

[UninstallDelete]
; Saved Battlelog session, options and log
Type: files; Name: "{app}\app\cookie.dat"
Type: files; Name: "{app}\app\battlelog-cookie.txt"
Type: files; Name: "{app}\app\config.json"
Type: files; Name: "{app}\app\launcher.log"
