; Installateur de RLC (Inno Setup 6.7).  1) python moteur.py  2) cargo build --release (dans app)  3) ISCC.exe setup\rlc.iss
#define V GetVersionNumbersString("..\app\target\release\rlc.exe")
#define AppVersion Copy(V, 1, RPos(".", V) - 1)

[Setup]
; propre à RLC, à ne jamais changer : c'est lui qui fait qu'une mise à jour remplace l'ancienne version
AppId={{FD1546C4-466F-44C6-8BBF-2F0D324F2A56}
AppName=RLC
AppVersion={#AppVersion}
AppVerName=RLC {#AppVersion}
AppPublisher=RLC
VersionInfoVersion={#V}
VersionInfoDescription={cm:About}
DefaultDirName={autopf}\RLC
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=Output
OutputBaseFilename=RLC-Setup-{#AppVersion}
SetupIconFile=..\brand\rlc.ico
UninstallDisplayIcon={app}\rlc.exe
UninstallDisplayName=RLC
; aussi serré que possible : un seul bloc, et un dictionnaire plus grand que l'ensemble des fichiers
Compression=lzma2/ultra64
SolidCompression=yes
LZMAUseSeparateProcess=yes
LZMADictionarySize=131072
LZMANumFastBytes=273
; les dates gardent la liste des modules de VLC valable dans tous les fuseaux horaires
TimeStampsInUTC=yes
ChangesAssociations=yes
CloseApplications=yes
DisableProgramGroupPage=yes
DisableWelcomePage=no
DisableReadyPage=yes
; la langue de Windows, sans poser la question
ShowLanguageDialog=no
WizardStyle=modern dark hidebevels
WizardBackColor=#0b0f16
WizardImageFile=images\cote.png
WizardImageBackColor=#0b0f16
WizardSmallImageFile=images\logo.png
WizardSmallImageBackColor=#0b0f16

[Languages]
Name: "french"; MessagesFile: "compiler:Languages\French.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Messages]
french.WelcomeLabel1=Bienvenue dans RLC
french.WelcomeLabel2=Ce programme installe RLC {#AppVersion}, un lecteur de vidéos et de musique.%n%nTout est compris : rien d'autre à installer ni à télécharger.
english.WelcomeLabel1=Welcome to RLC
english.WelcomeLabel2=This will install RLC {#AppVersion}, a player for your videos and music.%n%nEverything is included: nothing else to install or download.
french.FinishedHeadingLabel=RLC est prêt
english.FinishedHeadingLabel=RLC is ready
french.FinishedLabel=RLC est installé et se trouve dans le menu Démarrer.
english.FinishedLabel=RLC is installed. You can find it in the Start menu.
french.ClickFinish=
english.ClickFinish=

[CustomMessages]
french.About=Lecteur de vidéos et de musique
english.About=Video and music player
french.OpenWith=Ouvrir avec RLC
english.OpenWith=Open with RLC
french.MenuTask=Ajouter « Ouvrir avec RLC » au clic droit sur les vidéos et les musiques
english.MenuTask=Add “Open with RLC” to the right-click menu of videos and music
french.Shortcuts=Raccourcis :
english.Shortcuts=Shortcuts:
french.SetDefault=Choisir RLC comme lecteur par défaut (ouvre les paramètres de Windows)
english.SetDefault=Choose RLC as the default player (opens Windows Settings)
french.VideoFile=Vidéo
english.VideoFile=Video
french.AudioFile=Musique
english.AudioFile=Music

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:Shortcuts}"
Name: "openwith"; Description: "{cm:MenuTask}"; GroupDescription: "{cm:Shortcuts}"

; mise à jour : le moteur est remplacé en entier (réglages et bibliothèque sont ailleurs, dans %APPDATA%\RLC)
[InstallDelete]
Type: filesandordirs; Name: "{app}\vlc"

[Files]
Source: "..\app\target\release\rlc.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\vlc\*"; DestDir: "{app}\vlc"; Flags: recursesubdirs ignoreversion
Source: "licenses\*"; DestDir: "{app}\licenses"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\RLC"; Filename: "{app}\rlc.exe"; Comment: "{cm:About}"
Name: "{autodesktop}\RLC"; Filename: "{app}\rlc.exe"; Tasks: desktopicon

; les mêmes formats que RLC (VIDEO et AUDIO de main.rs)
#define VideoExt ".mp4 .mkv .avi .mov .webm .wmv .flv .m4v .mpg .mpeg .ts .m2ts .mts .3gp .ogv .vob .asf .divx .f4v .mxf .rmvb .rm"
#define AudioExt ".mp3 .flac .wav .ogg .opus .m4a .aac .wma .aiff .ape .ac3 .mka"
#define Classes "Software\Classes"
#define Caps "Software\RLC\Capabilities"
#define Rest
#define Ext
#define Kind
; un format : proposé dans « Ouvrir avec », dans les applications par défaut, et au clic droit
; (.ts désigne aussi des fichiers de code : pas de ligne au clic droit pour lui)
#sub OneExt
Root: HKA; Subkey: "{#Classes}\{#Ext}\OpenWithProgids"; ValueType: string; ValueName: "RLC.{#Kind}"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "{#Classes}\Applications\rlc.exe\SupportedTypes"; ValueType: string; ValueName: "{#Ext}"; ValueData: ""
Root: HKA; Subkey: "{#Caps}\FileAssociations"; ValueType: string; ValueName: "{#Ext}"; ValueData: "RLC.{#Kind}"
#if Ext != ".ts"
Root: HKA; Subkey: "{#Classes}\SystemFileAssociations\{#Ext}\shell\RLC"; ValueType: string; ValueData: "{cm:OpenWith}"; Flags: uninsdeletekey; Tasks: openwith
Root: HKA; Subkey: "{#Classes}\SystemFileAssociations\{#Ext}\shell\RLC"; ValueType: string; ValueName: "Icon"; ValueData: "{app}\rlc.exe,0"; Tasks: openwith
Root: HKA; Subkey: "{#Classes}\SystemFileAssociations\{#Ext}\shell\RLC\command"; ValueType: string; ValueData: """{app}\rlc.exe"" ""%1"""; Tasks: openwith
Root: HKA; Subkey: "{#Classes}\SystemFileAssociations\{#Ext}\shell\RLC"; ValueType: none; Flags: deletekey; Tasks: not openwith
#endif
#endsub
#sub NextExt
  #expr Ext = Pos(" ", Rest) > 0 ? Copy(Rest, 1, Pos(" ", Rest) - 1) : Rest
  #expr Rest = Pos(" ", Rest) > 0 ? Copy(Rest, Pos(" ", Rest) + 1) : ""
  #expr OneExt
#endsub
#sub OneKind
Root: HKA; Subkey: "{#Classes}\RLC.{#Kind}"; ValueType: string; ValueData: "{cm:{#Kind}File}"; Flags: uninsdeletekey
Root: HKA; Subkey: "{#Classes}\RLC.{#Kind}\DefaultIcon"; ValueType: string; ValueData: "{app}\rlc.exe,0"
Root: HKA; Subkey: "{#Classes}\RLC.{#Kind}\shell\open\command"; ValueType: string; ValueData: """{app}\rlc.exe"" ""%1"""
  #expr Rest = Kind == "Video" ? VideoExt : AudioExt
  #for {0; Rest != ""; 0} NextExt
#endsub

[Registry]
Root: HKA; Subkey: "{#Classes}\Applications\rlc.exe"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "RLC"; Flags: uninsdeletekey
Root: HKA; Subkey: "{#Classes}\Applications\rlc.exe\DefaultIcon"; ValueType: string; ValueData: "{app}\rlc.exe,0"
Root: HKA; Subkey: "{#Classes}\Applications\rlc.exe\shell\open\command"; ValueType: string; ValueData: """{app}\rlc.exe"" ""%1"""
Root: HKA; Subkey: "Software\RLC"; Flags: uninsdeletekeyifempty
Root: HKA; Subkey: "{#Caps}"; ValueType: string; ValueName: "ApplicationName"; ValueData: "RLC"; Flags: uninsdeletekey
Root: HKA; Subkey: "{#Caps}"; ValueType: string; ValueName: "ApplicationDescription"; ValueData: "{cm:About}"
Root: HKA; Subkey: "{#Caps}"; ValueType: string; ValueName: "ApplicationIcon"; ValueData: "{app}\rlc.exe,0"
Root: HKA; Subkey: "Software\RegisteredApplications"; ValueType: string; ValueName: "RLC"; ValueData: "{#Caps}"; Flags: uninsdeletevalue
#expr Kind = "Video"
#expr OneKind
#expr Kind = "Audio"
#expr OneKind

[Run]
Filename: "{app}\rlc.exe"; Description: "{cm:LaunchProgram,RLC}"; Flags: nowait postinstall skipifsilent
Filename: "ms-settings:defaultapps?registeredAppUser=RLC"; Description: "{cm:SetDefault}"; Flags: shellexec nowait postinstall skipifsilent unchecked; Check: not IsAdminInstallMode
Filename: "ms-settings:defaultapps?registeredAppMachine=RLC"; Description: "{cm:SetDefault}"; Flags: shellexec nowait postinstall skipifsilent unchecked; Check: IsAdminInstallMode

[Code]
// Désinstalleur de Pylon ; vide si Pylon n'est pas là.
function Pylon: String;
begin
  if RegQueryStringValue(HKA, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{6E1C5B1A-7C3D-4F0B-9A55-2B0D3E7A9F41}_is1', 'InstallLocation', Result) then Result := AddBackslash(Result) + 'unins000.exe';
  if not FileExists(Result) then Result := '';
end;
// Pylon laisse la place à RLC : il est désinstallé avant l'installation, sans rien demander. Sa bibliothèque et ses réglages restent.
function PrepareToInstall(var NeedsRestart: Boolean): String;
var Old: String; Code, I: Integer;
begin
  Result := '';
  Old := Pylon;
  if Old = '' then Exit;
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/IM Pylon.exe', '', SW_HIDE, ewWaitUntilTerminated, Code);
  if Exec(Old, '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART', '', SW_HIDE, ewWaitUntilTerminated, Code) then
    for I := 1 to 60 do if FileExists(Old) then Sleep(250);
end;
