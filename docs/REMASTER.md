# 重制版

用 C++ 和 Qt 6 重写的 Bili-Space，界面不再经过网页。线上的 WebView2 版在 [Web_ver](../Web_ver/)，两边互不影响。

## 做到哪了

| 部分 | 状态 |
|---|---|
| 窗口：无边框、拉伸、贴边、系统阴影、Mac 那种大圆角 | 做好了；圆角只在 Windows 11，最大化、全屏、贴边分屏时是直角 |
| 顶栏：导航、分区、搜索框、收藏夹、消息未读数 | 做好了 |
| 登录：扫码、密码、短信、多账号切换、头像卡片 | 做好了。微信、QQ、微博、Google、Facebook 登录见下面 |
| 公告：打开时和每 3 小时看一次 `bili.gvqi.top/news`，每条弹一次，设置里能再看 | 做好了，格式见 `Web_ver/docs/NEWS.md` |
| 更新：检查、下载、校验、退出时安装、马上重启安装、停用旧版 | 做好了，用真的安装包装到临时文件夹测过；还没有真的发布过 |
| 开放接口：JS 插件、本机接口 | 做好了，见 [OPEN.md](OPEN.md) |
| 专栏首页、视频笔记、番剧下载、充电、投票、预约、抽奖、关注分组、签名公告、置顶、批量取消关注和收藏、图片右键和放大、软件内网页、Toy、第三方登录 | 做好了；都只用假数据测过，没用真账号发过。视频笔记里有图片或时间标签的只能看 |
| HDR10、HLG、杜比视界、HDR Vivid | 选了 HDR 画质、Windows 里也开着 HDR 时按 HDR 显示，超分和补帧也行；没开时转成普通画面，显示器不支持的不列出来。亮度用已知亮度的测试片量过。HDR Vivid 只按它的底层画面放，自带的动态数据没用上 |
| 杜比全景声 | 能放，设置里打开；混成双声道或多声道，不直通给功放 |
| 插件市场：搜索、安装、更新、举报、上传、删除 | 做好了；要服务端更新以后才能上传 |
| 设置：17 页，深色和浅色 | 界面做好了，能改能存 |
| 首页：网页那一排分区（能关）、推荐、九种大卡片、悬停预览、过滤、换一换、壁纸 | 做好了；预览没有弹幕，会动的横幅只显示静态图 |
| 搜索：历史、联想、综合、视频、番剧、影视、直播、专栏、用户，排序、筛选、翻页 | 做好了。没登录时分类接口会要验证，见下面 |
| 个人主页：主页、动态、投稿（视频、图文、搜索）、合集和系列、收藏、追番追剧、关注、粉丝、隐私设置 | 做好了；换头图、列表样式、音频都有；头图上传要大会员，没用真账号试过 |
| 动态：关注的人发的、分类、只看一个人、正在直播、发动态（标题、话题、图片、@、表情、仅自己可见、定时）、转发、评论、点赞、投票、预约、举报、置顶、删除 | 做好了；发起投票、预约、转发抽奖见下面 |
| 历史记录：按时间分段、分类、筛选、搜索、批量删除、清空、停止记录，格子和列表两种样式 | 做好了 |
| 稍后再看：筛选、搜索、排序、整份播放、删除、清除已看完、复制和移动到收藏夹 | 做好了 |
| 消息：回复我的、@我的、收到的赞（详情、不再通知）、系统通知、私信（聊天、发图、表情、撤回、置顶、免打扰、拉黑、举报、收起没关注的人）、消息设置、屏蔽词 | 做好了；客服会话、自动回复、应援团的退出和成员没做 |
| 精选：滑动切换、提前准备下一条、弹幕、点赞投币收藏三连、评论面板、清屏、顶栏自动收起、清晰度、省流 | 做好了 |
| 视频页：播放、清晰度、倍速、弹幕、分 P 和合集、点赞投币收藏关注、接着上次看、自动连播、画中画、分享 | 做好了；有右下角小窗和代码弹幕（模式 9）；模式 8 是 Flash 时代的，网页也放不了 |
| 评论：在视频下面或者右栏（设置里二选一），最热最新、楼中楼、回复树、表情、图片、赞踩、发布、传图、@ 找人、转发到动态、删除、拉黑、举报 | 做好了；笔记评论、投票、「我的评论」没做 |
| 番剧和电影：播放页（选集、花絮、追番、评分、看不了时的说明）、六个频道页、索引、新番时间表 | 做好了；新热推荐自动放预览，卡片停一会儿也放|
| 分区：热门、排行榜和三十个分区 | 做好了 |
| 专栏和图文动态：正文、目录、赞投币收藏分享、评论 | 做好了；投票和预约卡片点了开浏览器 |
| 直播：首页、分区、关注的人、直播间、弹幕、发弹幕、清晰度、线路、全屏、送礼、包裹、粉丝牌、表情、点赞、观众榜、小窗 | 做好了；礼物特效、醒目留言都有；上舰和充值在软件里开 B站自己的页面付款 |
| 超分、补帧：NVIDIA RTX、动画模型、通用模型，AI 补帧、光流，左右对比、原尺寸、播放信息 | 做好了 |
| 自动跳过恰饭片段，可以撤销 | 做好了 |
| 下载：视频页选清晰度和字幕，下载任务页批量下分 P、合集；多连接、续传、合并 | 做好了；番剧不能下 |
| 线程撕裂者：播放和下载同时用几个节点，测速、选线路 | 做好了；直播没用 |
| 快捷键、界面缩放（最大化时自动放大）、托盘、老板键 | 做好了 |
| 字幕、声音平衡、前方高能、弹幕样式、全屏动画、磨砂、首页预加载、省内存、悬浮设置面板、剪贴板提示、UP 更新通知 | 做好了 |
| 十三种语言 | 旧版有的话都有译文；重制版新加的常用话只有英文，其他外语先显示英文，繁体和粤语自动转字，剩两百多句基本看不到的没译 |
| 视频坞：切换、关闭、最大化时横放和收成细线、直播间 | 做好了；同一时间只放一个视频 |
| 拉黑管理、我的评论、反馈 | 做好了；反馈发到 `bili.gvqi.top/feedback`，连不上换 `ntfy.gvqi.top` |

设置表里的每一项都接上了。

## 编译

需要 Visual Studio 2022 编译工具和 Qt 6.12.1（MSVC2022 x64）。Qt 默认在 `D:\Dev\Qt\6.12.1\msvc2022_64`，别的位置用环境变量 `BILI_QT` 指定。

Qt 换了位置或者重装过 Visual Studio 后，要用 `cmake --fresh` 重新配置。`aqt` 3.3.0 装不了 6.12（文件夹名拼错），照官方清单自己下：`https://download.qt.io/online/qtsdkrepository/windows_x86/desktop/qt6_6121/qt6_6121_msvc2022_64/`，要 win64 本体、qtshadertools、qtimageformats，清单核对 sha256、每个包核对 sha1；下得慢就从清华镜像下，校验值仍取官方的。

播放用 libmpv 的 LGPL 版，来自 zhongfly/mpv-winbuild，默认在 `D:\Dev\mpv` 下面，别的位置用 `build.ps1 -Mpv 文件夹` 指定。程序启动后才去加载 `libmpv-2.dll`：先找程序旁边，再找环境变量 `BILI_MPV`。`-Deploy` 会把它一起放进 `dist`，约 100 MB。直接跑 `build-fast` 里的程序要自己设 `BILI_MPV`。

```powershell
powershell -ExecutionPolicy Bypass -File tools/build.ps1 -Fast     # 平时改界面用，十几秒，输出在 build-fast
powershell -ExecutionPolicy Bypass -File tools/build.ps1 -Deploy   # 正式版，放进 dist，双击就能开
powershell -ExecutionPolicy Bypass -File tools/build.ps1 -Asan     # 查内存错误
```

`dist` 里的程序开着的时候不能 `-Deploy`。

## 代码在哪

- `src/`：窗口（`framewindow`）、设置存取（`prefs`）、动画曲线（`curves`）、测试入口（`probe`）。
- `src/verify`：登录时的安全验证框。
- `src/api`：和 B站服务器说话的唯一出口。`src/account`：登录、多账号、资料、未读数。`src/vault`：加密。`src/pictures`：图片下载和缓存。`src/qrcode`：二维码。
- `src/feed`：首页推荐的数据、过滤和排列。`src/preview`：悬停预览，用 Windows 自带的解码器。`qml/home`：首页的界面。
- `qml/controls`：开关、滑块、下拉框、文字这些基础件。`qml/header` 是顶栏，`qml/panels` 是弹出面板，`qml/settings` 是设置。
- `assets/settings.json`：每一页设置有哪些行、默认值是什么。加一项设置改这里，不用写界面。
- `shaders/squircle.frag`：圆角。

第一次启动会从旧版的 `%LOCALAPPDATA%\BetterBiliSpace\settings.json` 读一次设置，只读不写。之后存在自己的 `%LOCALAPPDATA%\Bili-Space Native\settings.json`。

## 登录

- 账号存在 `%LOCALAPPDATA%\Bili-Space Native\accounts.json`。Cookie 用 Windows 自带的加密（DPAPI），换电脑或换 Windows 用户就打不开。加密失败时不保存，不会明文写盘。
- Cookie 只在 C++ 里，QML 拿不到。QML 读数据用 `Account.get("/x/...", 参数, (data, error) => ...)`，换了账号以后旧请求不会再回来。
- 扫码登录用单独的一个 `Api`，加新账号时不影响正在用的账号。密码和短信也用它。
- 密码登录的顺序和网页一样：`/x/passport-login/captcha` 要验证参数 → 用户自己过验证 → `web/key` 拿公钥和一段随机字 → 随机字接上密码，用 RSA（PKCS#1 v1.5）加密 → `web/login`。短信是 `web/sms/send` 和 `web/login/sms`，前一个要先过验证。密码不存盘，关掉窗口就清空。
- 登录接口的 `status` 不是 0，说明密码没错、但 B站还要验证手机。这时打开它给的 `url`（B站自己的页面），等登录 Cookie 出现就收回来。手机版页面 372 宽正好，电脑版要 1106 宽，卡片会放大、网页整页缩小。
- 验证（极验）是网页脚本，原生画不了，所以 `src/verify` 临时开一个系统的 WebView2，只在验证时用，用完进程就退、临时文件删掉，平时不占内存。只许待在验证页，不许跳走、下载、开新窗口；无痕。验证一律由用户自己做，不代做、不绕过。
- WebView2 是在窗口还藏着时建的，会以为自己没露面，一个点都不画。露面时 `put_IsVisible` 要关一下再开。测试窗口压在最底下时它也不画，测试里用 `WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS` 关掉这个判断。
- WebView2 的开发包和旧版共用 `Web_ver/.tools/webview2`（`Web_ver/scripts/bootstrap.py` 会下），链接的是静态库，不用多带 DLL。许可在 `assets/licenses`。
- 图片一律用 `Picture`，按显示大小要小图，不带 Cookie，只收 B站图床的地址。

## 更新

- `src/update` 查两份清单（`bili.gvqi.top` 和 GitHub），规则和旧版一样，取新的那份。只认清单里固定格式的地址，跳转每一步都核对主机名。
- 看四个地方：旧版也在看的 `windows-x64.json`，和只给重制版的 `remaster-x64.json`，各有网站和 GitHub 两份，取版本最高的。内测时只写 `remaster` 那份，旧版用户收不到。`python tools/release.py manifest remaster` 做安装包、写清单；提交推送、GitHub 上有同版本的 Release 以后才生效。自己的网站上没有这份时，从 GitHub 那份读。
- 下载断了接着下；下完算 SHA-256，不对就删。小更新退出时装；大更新弹窗问；标了必须更新的，不更新不能用，断网重开也记得。
- 换文件的是 `tools/updater`（Bili-Space-Update.exe）：不用 Qt、不带运行库。先复制到数据文件夹再开，它再核对一遍安装包，等软件退了才装，装完看 `assets/app-info.json` 里的版本号对不对。装的时候又点开软件，软件会马上退出，装好由它来打开。
- 单文件版：先 `build.ps1 -Target onefile`，再 `python tools/release.py onefile`。（旧版还缩在托盘里时，外壳会先请它退出，再换成新的）外壳（`tools/onefile`）后面接着压缩好的整个文件夹，第一次打开解到 `%LOCALAPPDATA%\Bili-Space\app`，以后直接开。里面那份自己更新过、比外壳新，就不会被退回去；旧的还开着换不了，就先开旧的。测试是 `python tests/onefile.py 单文件.exe`。
- 打包给人试用：编好正式版和外壳以后 `python tools/pack.py 输出文件夹`，出文件夹、压缩包和单文件，都在空 PATH 下试开过。
- 做安装包：`python tools/release.py stage` 整理 `dist`，`python tools/release.py setup` 出安装包和清单要填的几项。AppId 和旧版一样，装上去直接替换旧版，也能接住旧版的自动更新。
- 正式发布：`python tools/publish.py 准备`、`草稿`、`公开`、`清单`，一步一步来。最后一步把更新清单写到 `master`，老客户端从那儿读。
- 从网页版自动更新过来要注意：网页版的更新程序用「隐藏窗口」方式打开新版，所以 `FrameWindow::appear` 会自己再显示一次；微软的 C++ 运行库要放进包里，别人电脑上不一定有；安装脚本只看要装的文件夹里的程序开没开着。账号从 `%LOCALAPPDATA%\BetterBiliSpace\accounts50.json` 接过来（`Account::inherit`）。
- 放在 `Loader` 里、外壳没写大小的部件，根上不能用 `parent.width`：外壳跟着它走，会互相缩到没有。

## 下载和多线路

- `src/net/nodes`：B站放视频的 13 个节点和测速记录。同一个文件换个域名就能从别的节点拿（只对 `/upgcxcode/` 的地址），签名不认域名。记录存 `nodes.json`，每六小时少信一半，半天作废。
- `src/net/fleet`：把一个文件切成块，同时从几个节点取。规则：范围必须写全（`bytes=起-止`，不然节点回 403）；开头一块两个节点一起出发；忙的节点按比例加时间；没测过的节点同时最多试三块；没有新块可派时，落在慢节点手里的块交给快的再取一份，谁先到用谁。只有每个节点都连着几轮一个字节没给才算失败。
- `src/net/relay`：播放用的那一头。libmpv 的 `stream_cb` 读 `bili://编号`，提前准备 8 MB。它失败了再退回一条条地址试。
- `src/download`：`grab` 取到硬盘，旁边的 `.json` 记哪些块有了；`join` 把 B站的碎片式 MP4 两个合成一个普通 MP4，只搬数据不重新编码，AVC、HEVC、AV1 都行；`downloads` 是队列，一个一个下。没下完的放在保存的文件夹里（`.video.part`、`.audio.part`），下好就删。不存下载地址。
- 实测一个 13.8 MB 的视频：没有测速记录 0.9 秒，有记录 0.5 秒（以前没有「救慢块」那条规则时要 10.7 秒）。

## 开放接口

说明在 [OPEN.md](OPEN.md)。改的时候注意：插件和界面在同一条线程，跑插件代码都要走 `Plugins::guarded`，不然死循环会卡住软件；命令的参数和结果只用 JSON 传，插件引擎和界面引擎的对象不能混用；新加「能改的步骤」时在 `api.js` 的 `steps` 里写上说明，没有插件时要一点代价都没有（先问 `wrapped`）。

## 首页

- 对界面来说 `Feed` 是一行一行的，每行 `cells` 里有几张卡片。只有看得见的几行会真的画出来，加载下一页只动变了的行。
- 推荐每 12 个一页。前 7 个以后插一张大卡片，之后每 3 个插一张，按 直播、番剧、国创、综艺、课堂、电影、电视剧、纪录片、漫画 轮流来。广告不显示，但是照样占一个数，间隔才和旧版一样。
- 番剧这类接口要先有访客 Cookie（`buvid3`）。`Account::ready` 会先打开一次 B站首页拿到它，和浏览器一样。
- B站页面的卡片用普通圆角（`Plate` 和 `Picture` 加 `plain: true`），客户端自己的面板用连续曲线。
- 标题折行要像网页那样能从英文中间断开、标点不跑到行首，靠 `Feed::breakable` 在能断的地方塞零宽空格。
- 卡片上悬停才用得到的东西放进 `Loader`，鼠标上来再建。一屏几十个的小图标用 `Glyph`，不用 `Icon`。
- 预览视频要 `platform=html5` 的地址，Windows 的解码器才能直接读。
- 看过的视频、UP 主粉丝数、横幅地址存在 `feed.json`。

## 视频页

- `src/video` 的 `VideoView` 放视频，`src/glbridge` 让 mpv 用 OpenGL 画到一张和 Qt 共用的 D3D11 贴图上，画面不经过内存。显卡不支持时退回 mpv 的软件渲染。
- 要等画布准备好再 `loadfile`，不然只有声音没有画面。
- `src/danmaku` 每 6 分钟取一段弹幕，每条先在后台线程画成一张图，再按平滑过的播放时间摆位置。图按两倍精度画：横着移动时总停在半个像素上，一倍的图会糊。黑体没有粗体字形，照浏览器的办法描一圈；三种描边就是网页的三种 `text-shadow`。
- 智能防挡：`src/dmmask` 按段下载 B站算好的 `.webmask`（十秒一段，gzip 压着一帧帧 SVG，黑的是背景），换成贴图给 `shaders/dmmask.frag`，弹幕画到人身上就不显示。不是每个视频都有，没有时开关是灰的。
- 历史弹幕要登录：先问这个月哪几天有，再按天取一整份，和平时的六分钟一段不是同一个接口。
- 画中画时弹幕和遮罩一起搬到小窗；换窗口以后画好的图用不了，要重新画。
- 投币弹窗的 22 娘和 33 娘从 B站的服务器取，不放进仓库和安装包。
- 音量是 0 到 200，100 以上记在「音量增益」里，和旧版一样。网页的音量是线性的，libmpv 是三次方，`video.cpp` 的 `loudness` 负责换算。
- 播放器里的文字照网页的原文，不要自己编。查原文的办法：打开网页版，看它加载的脚本里的中文。
- 清晰度按显卡能硬解的格式选，先 AV1，再 HEVC，再 H.264。线路打不开会换备用的，都不行才报错。没登录 B站最高给 480P。
- `qml/video/Stage` 是播放器本身，网页全屏和全屏时整个搬到窗口最上层；`VideoPage` 是整页。
- 画中画是 `qml/video/Pip.qml`，把同一个 `VideoView` 搬到小窗里。libmpv 一份视频同时只能画在一个窗口，所以新窗口要等旧窗口放手，画布换了以后还要把 `vid` 关一下再开，不然只有声音。
- 小窗什么时候关：画面真的落到主窗口（`landed`）才关。画面刚落进小窗就点返回时，会有一条过期的消息，`VideoView` 会核对窗口再认，不然小窗关早了，画面卡在里面，主窗口一直黑。`tests/video.py pips` 专门反复开关。
- 见过一次没重现的崩溃：第二次开关小窗那两秒里，画图线程在 `dxgi` 交画面时崩了。之后来回开关了两百多次没再出现，原因没找到。测试时崩溃会打出偏移和外来模块，再遇到先看那个。
- 窗口大圆角：窗口是按像素透明的，底色在 `stage` 里铺，`CornerCut`（`src/cornercut.cpp`）盖在最上面把四个角擦成透明。混合方式是「目标乘以透明度」，只画四个 32 像素的小方块，不用整窗口遮罩。新加的窗口底层东西别忘了自己铺底色。
- 圆角外的阴影：叫系统按直角画（`DWMWCP_DONOTROUND`），四个角缺的由 `cornershade.frag` 补。别改回系统圆角：各版本 Windows 的圆角大小不一样，阴影对不上，浅色背景上会露一圈亮边。
- 系统阴影、贴边、拖边改大小都靠窗口的 `WS_CAPTION | WS_THICKFRAME`，在 `FrameWindow` 收到 `SurfaceCreated` 时就要套上。放在 `exposeEvent` 里不行：刚打开时它不来，要改过一次大小才来，之前就一直没有阴影。边框要往上边伸 1 像素，不然圆角旁边露出一截白线。自动测试的窗口待在最底层，要拍窗口外面的阴影就设环境变量 `BILI_LOUD`。
- 点击一律用自己的 `Tap`（`src/tap.h`），不用 `TapHandler`。Qt 会把同一下点击发给这个位置上所有的 `TapHandler`，上面盖着菜单、垫着 `MouseArea` 也照样发，点「系统消息」时下面的视频就被打开了。`Tap` 按下时先看上面有没有盖着接收点击的东西（`MouseArea`、列表、输入框），有就不理。所以弹窗底下都要垫一个 `MouseArea`。`tests/cover.py` 把弹窗挨个点一遍。
- 搜索的请求、解析、历史、联想都在 `src/search.cpp`，界面在 `qml/search/`。历史存在 `searches.json`，最多 20 条；联想停 180 毫秒才问，最多 8 条，这些数都是旧版的。
- 搜索「综合」不选排序时用 `/x/web-interface/wbi/search/all/v2`，其余都用 `/x/web-interface/wbi/search/type`，和网页一样。后一个没登录时 B站常常不给结果，只回一个 `v_voucher`，意思是要先做真人验证。我们不伪造浏览器特征去绕，页面上照实说，给「在浏览器里打开」。
- 搜索结果每页只显示六行，接口多给的藏起来，下一页用 `dynamic_offset` 从藏起来的那条接着要，所以总页数跟窗口宽度有关。`step` 记着第一页显示了几条，翻页时窗口变宽也不会漏。
- 搜索页的标签比旧版往下让了 16 像素，是用户要的，别照旧版改回去。
- 搜索里每换一次标签、排序、页码都算一步历史，后退能回去。看过的结果留五分钟，后退时不再去要。
- 控件的属性不能叫 `data`：QML 里它是放子控件的地方，叫了这个名字整页都不画。
- 接口给的标题是网页代码，命中的字夹在 `<em>` 里。`Search::plain` 换成 U+E000、U+E001，`HitText` 再上色，标题里真有 `<b>` 也不会被当成代码。
- 快捷键在 `Stage` 的 `Keys.onPressed`，照网页「快捷键说明」那张表做，说明写在 `HotkeyPanel`，两处要一起改。点到输入框外面时，`Main` 的 `pressedAt` 会把键盘还给播放器，不然空格会打进输入框。
- 整个窗口的快捷键（Ctrl+W、Ctrl+T、Ctrl+1–9、F5、Alt+←→、Ctrl+加减和滚轮）在 `Shell`（`src/shell.cpp`）里，窗口收到按键的第一时间就看，焦点在哪儿都管用。做什么写在 `Main` 的 `pressedKey`。
- 打开过的视频记在 `Main` 的 `films`（最多九个），Ctrl+1–9 用。画面只有一个，切过去是重新打开再跳到上次的位置，不是同时开着几个。直播间也算。
- 视频坞在 `qml/dock`：`VideoDock` 管放哪儿、什么时候出来，`DockBar` 是那一条，弹簧参数和尺寸照旧版 `dock55.hpp`。窗口外面那条是单独的透明窗口，不拿焦点；最大化或者右边放不下时画在主窗口里。它不跟着界面缩放变大小。自动测试时要先 `dockPut` 才出来。
- 界面缩放改的是 Qt 自己的全局倍数（`QHighDpiScaling::setGlobalFactor`，私有接口），等于换到一块缩放不同的屏幕，所以字和画面都不糊。升级 Qt 时要看它还在不在。窗口小时最多放大到宽 760、高 520 还放得下。Ctrl+滚轮直接改设置里的「窗口缩放」，重启还在。
- 窗口底下系统默认垫着一张底图，会从我们的圆角外面透出来：有的电脑上是黑的，系统重画标题栏时是浅蓝的。`main.cpp` 里用 `QT_QPA_DISABLE_REDIRECTION_SURFACE` 让系统不垫，`tests/corners.py` 在后面垫一块绿窗口查这个。因此不能用 GDI 往主窗口上画东西。
- 语言在 `src/tongue.cpp`，`Label` 画的时候才换。别人写的内容（标题、名字、评论）要写 `raw: true`，不然碰巧和界面词一样时会被翻译。新加的译文写在 `assets/i18n/语言-extra.txt`，跑 `python tools/book.py` 变成 json；`python tools/words.py en` 列出还没译的。
- 声音平衡：libmpv 里挂 `astats` 量响度，`VideoView::level` 每 0.1 秒算一次该加减多少，用 `af-command` 改 `volume`。算法照旧版。
- 首页预加载（`Ahead.qml`）只备着最近停过的一个：信息和播放地址存着等视频页来拿，开头两块画面由 `Relay::warm` 先取，打开时接着用同一条连接。
- 放大动画（`qml/panels/Launch.qml`）：全屏、网页全屏、宽屏和直播间共用。先把整个窗口拍一张垫在原处，窗口铺满以后四周透明，播放器的实时纹理从原来的框长过去；退出时先缩回去，最后才换回窗口。记位置要抄一份数字，直接存 `rect` 属性会跟着变。
- 送礼接口是 `/xlive/revenue/v2/gift/sendGoldMultiUser` 和 `sendBagMultiUser`，参数照直播页的脚本。只有点了卡片上的「投喂」才会送，满一百元再问一次。自动测试只对假服务器送，绝不要拿真账号试。
- HDR（`src/hdr.cpp`）：正在放 HDR 画质、Windows 里又开着 HDR 时，主窗口才换成 scRGB 输出，放完就换回来（`Hdr::turn` 在渲染线程上重建交换链）。显示器不支持的，清晰度菜单里不列 HDR。界面的颜色都是 sRGB 编码，所以 HDR 输出时整个界面先画进 16 位的一层（`Main.qml` 的 `skin`），最后由 `shaders/glow.frag` 换成线性、乘上系统里「SDR 内容亮度」那个数。视频由 libmpv 画成 PQ、BT.2020 放进 10 位纹理（`target-trc`、`target-prim`、`target-peak`），`shaders/pq.frag` 换成「扩展 sRGB」：1.0 是普通白，更亮的大于 1。杜比视界的逐镜头数据 libmpv 会用上。`BILI_HDR=200,1000` 可以不管显示器把整条路走一遍。
- 软件里开的网页（`src/verify.cpp` 的 `browse`、`qml/site/SitePage.qml`）：漫画、课堂、活动、社区中心、新歌热榜、充电、Toy。它是盖在界面上面的一个系统小窗口，有浮层压到它时换成刚拍的图。只准 `bilibili.com` 的 https；点到视频、主页这些回软件自己的页面。登录资料每次打开时放进去、关掉时清掉，存档（`site-web`）留着。网页没有焦点时浏览器不给全屏。
- 微信、QQ、微博登录：打开 B站登录页，替用户点那个图标，扫码和确认由用户自己来。
- 图片右键：`Main.artAt` 从最上面往下找点中的 `Picture`，有面板盖着就不算。GIF 要先存成临时文件才能循环放（`qml/controls/Film.qml`）。
- 投票、预约、抽奖先在 B站建好拿到编号，再挂到动态上：投票和抽奖是文字里的一段（类型 4、3），预约是 `attach_card`。
- 批量取消关注一个一个来，隔 0.4 秒，出错就停。
- 按住 → 0.3 秒是倍速，暂停着就先放起来，松手接着放；提示（`RateHint`）和暂停的小电视（`PauseMark`，B站图床的 `play.svg`）都直接出现、直接消失，照官方播放器。
- 顶上有任务栏或状态栏时，Qt 会让无边框窗口每最大化一次、还原就往下掉一截，由 `FrameWindow::mend` 改回来。
- 窗口的位置、大小、最大化存在 `window.json`；窗口要全部建好再显示，不然界面里写的默认大小会盖掉它。
- 插件市场（`src/open/market.cpp`）和旧版共用一台服务器，代码在 `Web_ver/plugin-server`。两边的插件不通用，靠 `for=remaster` 分开：旧客户端不带这个，看不到重制版的；重制版只显示标了 `remaster` 的。服务端回的 `supports` 里没有 `remaster` 就不让上传，不然会混进旧版的市场。上传者的钥匙存在 `market-key.bin`，和旧版的不是同一把。
- 关窗口默认缩进托盘（设置里能改成直接退出）。真要退出时走 `QCoreApplication::quit()`，`Leaver` 会记下来，`onClosing` 就不拦了。缩在托盘里时再点一次图标，靠一个叫 `BiliSpaceNative.Show` 的事件把它叫出来，不会开第二个。
- 视频加载的小电视是 `LoadMark`，启动画面是 `Splash`，自动测试时不放启动画面。
- 控制栏上的菜单没有渐显，网页就是直接出现、直接消失的，别加动画。控制栏自己有 0.2 秒的渐隐。
- 控制栏的小框用 `StageMenu`，打开时挂到 `popLayer`，原因写在那个文件开头。
- 前进后退记在 `Main.qml` 的 `past` 和 `ahead`。分 P 的视频编号一样，比较是不是同一个视频要连 `cid` 一起比。

## 超分和补帧

代码在 `src/frame`，着色器在 `shaders/frame`（编译时用 `fxc` 转成 `.cso` 放进资源）。只在 Windows 上有，界面用的显卡驱动要支持 WGL_NV_DX_interop，不支持时播放器上没有这两个按钮。

- `Enhancer` 自己开一条线程和一块 D3D11 设备，和界面那块分开，算得再重也不会卡住界面。渲染线程把 libmpv 画好的画面拷进共享贴图（`feed`），工作线程先超分再补帧，按屏幕刷新的时刻排队；界面每次画的时候只取现在该显示的那张（`pick`）。两边用共享栅栏（`ID3D11Fence`）说明写到哪、读到哪，谁也不等谁。
- 界面每画一次就是过了一次刷新，`pick` 里的钟每次正好走一格，实际画的时刻只拿来慢慢校准。直接用当时的时间挑画面会一张显示两次、下一张跳过。
- 补帧要先看到后面一张，所以画面晚 0.12 秒显示，声音用 libmpv 的 `audio-delay` 推迟同样多。`video-timing-offset` 调再大，libmpv 也最多提前一帧交画面，靠它不够。进度和弹幕用的时间要减去这段（`behind`）。
- 重复帧先看整张的平均差别，再一块一块看（`basic.hlsl` 的 `STIR`）：背景不动、只有鼠标或小人在动时平均值看不出来，扔掉就会一跳一跳。测试在 `tests/asks.py still`。
- 第一次用 AI 补帧，驱动要现编，先给一份没优化好的，慢几百倍，会把整块显卡占住好几秒。`Warmer` 在另一块设备上从小到大先跑热，期间照常放原来的画面。驱动按尺寸分开编，加新的内部尺寸时那里也要加。测「第一次」要把程序改个新文件名再跑，不然驱动有缓存。
- libmpv 的 `render.h` 说 `target_time` 是微秒，实际给的是纳秒。
- 暂停时 libmpv 还会再交来一张，不能马上显示，不然画面会往前跳一下。暂停着跳进度时，等 `PLAYBACK_RESTART` 来了再显示新的那张（`reveal`）。
- NVIDIA 超分用 D3D11 视频处理器加驱动的扩展（写法和 mpv、Chromium 一样），输入可以直接是 RGBA。用之前先画一张小图，开和不开各一遍比一比：一样就说明 NVIDIA App 里没打开「RTX 视频增强」，改用通用模型并写在播放信息里。和旧版不同，它可以和补帧一起开。
- 超分最后都有一步 `POLISH`（`shaders/frame/basic.hlsl`），在要显示的大小上提细节。画面比片源小时（窗口里看 1080P、2K 屏看 4K）不用放大，只做这一步；以前这时什么都不算，开了和没开一样。
- 动画模型是 Anime4K（MIT）：`tools/frame/anime4k.py` 从旧版的 WebGPU 包转成 HLSL，生成的文件不要手改。通用模型是 RAVU（LGPL-3.0），`shaders/frame/ravu.hlsl` 和 `assets/ai/ravu-lite-ar-r3.lut` 单独放，可以单独替换。
- AI 补帧是 RIFE 4.25 lite（MIT），全部自己写的计算着色器，不带推理库。网络在缩小的画面上找运动（360P 到 720P，按显卡算力自动挑），再用原尺寸的两张画面合成。RTX 5070 上补一张 1.5 到 3.5 毫秒，旧版约 13 毫秒：中间结果改用半精度、4 个通道一组，每层的输入直接在小尺寸上取样，不再先拼出整张大图。
- 权重放在 exe 的资源段（`src/app.rc` 里的 `RIFE`），用到才读进内存。
- 重复帧（60 帧的文件里其实是 20 帧）用 48×27 的亮度缩略图认，换镜头也靠它。片源真实细节（文件是 1080P，画面其实是 540P 放大来的）用频谱认，先缩回去再放大。门槛都是旧版实测出来的。
- `ComPtr` 不能放进 `QHash`：它的取地址会把自己清空。
- 实测（RTX 5070，210 Hz 屏，画面 2460×1384）：1080P60 片源，RTX 超分加 AI 补帧，上限 240 时每次刷新一张，上限 120 时每秒 105 张；内存比不开多 40 MB 左右，CPU 没变。

不开软件单独试一张图：`build.ps1 -Fast -Target frame-lab`，用法写在 `tools/frame/lab.cpp` 开头。

## 频道、分区、专栏、直播、精选

- 首页横幅下面那排分区是 `qml/home/ChannelBar.qml`，开关是「显示网页分区导航栏」。每档宽度的列数、高度、字号照网页的样式表；网页在国外打开没有这一排，要量的话得换地方。没做的几个（公益、超高清、活动、课堂、社区中心、新歌热榜、专栏）开浏览器。
- 新页面都登记在 `Main.qml` 的 `desks` 里：要有 `what`（现在看的是什么）、`offset`、`open(what, y)`、`reload()`，去哪里、后退、重复点、顶栏刷新都走同一套，不用再加判断。
- 各处要打开的地址都交给 `Main.outside()`：番剧、专栏（`/opus/`、`/read/cv`）、直播间、私信在软件里开，其余才开浏览器。
- `qml/controls/Endless.qml` 是一直往下加的格子墙，只画看得见的几行，同一批格子循环用。格子里用 `parent.at` 知道自己是第几个。
- 频道（`qml/channel`）：番剧、国创用 `/pgc/page/web/v3`，电影、纪录片、综艺、电视剧用 `/pgc/page/web/v2`，两边字段名不一样，在 `ChannelPage.make` 里统一。网页上只有番剧和国创是新样式，电影那几个还是老样式、窄窗口会被切掉，所以六个都用新样式。「正在热播」取排行榜接口里带横版封面的那份；网页上那一栏是哪个接口没找到。
- 分区（`qml/zone`）：`/x/web-interface/region/feed/rcmd`，编号是新分区的（1005 动画、1008 游戏……），`display_id` 当页码。
- 专栏（`qml/opus`）：网页已经把专栏都搬到 `/opus/`。老的 cv 编号先用 `/x/polymer/web-dynamic/v1/detail?type=64&rid=` 换成动态编号，再要 `/opus/detail`。`/x/article/view` 不登录会报 -509，不用它。
- 直播（`qml/live`、`src/livetalk`）：弹幕走 B站的加密 WebSocket，帧和包自己解，没有多带 Qt 的 WebSockets 模块。`getDanmuInfo`、`getInfoByRoom`、`second/getList` 不签名会回 -352，改用不用签名的 `/room/v1/Danmu/getConf`、`/room/v1/Room/get_info`、`/room/v3/area/getRoomList`。游客看到的名字是打了码的，B站就是这么给的。离开直播间就停，不在后面偷偷放。
- `DanmakuLayer` 的 `streaming` 是给直播用的：来一条 `pop` 一条。屏幕上的每条都指着原来的那份，所以要留着（`m_passing`），不能用完就扔。
- 精选（`qml/reel`）：两个 `Reel` 轮着用，后面那个提前要好下一条、停在第一帧，滑过来就能放；滑完把旧的放掉，同时最多两个 libmpv。「省流模式」不提前准备。顶栏收在窗口上边外面，鼠标碰到最上沿才下来。屏蔽的 UP 主和标题屏蔽词在这里也算数（`Feed.unwanted`）。点赞投币收藏的数字先在界面上加（`bumps`），失败再减回去。按住 → 快进，F 全屏，回车写弹幕，窗口最小化就停、还原接着放。
- 压在卡片上面的小按钮（比如一排卡片两头的箭头）用 `MouseArea` 的 `onClicked`，不要 `MouseArea` 加 `Tap`：`MouseArea` 会把点击吃掉，`Tap` 收不到。

## 个人主页

- 外壳是 `qml/space/SpacePage.qml`：头图、标签栏、关注拉黑、稍后再看、播放全部。每个标签一个文件，从 `desk` 拿数据和办事；标签文件要有 `load()`，要往下滚接着来的再给一个 `more()`。
- 现在看的是什么都在 `what` 里（mid、tab、sub、order、page、word、folder、group……）。换任何一个都是一步历史，后退回到原来的位置。
- 标签文件里有叫 `page` 的属性，所以 `SpacePage` 里要写 `desk: body.desk`，写 `desk: page` 会拿错。
- 上面那排粉丝数、播放数是舍掉零头，不四舍五入；「合集和系列」的数字是 `channel` 加 `season_num`。
- 投稿列表 `/x/space/wbi/arc/search` 没登录时常常要真人验证（-352），这时名字、头像、代表作、合集照样显示，投稿那块说明原因，不去绕。太频繁（-799）等 1.5 秒补问一次。
- 隐私设置改了马上提交 `/x/space/privacy/modify`。键名前面带 `!` 的是反着记的。
- 头像、名字都走 `window.visitSpace(mid, tab)`。右上角头像听设置「点头像进关注列表」，关掉就进主页；账号卡片里的头像名字总是进主页。

## 动态

- 页面是 `qml/moments/MomentsPage.qml`。设置「关注动态卡片」开着是一行几张、同一行一样高（和旧版一样），关掉是网页的三栏单列。个人主页的动态、搜一个人的动态用的是同一套 `MomentList`。
- `MomentList` 管要数据，`MomentFlow` 管排版，`Moment` 是一条，`MomentBody` 是里面的内容（转发时自己套自己）。`MomentDesk` 是盖在页面上的浮层：表情、@、话题、菜单、弹窗，还有真正去发、去转、去删的函数，两个页面各放一个。
- 只画屏幕附近的几条，滚走的拆掉、留着高度；点过赞、展开过记在 `memo` 里。正在写转发、看评论的那条不拆。
- `Loader` 不要写死 `height`，不然里面的东西长高了它也不跟着变，会压到下一张卡片上。会被拆掉的组件里用间隔 0 的 `Timer`，不用 `Qt.callLater`，后者在组件没了以后还会来叫。
- 接口：列表 `/x/polymer/web-dynamic/v1/feed/all`，没登录是 `feed/hot`，左边和头像条是 `portal`，有没有新的 `feed/all/update`（半分钟一次，窗口不在前面不问）。B站说还有、给的却全是看过的就当到头了。
- 发、转发 `/x/dynamic/feed/create/dyn`，点赞 `/x/dynamic/feed/dyn/thumb`，预约 `/x/dynamic/feed/reserve/click`，删除 `/x/dynamic/feed/operate/remove`，举报 `/x/dynamic/feed/dynamic_report/add`，格式都照网页。话题搜索在 `app.bilibili.com`。投票 `/x/vote/do_vote`、置顶 `/x/dynamic/feed/space/set_top` 没能在网页上核对。
- 第一次发动态要先同意 B站的规范，记在 `momentRules`。
- 没登录时个人主页的动态接口会返回一份空的、不报错，所以没登录又是空的时候不说「还没投过稿」，说明可能是 B站没给。
- 浅色时的底图、社区中心的图是运行时从 B站图片服务器拿的，不放进仓库。

## 历史和稍后再看

- 在 `qml/shelf/`：`HistoryPage`、`LaterPage` 是两个页面，`ShelfGrid` 排卡片，`ShelfCard` 是一条（格子和一行一条两种样子），`GreyButton`、`SeekBox`、`PickRow` 是上面那排按钮。
- `ShelfGrid` 每张一样高，只备屏幕附近那几行，滚动时轮流换内容。小组件里写 `view: view` 会指到它自己身上，外面要换个名字传进去。
- 历史没筛选时用 `history/cursor`（一批二十条，用上一批的 cursor 接着要），有筛选或搜索时用 `history/search`（按页）。删除是 `history/delete`，编号是「类型_kid」。清空只清现在这一类，视频要连番剧、课程一起清。
- 点导航进来总是重新要，因为看过的东西随时在变；从视频退回来停在原处。
- 稍后再看打开视频时带着整份列表，在视频页右边接着点；设置「稍后再看的视频」选了跳转到普通视频页就不带。

## 消息

- 在 `qml/inbox/`：`InboxPage` 是外壳（左边一列、标题、设置和跳转），`NoticeFeed` 管回复、@、赞三种列表，`NoticeItem` 是一条，`LoveDetail` 是点赞详情，`SystemFeed` 是系统通知，`LetterPane` 是私信（左边的一行叫 talk，右边的一条叫 letter），`LetterBubble` 画每一种消息，`InboxConfig` 和 `BlockWords` 是消息设置。
- 接口分在三个域名上，`src/account.cpp` 的 `hostOf()` 按地址认。私信的编号有十九位，JS 的数字装不下，`exact()` 先换成字再交给界面，不要拿它当数字算。
- 打开回复、@、赞会让 B站把它们算成看过了，系统通知要另外报一次 `update_cursor`，私信报 `update_ack`。所以照着旧版量样子时，这些接口要在本机回答，不能让它发出去。
- 发私信的地址要签名（`Account.postSigned`），`dev_id` 随机生成一次存在设置里。撤回是发一条类型 5 的消息，内容是原来那条的编号。B站没有删单条的接口，删除只在这台电脑上不显示，编号记在 `lettersGone` 里。
- 网页靠长连接知道来了新消息，这里隔八秒问一次 `new_sessions`，窗口不在前面就不问。
- 往上翻旧消息时，上面多出来多高，滚动位置就往下挪多少，滚到一半的动画也要跟着改目标，不然会一下跳到最上面。
- `Main.outside()` 是所有「用浏览器打开」的入口，能在这里打开的（现在是私信地址）就不出去。

## 评论

- `qml/comments/Talk` 是数据，一个视频只有一份；`TalkView` 是界面，视频下面和右栏各写了一份，由设置「视频右栏显示评论标签」二选一，和旧版一样：默认关，评论在视频下面；打开以后只在右栏的「评论」标签里，下面整个没有，停在「简介」时也没有。
- 每条评论是一个 `Remark` 对象，赞、回复这些改它的属性，不改接口给的原文。
- 只有看得见的几条真的建出来，滚走的拆掉，高度记在 `Remark` 里占位。正在写回复的不拆。
- 正文用 `RichLabel`，`Talk.html` 把表情、@、时间、网址、BV 号换成能点的。原文里的 `<` `&` 一定要先转义。
- 回复树：`Talk.family` 按 `parent` 排好顺序，算出每条缩几级、左边画哪些线，`Rails` 照着画。
- 传图先到动态的图床接口，拿到地址再随评论一起发；文件名换成 `image.png` 这种，不把电脑上的名字传出去。
- 主列表的地址要签名（路径里带 `/wbi/` 的 `Account.get` 会自动签）。没登录只给三条，网页也是这样。
- 表情框、菜单、弹窗、大图都不放在评论里面，放在整页或整个窗口最上面一层，原因见「Qt 的坑」。

## 界面规则

数值都是从旧版界面上量出来的，不要凭感觉改。

- **圆角**是 `superellipse(1.5)`，不是普通圆弧，一律用 `Plate`。
- **顶栏大小**跟着窗口宽度变：`1 + 0.2 × (1240 / 宽度)²`，限制在 1 到 1.28，按 0.02 一档。
- **弹性**：悬停放大到 1.16，旁边的 1.03，按下 0.92，650 毫秒。搜索框和菜单行只到 1.03。设置里面不弹。
- **文字**用 `Label`，不要直接用 `Text`。Qt 会把 13.5 这种字号取整，`Label` 按 8 倍排版再缩回来。
- 用阴影分层，不用描边。
- 下拉列表用的是自己的菜单样式。旧版那个是浏览器自带的，没有照搬。

B站网页只用来量尺寸、颜色、动画和看接口怎么用，代码自己写，不把 B站的源码放进仓库。

## 窗口大小、全屏、缩放

- 进出全屏走 `FrameWindow::fill`，不用 Qt 的 `showFullScreen`：Qt 从全屏退到最大化会先变小窗口、再挪到左上角、再最大化，每一步都画出来。这里一次把样式和大小换到位。从托盘出来和刚打开走 `rise()`：先藏着画两帧再露面。
- `Theme.sizing`：正在改大小、缩放或进出全屏，图片先不换尺寸，藏着的页面（`Main.qml` 的 `Seat`）先不跟着排。`Theme.holding`：正按着窗口边拖，列数先不变（`Steady`），松手或停 0.14 秒再换。
- 不在屏幕左上角的窗口进出全屏，换大小那一下系统会先把旧画面摆到新位置显示一帧，看起来就是闪。所以 `fill` 分几步走（`advance`）：拍一张当前画面做成贴纸窗口盖在原处（`cover`）→ `hollow`，界面画成透明 → 换大小 → 画好 → 揭掉贴纸。最大化的窗口本来就在左上角，不用。HDR 时画面拍不准，也不用。
- 缩放（`Shell::follow`）滑动的中间几步不告诉页面像素密度变了，只在最后一步告诉，不然所有文字每步多排一遍。
- 量法：测试步骤里的 `sweep` 像拖窗口边那样一步步改大小并计时，`track` 记下窗口经过了哪几种大小。`tests/extras.py steady` 保证中间没有多余的大小。
- 直播间的版面照网页（尺寸量自它的样式表）：左边一张卡片，头 52、画面 16:9、礼物栏 84；右边 300 宽，观众 96、弹幕、输入框 60（点进去 80，0.3 秒）。`LiveHead` 是头，`Hint` 是按钮上冒出来的小字。
- 鼠标停在进度条上时控制栏不能收，收了鼠标会落回画面、它又弹出来，来回闪。显示区域对固定弹幕也管用。
- 投币、点赞、三连要像网页那样带上 `eab_x`（1 在放、2 暂停）、`ramval`（真的看了几秒）、`source`、`ga`、`cross_domain`，只带视频号时投币会回「账号异常,操作失败」。时长用真实的，别编。
- 送礼要照网页的样子：参数全在网址上、带签名，`receive_users` 里的 uid 是数字，不然 B站回「服务器错误」。
- 直播的清晰度：同一个直播间 AVC 和 HEVC 能选的档不一样，原画常常只有 AVC 有。要把两种的合起来列，再挑真给了那一档的。

## 后来补的几样

- 我的评论（`src/memo`、`qml/settings/MyTalks`）：发的当场记下，以前的从 `/x/msgfeed/like` 和 `/reply` 里找回，存在 `my-comments.json`，按账号分开。
- 礼物特效（`src/fx`、`qml/live/LiveFx`、`shaders/fx.frag`）：清单来自 `GetEffectConfListV2`，一天问一次。每段是一个视频，一块是颜色、一块是透明度，位置写在旁边的 JSON 里。播放器被当贴图用时要设 `layered`，不然停在第一帧。
- 醒目留言（`NoteStrip`、`NoteDialog`）：档位和价钱都用 B站给的，付钱前再确认一次。上舰开 `live.bilibili.com/blanc/房间号?type=openGuardStore`，不带 `blanc` 会被当成直播间弹回软件里。
- 代码弹幕（`qml/video/CodeRain`）：BAS 语法见 github.com/bilibili/bas。每个元素的样子都由播放到第几秒算出来，拖进度、暂停都对得上。
- 右下角小窗（`MiniCover`、`VideoPage.mini`）：同一个播放器换个地方待着，不是另外放一份。
- 音频（`qml/Tunes`、`panels/TuneBar`）：换页接着放，和视频、直播只响一个。
- 磨砂（`qml/controls/Frost`）：把 `behind` 在这一块的画面糊掉再盖半透明底色。`behind` 不能是自己的上级，所以剪贴板卡片、消息菜单都挂在 `skin` 上，不在 `stage` 里。要弹出来的时候再建（`Loader`），藏着建好的不会画。
- 字幕：机器听出来的右上角有「AI」，机器翻译的是「译」（接口里的 `type`、`ai_type`）。按钮是 `CaptionMark`。
- 简介链接（`qml/video/links.js`）：规则照旧版，网址里夹的汉字表情去掉，没写 https 的要有登记过的顶级域名才算。
- 拉黑：`KnockMark` 放在哪都行，成了由 `Feed.blocked` 告诉各页收起来。精选的「不想看」前两种只记在设置里（`feedHideVideos`、`feedBlockUps`）。
- 第一次打开：`Main.greet` 先 `LangPick` 再 `Welcome`，都看过、在首页闲着才出 `MarketTip`。自动测试时不会自己弹。
- 频道页的预览（`qml/channel/Teaser`）：哪一集、从几秒到几秒在接口的 `inline` 里。「限时免费」那一栏来自 `/pgc/page/web/special/supply`，平时是空的。
- 观看周报（`Memo.watched/week`）：真的在放时一秒记一次，存 `watch-days.json`，留 90 天。
- Google、Facebook 登录：只有海外版登录页（`?site=OVERSEAS`）上有这两个按钮，点法和微信一样。
- 界面里的数字都是浮点数，整十万转成字会变成 `1e+05`，`Account` 里统一处理，不要绕过它自己拼。

## Qt 的坑

- QML 里要用一个新的 `import Qt…`，先看 `dist/qml` 里有没有这个模块。开发环境什么都有，安装包里只带了用到的，少一个就整个打不开（`QtCore` 就踩过）。
- **点击区会占住鼠标形状。** `MouseArea` 一建出来就自带箭头，铺在别的东西上面时，下面的手形、工字形全失效。只是路过的要写 `cursorShape: undefined`；要停用的写 `visible: 条件`，写 `enabled: 条件` 只是不收点击，形状照样占着。`tests/extras.py cursor` 守着。
- 点输入框外面收起工具栏，要等鼠标松开再收（`Main.pressedAt`）。按下就收的话，下面的东西会挪位置，这一下就点空了。
- **长的贝塞尔曲线会写坏内存。** Qt 6.12.1 里 `easing.bezierCurve` 给到几十段，鼠标一碰就可能闪退（0xC0000374）。弹簧曲线用 `Curves`，不要写长列表。
- **缺字会卡 1 秒。** 第一次碰到主字体里没有的字，Qt 会当场登记全部系统字体。`main.cpp` 的 `warmFonts` 在窗口出来以后放到后台做，不要删。
- **新汉字会让滚动卡顿。** 字形图默认不够了再加大，每次整张重传，最长九十多毫秒。`main.cpp` 里两个 `qputenv` 让它一开始就建满，不要删。每种字体各占一张，大小定在 2048：4096 会多占将近一百兆内存，滚动并没有更顺。查文字方面的卡顿时，要用很多不同的汉字才测得出来。
- **看不见的图层里图片不会画。** `visible: false` 加 `layer.enabled` 的组件里面再放 `Picture`，出来是空的。
- **引用传参小心被清空。** 传进去的字符串如果就是成员变量自己，函数里先清空它，参数也跟着空了。
- **id 会和属性重名。** `Label` 有 `line`，很多组件有 `page`、`top`。拿这些当 id，里面的绑定会取到错的东西，而且往往只是不显示，不报错。
- **悬停只通知最上面的那个。** 上面的东西收了悬停，旁边被它盖住的 `HoverHandler` 就收不到，只有它的上级还能收到。判断「鼠标还在框里」要挂在框自己身上。
- **后来才伸出去的东西点不到。** Qt 会记住一块区域里有没有东西伸到外面，没有就整块跳过。弹出框不要挂在按钮下面，挂到铺满整页的一层。
- **id 不要叫 `left`、`right`。** 它们是每个组件都有的对齐线。
- **没有 `String.matchAll`。** Qt 的 JS 引擎不支持，用 `exec` 循环。`escape` 这种全局函数的名字也不能拿来当方法名。
- **滚动区的内容高度不要直接绑。** 里面的东西边滚边建、高度会变，直接绑会互相牵着报循环。先算到一个属性里，再用 `Qt.callLater` 写进去。
- **字体名里的 Bold。** 抖音美好体字重是 400，名字却叫 Bold，Qt 就不再加粗。`main.cpp` 装字体时在内存里改掉了名字。

## 性能（2026-12-30 从底层翻过一遍）

- **最基础的几个组件是 C++ 写的**（`src/paint`）：`Plate` 色块、`Shade` 阴影、`Icon` 图标用同一个材质，样子写在顶点里，Qt 能把挨着的并成一次绘制；图标第一次用到时画进一张大图（`IconSheet`）。`Label` 里只有一个 Qt 的文字，不靠脚本绑。`Photo` 自己拿一块显存，不进 Qt 的公共大图（新开一张会卡 40 毫秒，也不能逐级缩小）。改它们之前先想清楚：界面上几千个都是它。
- 这几个组件里，互相引用的属性（字号和行高、四个角）通知要分开，共用一个会报循环。
- **字体**（`src/fonts`）：只登记用得到的几十个，缺字按顺序去哪几个找也直接告诉 Qt。不这么做，第一次碰到主字体里没有的字，它会把系统里装的字体文件全打开一遍，要一秒多。要用新字体，先加进 `wanted`。
- **用到才建**：视频页、设置、登录、引导、反馈和六个大页面，没建以前由替身（`Main.qml` 的 `noVideo` 这些）顶着。在别处用到 `video.` 的新属性时，替身里也要有。视频页在鼠标第一次碰到卡片时后台建（`Ahead.near`）。
- **放视频走 ANGLE**（`GlBridge::openEgl`，旁边要有 `libEGL.dll`、`libGLESv2.dll`）：libmpv 画的 OpenGL 翻成 D3D11，解码用 d3d11va，不用叫醒 OpenGL 驱动和 CUDA。同一帧和老办法最多差 1/255。走不通时自动换回 `WGL_NV_DX_interop`。两个 DLL 取自 Electron 官方包，校验码写在 `tools/release.py`。
- ANGLE 第一次放视频要现编画面程序，零点三秒左右，所以存在缓存文件夹的 `shaders` 里（`VideoView::shelf`），下次直接用。
- 开机时在旁边线程先叫醒显卡驱动（`wakeCard`），查 HDR 推迟到第一屏以后。
- 量法：测试步骤里 `census` 数建了多少对象、哪些大块头藏着没用。

## 内存

2026-12-28 实测（任务管理器里的数，RTX 5070，1178×806 的窗口）：什么都没有的 Qt 窗口 24 MB；首页约 220 到 240 MB；放 480P 约 520 到 600 MB，其中视频页自己约 100 MB，播放器约 190 MB。换成不用显卡解码差别很小，所以播放器那部分主要是显卡的 OpenGL 驱动和 libmpv 本身。离开视频页以后播放器还留着，内存不会马上降。

开发版设 `BILI_HWDEC`、`BILI_CACHE` 可以换解码方式和缓存大小来比，只在自动测试里有效。

## 测试

```powershell
python tests/smoke.py                              # 测 dist 里的正式版
python tests/smoke.py build-fast/Bili-Space.exe 3  # 测开发版，跑 3 遍
```

它把顶栏、菜单、窗口大小和 17 页设置都操作一遍，核对状态、保存的设置、界面报错和崩溃，再报每段的帧数。窗口待在最底层，不抢焦点，不碰系统鼠标键盘，也不读写真正的设置。电脑忙的时候帧数会偏低，只能前后对比着看。

```powershell
python tests/login.py                              # 登录：本机起一个假 B站，不联网，不碰真账号
python tests/signin.py                             # 密码、短信、手机验证、其他验证，可以只写其中一个（password sms risk kinds）分开跑
```

它把扫码、过期、加账号、切换、退出、登录失效、收藏夹翻页都走一遍，用另一套写法（`tests/qr.py`）从截图里解码二维码，再检查存盘的文件里没有明文。要装 Pillow。

```powershell
python tests/home.py                               # 首页：同样用假 B站。有 ffmpeg 时顺便测悬停预览
```

```powershell
python tests/video.py                              # 视频页：同样用假 B站，不出声。要有 ffmpeg
python tests/hotkeys.py                            # 快捷键、缩放、托盘、老板键（film zoom tray）
python tests/strip.py                              # 顶栏的分区条展开和收起
python tests/channels.py                           # 首页的网页分区导航栏
python tests/extras.py                             # 后来接上的设置、语言、直播互动（watch style window up more language live）
python tests/hdr.py                                # HDR 亮度、杜比视界、杜比音轨（pq hlg dolby plain boost sound face），要有带 libx265 的 ffmpeg
python tests/mine.py                               # 专栏、笔记、投票抽奖、主页管理、图片、充电（read send home group photo more）
python tests/site.py                               # 软件里的网页、第三方登录、窗口位置、Toy（page third window toy）
python tests/market.py                             # 插件市场，用真的服务端代码在本机开一个，要有 Node（shop send old）
python tests/dock.py                               # 视频坞（side island outside）
python tests/corners.py                            # 窗口圆角外面干不干净
python tests/marks.py                              # 启动画面、加载小电视、暂停图标
python tests/cover.py                              # 弹窗点不穿：每个菜单、面板点一遍，下面的东西不能有反应
python tests/search.py                             # 搜索：历史、联想、结果页，三段同时跑
python tests/space.py                              # 个人主页：看别人、自己的、从各处走进来，三段同时跑
python tests/moments.py                            # 动态页：看、发和转发、点赞投票这些，三段同时跑
python tests/shelf.py                              # 历史和稍后再看，两段同时跑
python tests/skip.py                               # 跳过恰饭片段、藏起精选按钮
python tests/show.py                               # 番剧、电影的播放页，两段同时跑
python tests/news.py                               # 公告
python tests/first.py                              # 点进视频的第一声，不能刚出声又重新对
python tests/update.py                             # 更新，用真的安装包装进临时文件夹；可以只写其中一个（rules exit now bad must）
python tests/download.py                           # 下载和多线路播放（save resume trouble batch lines play），要 ffmpeg
python tests/join.py                               # 合并音视频，先编 build.ps1 -Fast -Target join-lab，要 ffmpeg
python tests/open.py                               # 插件和本机接口（plugin bend fence grant door）
python tests/links.py                              # 评论里的蓝字点了去哪
python tests/pages.py                              # 频道、分区、专栏、直播、精选，每次三段一起跑
python tests/boost.py                              # 超分和补帧，三段一段一段跑。要有独立显卡，玩游戏时量不准
python tests/rife_reference.py build-fast/frame-lab.exe  # AI 补帧的数值和参考实现比，改着色器以后跑。要 numpy
python tests/inbox.py                              # 消息和私信，两段同时跑
```

十段各用一个文件夹，三段三段同时跑，两分钟左右。只跑一段在后面加 `guest`、`keys`、`member`、`broken`、`talk`、`write`、`social`、`shade` 或 `panels`，前面要写明程序路径。

假 B站在 `tests/fake.py`。电脑上开着 WacOS（仿 macOS 的美化）时，它往每个程序里塞的模块偶尔会在启动时崩，崩溃信息里会出现 `WacOS`，测试遇到会自动重跑。

要在画中画的小窗里操作，步骤里加 `"in": "pip"`。要点的控件还没出来时会自己等，最多两秒。量位置和截图要写在同一步，分两步页面可能已经动了。

单独看某一步，写一个和 `tests/smoke.json` 一样格式的文件，用 `Bili-Space.exe --probe 文件.json` 跑，`shot` 会把截图存在旁边。
