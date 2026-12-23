; Installateur Windows de Pylon (Inno Setup 6). Compiler : ISCC.exe packaging\pylon.iss
#define AppName "Pylon"
#define AppVersion "0.2.0"

[Setup]
AppId={{6E1C5B1A-7C3D-4F0B-9A55-2B0D3E7A9F41}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Pylon
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
OutputDir=Output
OutputBaseFilename=Pylon-Setup-{#AppVersion}
SetupIconFile=pylon.ico
UninstallDisplayIcon={app}\Pylon.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64compatible
ArchitecturesAllowed=x64compatible
DisableProgramGroupPage=yes

[Languages]
Name: "french"; MessagesFile: "compiler:Languages\French.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
french.AssocVideos=Ouvrir les vidéos (mp4, mkv, avi, mov, webm) avec Pylon
english.AssocVideos=Open videos (mp4, mkv, avi, mov, webm) with Pylon
french.AssocGroup=Associations :
english.AssocGroup=File associations:

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
Name: "assoc"; Description: "{cm:AssocVideos}"; GroupDescription: "{cm:AssocGroup}"; Flags: unchecked

; mise à jour : les fichiers de l'ancienne version ne restent pas (réglages et bibliothèque sont ailleurs, dans %APPDATA%\Pylon)
[InstallDelete]
Type: filesandordirs; Name: "{app}\_internal"

[Files]
Source: "dist\Pylon\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion
Source: "LICENSES.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\Pylon.exe"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\Pylon.exe"; Tasks: desktopicon

[Registry]
Root: HKA; Subkey: "Software\Classes\Pylon.Video"; ValueType: string; ValueData: "Vidéo Pylon"; Flags: uninsdeletekey; Tasks: assoc
Root: HKA; Subkey: "Software\Classes\Pylon.Video\DefaultIcon"; ValueType: string; ValueData: "{app}\Pylon.exe,0"; Tasks: assoc
Root: HKA; Subkey: "Software\Classes\Pylon.Video\shell\open\command"; ValueType: string; ValueData: """{app}\Pylon.exe"" ""%1"""; Tasks: assoc
Root: HKA; Subkey: "Software\Classes\.mp4\OpenWithProgids"; ValueType: string; ValueName: "Pylon.Video"; ValueData: ""; Flags: uninsdeletevalue; Tasks: assoc
Root: HKA; Subkey: "Software\Classes\.mkv\OpenWithProgids"; ValueType: string; ValueName: "Pylon.Video"; ValueData: ""; Flags: uninsdeletevalue; Tasks: assoc
Root: HKA; Subkey: "Software\Classes\.avi\OpenWithProgids"; ValueType: string; ValueName: "Pylon.Video"; ValueData: ""; Flags: uninsdeletevalue; Tasks: assoc
Root: HKA; Subkey: "Software\Classes\.mov\OpenWithProgids"; ValueType: string; ValueName: "Pylon.Video"; ValueData: ""; Flags: uninsdeletevalue; Tasks: assoc
Root: HKA; Subkey: "Software\Classes\.webm\OpenWithProgids"; ValueType: string; ValueName: "Pylon.Video"; ValueData: ""; Flags: uninsdeletevalue; Tasks: assoc

[Run]
Filename: "{app}\Pylon.exe"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent
