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
Type: filesandordirs; Name: "{app}\vendor"
Type: filesandordirs; Name: "{app}\docs"
Type: files; Name: "{app}\README.md"
Type: files; Name: "{app}\THIRD_PARTY_NOTICES.md"
Type: files; Name: "{app}\UPDATE-SITE.md"
Type: files; Name: "{app}\main.lib"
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

#endif

[Code]
// 要换的那个程序还开着就装不了。只看这个文件夹里的：别处也开着一份（比如单文件版）不碍事，
// 以前看「有没有开着」，两种都有的人自动更新会失败。开着的程序不让别人写，借这个判断
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Target: String;
  Hold: TFileStream;
begin
  Result := '';
  Target := ExpandConstant('{app}\Bili-Space.exe');
  if not FileExists(Target) then exit;
  try
    Hold := TFileStream.Create(Target, fmOpenReadWrite or fmShareExclusive);
    Hold.Free;
  except
    Result := '请先从托盘退出 Bili-Space 再安装。';
  end;
end;
