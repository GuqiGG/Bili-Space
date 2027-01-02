cmake_minimum_required(VERSION 3.22)
project(BiliSpace VERSION 2.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
# Tap 和 zlib 用了 Qt 的内部头文件，升级 Qt 要重新编译
set(QT_NO_PRIVATE_MODULE_WARNING ON)
find_package(Qt6 6.12 REQUIRED COMPONENTS Quick Network ShaderTools Svg QuickPrivate ZlibPrivate)
qt_standard_project_setup(REQUIRES 6.12)

file(GLOB LANGUAGES RELATIVE ${CMAKE_SOURCE_DIR} CONFIGURE_DEPENDS assets/i18n/*.json)
file(GLOB_RECURSE QML_SOURCES RELATIVE ${CMAKE_SOURCE_DIR} CONFIGURE_DEPENDS qml/*.qml qml/*.js)
foreach(file ${QML_SOURCES})
    get_filename_component(name ${file} NAME)
    set_source_files_properties(${file} PROPERTIES QT_RESOURCE_ALIAS ${name})
endforeach()
set_source_files_properties(qml/Theme.qml qml/Icons.qml qml/Tunes.qml qml/home/Ahead.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_executable(Bili-Space WIN32 src/main.cpp src/app.h src/app.cpp src/curves.h src/curves.cpp src/prefs.h src/prefs.cpp src/probe.h src/probe.cpp src/framewindow.h src/hdr.cpp src/hdr.h src/news.cpp src/news.h src/memo.cpp src/memo.h src/fx.cpp src/fx.h src/framewindow.cpp src/cornercut.h src/cornercut.cpp src/shell.h src/shell.cpp src/tongue.h src/tongue.cpp src/fonts.h src/fonts.cpp
    src/api.h src/api.cpp src/account.h src/account.cpp src/vault.h src/vault.cpp src/pictures.h src/pictures.cpp src/qrcode.h src/qrcode.cpp
    src/words.h src/words.cpp src/search.h src/search.cpp src/feed.h src/feed.cpp src/preview.h src/preview.cpp src/skips.h src/skips.cpp src/livetalk.h src/livetalk.cpp src/verify.h src/verify.cpp src/update/update.h src/update/update.cpp
    src/open/open.h src/open/open.cpp src/open/plugins.h src/open/plugins.cpp src/open/door.h src/open/door.cpp src/open/market.h src/open/market.cpp
    src/net/nodes.h src/net/nodes.cpp src/net/fleet.h src/net/fleet.cpp src/net/relay.h src/net/relay.cpp
    src/download/join.h src/download/join.cpp src/download/grab.h src/download/grab.cpp src/download/downloads.h src/download/downloads.cpp
    src/mpvlib.h src/mpvlib.cpp src/glbridge.h src/glbridge.cpp src/video.h src/video.cpp src/paint/look.h src/paint/brush.h src/paint/brush.cpp src/paint/plate.h src/paint/plate.cpp src/paint/icon.h src/paint/icon.cpp src/paint/label.h src/paint/label.cpp src/paint/photo.h src/paint/photo.cpp
    src/danmaku.h src/danmaku.cpp src/dmmask.h src/dmmask.cpp src/tap.h src/tap.cpp)
if(WIN32)
    target_sources(Bili-Space PRIVATE src/app.rc)
    target_link_libraries(Bili-Space PRIVATE dwmapi dwrite user32 dbghelp crypt32 mfuuid ole32 oleaut32 windowscodecs opengl32 gdi32 d3d11 dxgi dxguid bcrypt shlwapi version)
    # 登录时的安全验证要用 WebView2。开发包和 Web_ver 共用一份（Web_ver/scripts/bootstrap.py 会下），静态库，不用多带 DLL
    set(WEBVIEW2_SDK "${CMAKE_SOURCE_DIR}/Web_ver/.tools/webview2" CACHE PATH "Extracted WebView2 NuGet SDK")
    target_include_directories(Bili-Space PRIVATE "${WEBVIEW2_SDK}/build/native/include")
    target_link_libraries(Bili-Space PRIVATE "${WEBVIEW2_SDK}/build/native/x64/WebView2LoaderStatic.lib")
endif()

# 更新程序：软件退出以后由它来换文件。不用 Qt、不依赖运行库，单独一个小文件
if(WIN32)
    add_executable(Bili-Space-Update WIN32 tools/updater/updater.cpp tools/updater/updater.rc)
    set_target_properties(Bili-Space-Update PROPERTIES MSVC_RUNTIME_LIBRARY "MultiThreaded" AUTOMOC OFF)
    target_compile_definitions(Bili-Space-Update PRIVATE UNICODE _UNICODE)
    target_compile_options(Bili-Space-Update PRIVATE /utf-8 /W4 /permissive-)
    target_link_options(Bili-Space-Update PRIVATE /MANIFESTUAC:level='asInvoker')
    target_link_libraries(Bili-Space-Update PRIVATE bcrypt shell32 user32)
    add_dependencies(Bili-Space Bili-Space-Update)
endif()

# 单文件版的外壳：tools/release.py onefile 用它
if(WIN32)
    configure_file(tools/onefile/onefile.rc.in ${CMAKE_BINARY_DIR}/onefile.rc @ONLY)
    add_executable(onefile WIN32 EXCLUDE_FROM_ALL tools/onefile/onefile.cpp ${CMAKE_BINARY_DIR}/onefile.rc)
    set_target_properties(onefile PROPERTIES MSVC_RUNTIME_LIBRARY "MultiThreaded" AUTOMOC OFF)
    target_compile_definitions(onefile PRIVATE UNICODE _UNICODE)
    target_compile_options(onefile PRIVATE /utf-8 /W4 /permissive- /EHsc)
    target_link_options(onefile PRIVATE /MANIFESTUAC:level='asInvoker')
    target_link_libraries(onefile PRIVATE bcrypt cabinet comctl32 gdi32 ole32 shell32 user32)
endif()

# 画质增强（超分、补帧）的计算着色器：编译时就转成显卡能直接用的 .cso，放进程序的资源里
if(WIN32)
    find_program(FXC fxc HINTS "$ENV{WindowsSdkVerBinPath}/x64" "C:/Program Files (x86)/Windows Kits/10/bin/10.0.26100.0/x64" REQUIRED)
    set(FRAME_CODE "")
    # 名字 源文件 要打开的开关……
    function(frame_shader name file)
        set(flags "")
        foreach(flag ${ARGN})
            list(APPEND flags /D ${flag}=1)
        endforeach()
        set(out ${CMAKE_BINARY_DIR}/frame/${name}.cso)
        add_custom_command(OUTPUT ${out} COMMAND ${FXC} /nologo /T cs_5_0 /O3 ${flags} /Fo ${out} ${CMAKE_SOURCE_DIR}/shaders/frame/${file}.hlsl DEPENDS shaders/frame/${file}.hlsl VERBATIM)
        set_source_files_properties(${out} PROPERTIES QT_RESOURCE_ALIAS ${name}.cso)
        set(FRAME_CODE ${FRAME_CODE} ${out} PARENT_SCOPE)
    endfunction()
    file(MAKE_DIRECTORY ${CMAKE_BINARY_DIR}/frame)
    frame_shader(rife-conv rife CONV)
    frame_shader(rife-conv-small rife CONV SMALL)
    frame_shader(rife-conv-picture rife CONV SMALL FROM_PICTURE)
    frame_shader(rife-conv-tile rife CONV_TILE)
    frame_shader(rife-conv-point rife CONV_POINT)
    frame_shader(rife-grow rife GROW)
    frame_shader(rife-grow-small rife GROW SMALL)
    frame_shader(rife-grow-picture rife GROW SMALL TO_PICTURE)
    frame_shader(rife-shuffle rife SHUFFLE)
    frame_shader(rife-gather rife GATHER)
    frame_shader(rife-gather-first rife GATHER FIRST)
    frame_shader(rife-advance rife ADVANCE)
    frame_shader(rife-reduce rife REDUCE)
    frame_shader(rife-merge rife MERGE)
    foreach(step SCALE SPREAD THUMB STIR POLISH COARSE FINE BLEND)
        string(TOLOWER ${step} low)
        frame_shader(basic-${low} basic ${step})
    endforeach()
    frame_shader(ravu ravu)
    file(GLOB nets RELATIVE ${CMAKE_SOURCE_DIR}/shaders/frame/anime CONFIGURE_DEPENDS shaders/frame/anime/*.hlsl)
    foreach(net ${nets})
        get_filename_component(net ${net} NAME_WE)
        frame_shader(anime-${net} anime/${net})
    endforeach()
    set(FRAME_SOURCES src/frame/gpu.h src/frame/gpu.cpp src/frame/rife.h src/frame/rife.cpp src/frame/upscale.h src/frame/upscale.cpp)
    qt_add_executable(frame-lab EXCLUDE_FROM_ALL tools/frame/lab.cpp ${FRAME_SOURCES})
    qt_add_resources(frame-lab "frame" PREFIX "/frame" BASE ${CMAKE_BINARY_DIR}/frame FILES ${FRAME_CODE})
    target_sources(Bili-Space PRIVATE ${FRAME_SOURCES} src/frame/enhancer.h src/frame/enhancer.cpp)
    set_source_files_properties(assets/ai/ravu-lite-ar-r3.lut PROPERTIES QT_RESOURCE_ALIAS ravu-lite-ar-r3.lut)
    set_source_files_properties(assets/ai/rife-v4.25-lite.json PROPERTIES QT_RESOURCE_ALIAS rife-v4.25-lite.json)
    qt_add_resources(Bili-Space "frame" PREFIX "/frame" FILES ${FRAME_CODE} assets/ai/ravu-lite-ar-r3.lut assets/ai/rife-v4.25-lite.json)
    target_link_libraries(frame-lab PRIVATE Qt6::Gui d3d11 dxgi dxguid)
    target_compile_options(frame-lab PRIVATE /utf-8 /W4 /permissive-)
endif()
if(MSVC)
    target_compile_options(Bili-Space PRIVATE /utf-8 /W4 /wd4702 /permissive-)
endif()
# 单独试合并音视频：build.ps1 -Target join-lab，tests/join.py 用它
qt_add_executable(join-lab EXCLUDE_FROM_ALL tools/join/main.cpp src/download/join.h src/download/join.cpp)
target_link_libraries(join-lab PRIVATE Qt6::Core)
if(MSVC)
    target_compile_options(join-lab PRIVATE /utf-8 /W4 /permissive-)
endif()
# 量性能、查崩溃要用的符号，单独一个 .pdb，不影响速度，也不打进安装包
if(MSVC)
    target_compile_options(Bili-Space PRIVATE /Zi /FS)
    target_link_options(Bili-Space PRIVATE /DEBUG /OPT:REF /OPT:ICF)
endif()
# 查内存问题：cmake -DBILI_ASAN=ON
option(BILI_ASAN "Build with AddressSanitizer" OFF)
if(BILI_ASAN AND MSVC)
    target_compile_options(Bili-Space PRIVATE /fsanitize=address /Zi)
    target_link_options(Bili-Space PRIVATE /DEBUG /INCREMENTAL:NO)
endif()
target_compile_definitions(Bili-Space PRIVATE BILI_VERSION="${PROJECT_VERSION}")
target_include_directories(Bili-Space PRIVATE src src/paint src/update src/open src/net src/download)

# 开发时不预编译界面，改完几秒就能跑；发布版要预编译，启动更快
option(BILI_FAST_BUILD "Skip ahead-of-time QML compilation" OFF)
if(BILI_FAST_BUILD)
    set(FAST NO_CACHEGEN)
endif()
qt_add_qml_module(Bili-Space ${FAST}
    URI BiliSpace
    VERSION 1.0
    DEPENDENCIES QtQuick
    QML_FILES ${QML_SOURCES}
    RESOURCES ${LANGUAGES} assets/settings.json assets/whats-new.json assets/open/api.js assets/search-quips.txt assets/fonts/DouyinSansBold.ttf assets/branding/bili-space-512.png)
qt_add_shaders(Bili-Space "shaders" PREFIX "/qt/qml/BiliSpace" GLSL "300es,330" HLSL 50 BATCHABLE FILES shaders/squircle.frag shaders/paint.vert shaders/paint.frag shaders/photo.vert shaders/photo.frag shaders/picture.frag shaders/dmmask.frag shaders/frost.frag shaders/cornercut.vert shaders/cornercut.frag shaders/cornershade.frag shaders/pq.vert shaders/pq.frag shaders/glow.frag shaders/fx.frag)
# 快速版能接 qmlprofiler，量界面脚本用
if(BILI_FAST_BUILD)
  target_compile_definitions(Bili-Space PRIVATE QT_QML_DEBUG)
endif()
target_link_libraries(Bili-Space PRIVATE Qt6::Quick Qt6::Network Qt6::Svg Qt6::QuickPrivate Qt6::ZlibPrivate)
