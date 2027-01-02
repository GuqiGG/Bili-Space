# 编译重制版：powershell -ExecutionPolicy Bypass -File tools/build.ps1 [-Fast] [-Deploy]
param([string]$Mpv = $(if ($env:BILI_MPV_DIR) { $env:BILI_MPV_DIR } else { 'D:\Dev\mpv\mpv-dev-lgpl-x86_64-20261228-git-ec8b33a694' }), [string]$Qt = $(if ($env:BILI_QT) { $env:BILI_QT } else { 'D:\Dev\Qt\6.12.1\msvc2022_64' }), [switch]$Deploy, [switch]$Fast, [switch]$Asan, [string]$Target)
$root = Split-Path $PSScriptRoot -Parent
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
if (-not $vs) { throw '没有找到 Visual Studio 编译工具' }
# 把 vcvars 设好的环境搬进来
cmd /c "`"$vs\VC\Auxiliary\Build\vcvars64.bat`" >nul && set" | ForEach-Object { if ($_ -match '^([^=]+)=(.*)$') { Set-Item "env:$($matches[1])" $matches[2] } }
# 中文版的编译器按控制台的编码说话，ninja 只认 UTF-8；对不上的话改了头文件不会重编
try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch {}
$cmake = "$vs\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe"
$ninja = "$vs\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja\ninja.exe"
$out = if ($Asan) { 'build-asan' } elseif ($Fast) { 'build-fast' } else { 'build' }
Push-Location $root
try {
    if (-not (Test-Path $out/build.ninja)) { & $cmake -S . -B $out -G Ninja "-DCMAKE_MAKE_PROGRAM=$ninja" -DCMAKE_BUILD_TYPE=Release "-DCMAKE_PREFIX_PATH=$Qt" "-DBILI_FAST_BUILD=$(if ($Fast -or $Asan) { 'ON' } else { 'OFF' })" "-DBILI_ASAN=$(if ($Asan) { 'ON' } else { 'OFF' })"; if ($LASTEXITCODE) { throw '配置失败' } }
    if ($Target) { & $cmake --build $out --target $Target } else { & $cmake --build $out }; if ($LASTEXITCODE) { throw '编译失败' }
    if ($Deploy) { New-Item -ItemType Directory -Force dist | Out-Null; Copy-Item "$out/Bili-Space.exe" dist -Force; if (-not (Test-Path dist/libmpv-2.dll) -or (Get-Item dist/libmpv-2.dll).Length -ne (Get-Item "$Mpv/libmpv-2.dll").Length) { Copy-Item "$Mpv/libmpv-2.dll" dist -Force }; & "$Qt\bin\windeployqt.exe" --qmldir qml --no-translations --no-system-d3d-compiler --no-opengl-sw --skip-plugin-types qmltooling,generic,networkinformation --release dist/Bili-Space.exe; if ($LASTEXITCODE) { throw '打包失败' } }
    "Built: $root\$out\Bili-Space.exe"
} finally { Pop-Location }
