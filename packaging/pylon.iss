; Installateur Windows de Pylon (Inno Setup 6). Compiler : ISCC.exe packaging\pylon.iss
#define AppName "Pylon"
#define AppVersion "0.2.1"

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
; l'Explorateur relit les associations et les icônes tout de suite
ChangesAssociations=yes

[Languages]
Name: "french"; MessagesFile: "compiler:Languages\French.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
french.OpenWith=Ouvrir avec Pylon
english.OpenWith=Open with Pylon
french.MenuTask=Ajouter « Ouvrir avec Pylon » au clic droit sur les vidéos et les musiques
english.MenuTask=Add “Open with Pylon” to the right-click menu of videos and music
french.MenuGroup=Explorateur de fichiers :
english.MenuGroup=File Explorer:
french.SetDefault=Choisir Pylon comme lecteur par défaut (ouvre les paramètres de Windows)
english.SetDefault=Choose Pylon as the default player (opens Windows Settings)
french.VideoFile=Vidéo
english.VideoFile=Video
french.AudioFile=Musique
english.AudioFile=Music
french.AppAbout=Lecteur de vidéos et de musique
english.AppAbout=Video and music player

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
Name: "openwith"; Description: "{cm:MenuTask}"; GroupDescription: "{cm:MenuGroup}"

; mise à jour : les fichiers de l'ancienne version ne restent pas (réglages et bibliothèque sont ailleurs, dans %APPDATA%\Pylon)
[InstallDelete]
Type: filesandordirs; Name: "{app}\_internal"

[Files]
Source: "dist\Pylon\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion
Source: "LICENSES.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\Pylon.exe"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\Pylon.exe"; Tasks: desktopicon

; Les mêmes formats que la bibliothèque (VIDEO_EXT et AUDIO_EXT de library.py : tests/test_settings.py vérifie qu'ils restent identiques)
#define VideoExt ".mp4 .mkv .avi .mov .webm .wmv .flv .m4v .ts .mpg .mpeg .m2ts"
#define AudioExt ".mp3 .flac .ogg .wav .m4a .aac .opus .wma"
#define Classes "Software\Classes"
#define Caps "Software\Pylon\Capabilities"
#define Rest
#define Ext
#define Kind

; un format : proposé dans « Ouvrir avec », dans les applications par défaut, et au clic droit
; (.ts désigne aussi les fichiers TypeScript : pas de ligne au clic droit pour lui)
#sub OneExt
Root: HKA; Subkey: "{#Classes}\{#Ext}\OpenWithProgids"; ValueType: string; ValueName: "Pylon.{#Kind}"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "{#Classes}\Applications\Pylon.exe\SupportedTypes"; ValueType: string; ValueName: "{#Ext}"; ValueData: ""
Root: HKA; Subkey: "{#Caps}\FileAssociations"; ValueType: string; ValueName: "{#Ext}"; ValueData: "Pylon.{#Kind}"
#if Ext != ".ts"
Root: HKA; Subkey: "{#Classes}\SystemFileAssociations\{#Ext}\shell\Pylon"; ValueType: string; ValueData: "{cm:OpenWith}"; Flags: uninsdeletekey; Tasks: openwith
Root: HKA; Subkey: "{#Classes}\SystemFileAssociations\{#Ext}\shell\Pylon"; ValueType: string; ValueName: "Icon"; ValueData: "{app}\Pylon.exe,0"; Tasks: openwith
Root: HKA; Subkey: "{#Classes}\SystemFileAssociations\{#Ext}\shell\Pylon\command"; ValueType: string; ValueData: """{app}\Pylon.exe"" ""%1"""; Tasks: openwith
Root: HKA; Subkey: "{#Classes}\SystemFileAssociations\{#Ext}\shell\Pylon"; ValueType: none; Flags: deletekey; Tasks: not openwith
#endif
#endsub
#sub NextExt
  #expr Ext = Pos(" ", Rest) > 0 ? Copy(Rest, 1, Pos(" ", Rest) - 1) : Rest
  #expr Rest = Pos(" ", Rest) > 0 ? Copy(Rest, Pos(" ", Rest) + 1) : ""
  #expr OneExt
#endsub

[Registry]
Root: HKA; Subkey: "{#Classes}\Pylon.Video"; ValueType: string; ValueData: "{cm:VideoFile}"; Flags: uninsdeletekey
Root: HKA; Subkey: "{#Classes}\Pylon.Video\DefaultIcon"; ValueType: string; ValueData: "{app}\Pylon.exe,0"
Root: HKA; Subkey: "{#Classes}\Pylon.Video\shell\open\command"; ValueType: string; ValueData: """{app}\Pylon.exe"" ""%1"""
Root: HKA; Subkey: "{#Classes}\Pylon.Audio"; ValueType: string; ValueData: "{cm:AudioFile}"; Flags: uninsdeletekey
Root: HKA; Subkey: "{#Classes}\Pylon.Audio\DefaultIcon"; ValueType: string; ValueData: "{app}\Pylon.exe,0"
Root: HKA; Subkey: "{#Classes}\Pylon.Audio\shell\open\command"; ValueType: string; ValueData: """{app}\Pylon.exe"" ""%1"""
Root: HKA; Subkey: "{#Classes}\Applications\Pylon.exe"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "Pylon"; Flags: uninsdeletekey
Root: HKA; Subkey: "{#Classes}\Applications\Pylon.exe\DefaultIcon"; ValueType: string; ValueData: "{app}\Pylon.exe,0"
Root: HKA; Subkey: "{#Classes}\Applications\Pylon.exe\shell\open\command"; ValueType: string; ValueData: """{app}\Pylon.exe"" ""%1"""
Root: HKA; Subkey: "Software\Pylon"; Flags: uninsdeletekeyifempty
Root: HKA; Subkey: "{#Caps}"; ValueType: string; ValueName: "ApplicationName"; ValueData: "Pylon"; Flags: uninsdeletekey
Root: HKA; Subkey: "{#Caps}"; ValueType: string; ValueName: "ApplicationDescription"; ValueData: "{cm:AppAbout}"
Root: HKA; Subkey: "{#Caps}"; ValueType: string; ValueName: "ApplicationIcon"; ValueData: "{app}\Pylon.exe,0"
Root: HKA; Subkey: "Software\RegisteredApplications"; ValueType: string; ValueName: "Pylon"; ValueData: "{#Caps}"; Flags: uninsdeletevalue
#expr Kind = "Video"
#expr Rest = VideoExt
#for {0; Rest != ""; 0} NextExt
#expr Kind = "Audio"
#expr Rest = AudioExt
#for {0; Rest != ""; 0} NextExt

[Run]
Filename: "{app}\Pylon.exe"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent
Filename: "ms-settings:defaultapps?registeredAppUser=Pylon"; Description: "{cm:SetDefault}"; Flags: shellexec nowait postinstall skipifsilent unchecked; Check: not IsAdminInstallMode
Filename: "ms-settings:defaultapps?registeredAppMachine=Pylon"; Description: "{cm:SetDefault}"; Flags: shellexec nowait postinstall skipifsilent unchecked; Check: IsAdminInstallMode
