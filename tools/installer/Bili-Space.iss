; 重制版的安装包，由 tools/release.py 调用。AppId 和安装位置跟旧版一样，装上去就是直接替换旧版
#ifndef AppVersion
  #error AppVersion is required
#endif
[Setup]
#ifdef TestInstall
AppId=Bili-Space-Native-Isolated-Test
AppName=Bili-Space Native Test
Uninstallable=no
#else
AppId={{E049D014-909D-475F-916F-3912759BB78A}
AppName=Bili-Space
AppMutex=BiliSpaceNative
#endif
OutputBaseFilename=Bili-Space-{#AppVersion}-Setup
AppVersion={#AppVersion}
AppSupportURL=https://github.com/GuqiGG/Bili-Space/issues
AppUpdatesURL=https://github.com/GuqiGG/Bili-Space/releases
DefaultDirName={localappdata}\Programs\Bili-Space
DefaultGroupName=Bili-Space
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir={#OutputDir}
#ifndef TestInstall
SetupIconFile={#SourceDir}\assets\bili-space.ico
LicenseFile={#SourceDir}\LICENSE
#endif
UninstallDisplayIcon={app}\Bili-Space.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
DisableProgramGroupPage=yes
CloseApplications=no
RestartApplications=no

[Languages]
Name: "zhcn"; MessagesFile: "ChineseSimplified.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

#ifndef TestInstall
[Tasks]
Name: desktopicon; Description: "{cm:CreateDesktopIcon}"; Flags: unchecked

[InstallDelete]
; 旧版（WebView2）留下的文件。用户的设置和登录在别的地方，不受影响
Type: filesandordirs; Name: "{app}\assets"
Type: filesandordirs; Name: "{app}\runtime"
Type: filesandordirs; Name: "{app}\qml"
Type: files; Name: "{app}\WebView2Loader.dll"
#endif

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

#ifndef TestInstall
[Icons]
Name: "{group}\Bili-Space"; Filename: "{app}\Bili-Space.exe"
Name: "{autodesktop}\Bili-Space"; Filename: "{app}\Bili-Space.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\Bili-Space.exe"; Description: "{cm:LaunchProgram,Bili-Space}"; Flags: nowait postinstall skipifsilent

[Code]
function InitializeSetup(): Boolean;
begin
  // 旧版开着时换不了文件
  Result := FindWindowByClassName('BetterBiliSpace') = 0;
  if not Result then
    SuppressibleMsgBox('请先从托盘退出 Bili-Space 再安装。', mbInformation, MB_OK, IDOK);
end;
#endif
