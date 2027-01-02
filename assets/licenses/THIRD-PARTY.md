# 第三方组件

Bili-Space 自有的代码和资产按根目录的 LICENSE 和 LICENSE-NO-CLAUDE.md。下面这些按它们各自的许可，许可原文在同一个文件夹里。

| 组件 | 许可 | 来源 |
|---|---|---|
| Qt 6.12.1（Qt6*.dll 和 qml、平台插件） | LGPL-3.0（LGPL-3.0.txt、GPL-3.0.txt） | 官方编好的原版，没改过。源码 https://download.qt.io/official_releases/qt/6.12/6.12.1/ |
| libmpv（libmpv-2.dll，LGPL 版，里面有 FFmpeg） | LGPL-2.1 或更新（LGPL-2.1.txt） | 没改过。源码 https://github.com/mpv-player/mpv/tree/ec8b33a694 ，编译脚本和其他组件的源码出处 https://github.com/zhongfly/mpv-winbuild |
| ANGLE（libEGL.dll、libGLESv2.dll） | BSD（angle.LICENSE） | Electron v43.10.1 官方发布包 |
| WebView2 Loader | webview2.LICENSE | Microsoft |
| Microsoft Visual C++ 运行库（msvcp140*.dll、vcruntime140*.dll） | Microsoft Visual Studio 许可条款里的可再分发文件 | Microsoft |
| DirectX Shader Compiler（dxcompiler.dll、dxil.dll） | University of Illinois / Microsoft | https://github.com/microsoft/DirectXShaderCompiler |
| 抖音美好体 | SIL OFL 1.1（DouyinSans.OFL.txt） | https://github.com/bytedance/fonts |
| RIFE 4.25 lite | MIT（rife.LICENSE、vs-rife.LICENSE） | https://github.com/hzwer/Practical-RIFE |
| Anime4K | MIT（anime4k.LICENSE） | https://github.com/bloc97/Anime4K |
| RAVU-Lite-AR r3 | LGPL-3.0（ravu.LICENSE） | https://github.com/bjin/mpv-prescalers ，转成 HLSL 的版本在本仓库 shaders/frame/ravu.hlsl |

Qt 和 libmpv 都是单独的 DLL，可以换成你自己编的同版本。
