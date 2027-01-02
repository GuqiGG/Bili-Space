<p align="center">
  <img src="Web_ver/assets/branding/bili-space.png" width="112" alt="Bili-Space 小电视 Logo">
</p>
<h1 align="center">Bili-Space</h1>
<p align="center"><strong>你的最后一款B站客户端</strong></p>
<p align="center">熟悉的 B 站，属于你的空间。</p>
<p align="center">
  <a href="https://bili.gvqi.top"><img alt="官网" src="https://img.shields.io/badge/%E5%AE%98%E7%BD%91-bili.gvqi.top-blue"></a>
  <a href="https://github.com/GuqiGG/Bili-Space/releases/latest"><img alt="最新版本" src="https://img.shields.io/github/v/release/GuqiGG/Bili-Space?label=%E6%9C%80%E6%96%B0%E7%89%88%E6%9C%AC&color=fb7299"></a>
  <a href="https://github.com/GuqiGG/Bili-Space/releases"><img alt="下载次数" src="https://img.shields.io/github/downloads/GuqiGG/Bili-Space/total?label=%E4%B8%8B%E8%BD%BD&color=00a1d6"></a>
  <img alt="平台" src="https://img.shields.io/badge/%E5%B9%B3%E5%8F%B0-Windows%20%7C%20macOS%20%7C%20Linux-555">
  <a href="LICENSE"><img alt="许可" src="https://img.shields.io/badge/%E8%AE%B8%E5%8F%AF-PolyForm%20Noncommercial-555"></a>
</p>
<p align="center">
  <a href="../../releases">下载客户端</a> ·
  <a href="https://bili.gvqi.top">官方网站</a> ·
  <a href="https://qm.qq.com/q/Vl2J5xTpSk">加入QQ群</a> ·
  <a href="Web_ver/docs/CHANGELOG.md">更新日志</a>
</p>

https://github.com/user-attachments/assets/30ea1bc1-fe6c-4411-be8b-074b0adb32a8

![Bili-Space 实际界面的倾斜立体展示](Web_ver/docs/images/showcase.webp?v=0165)

<p align="center"><sub>Windows 10 / 11 · C++20 · Qt 6 · 仅限非商业使用</sub></p>

## 为观看留出空间

**[下载安装版或便携版](https://github.com/GuqiGG/Bili-Space/releases/latest)** · 安装版提供开始菜单与卸载入口，登录和设置会保留。Windows 10/11 x64。从网页版更新：在软件里点更新就行。

原生 C++ 客户端，界面不再是网页。macOS 和 Linux 的原生版正在做，先用 [1.0.10 网页版](https://github.com/GuqiGG/Bili-Space/releases/tag/v1.0.10)。

- **看得舒服** — 深浅主题、内置抖音美好体、广告位清理、200% 音量与无边框画中画。
- **按你习惯** — 顶部栏、分区、进度条、窗口按钮，自己决定。
- **顺手就用** — 官方搜索历史与联想、首页拉黑、视频下载、剪贴板 BV 跳转。
- **随时回来** — 托盘驻留；收起暂停，双击唤起。

## 不止一个网页窗口

### 内置下载 · 把喜欢的视频留在本地

视频和番剧下载，可以批量，进度、速度、预计剩余时间集中显示，下载中可随时取消。

![视频页上方的内置下载入口，实际客户端截图](Web_ver/docs/images/download.webp?v=0165)

### 无边框画中画 · 小窗，只留画面

窗口置顶，拖动到顺手的位置。没有多余的标题栏。

<p align="center"><img src="Web_ver/docs/images/pip.webp?v=0165" width="560" alt="Bili-Space 无边框画中画实际截图"></p>

### 进度条，也有你的审美

颜色、粗细、圆角、拖动圆点，按你的习惯来。

![Bili-Space 进度条自定义设置实际截图](Web_ver/docs/images/customize.webp?v=0165)

### 还有这些，顺手的小事

| 功能 | 体验 |
| --- | --- |
| **200% 音量** | 播放器滑条与上下方向键统一调节，支持音量提示 |
| **首页拉黑** | 卡片内直接操作，同步至 B站黑名单 |
| **官方搜索** | 搜索历史、删除与联想，沿用 B站数据 |
| **剪贴板跳转** | 复制 BV 号或视频链接，跳转到对应视频 |
| **简介链接** | 识别裸域名与链接，B站的在软件里打开 |
| **自定义顶部栏** | 导航、搜索、头像与窗口按钮，自选布局 |

## 界面一览

![Bili-Space 首页实际截图](Web_ver/docs/images/home.webp?v=0165)

<details>
<summary>个性化设置</summary>

![Bili-Space 个性化设置实际截图](Web_ver/docs/images/settings.webp?v=0165)

</details>

<sub>实际客户端截图 · 未登录展示 · 内容由 B站提供</sub>

## 开始使用

1. 在 [Releases](../../releases) 下载 Windows x64 安装包。
2. 安装版运行 **Setup.exe**；便携版完整解压后运行 **`Bili-Space.exe`**。
3. 打开设置，选择主题和布局。

关闭窗口可选择驻留托盘或退出；按 `Ctrl+,` 打开设置，`Ctrl+W` 关闭窗口。

## 几点说明

- 超分与 AI 补帧默认关闭，要有独立显卡。
- 网页版的插件不能在原生版里用。
- 独立第三方客户端，与哔哩哔哩无隶属关系，不绕过会员、付费或地区授权。

## 本地开发

```powershell
python tools/getqt.py D:\Dev\Qt
powershell -ExecutionPolicy Bypass -File tools/build.ps1 -Fast
```

要装什么、怎么测、怎么打包，见 [原生版说明](docs/REMASTER.md)。网页版的源码在 [master 分支](https://github.com/GuqiGG/Bili-Space/tree/master) 和 [Web_ver](Web_ver/)。

## 招募开发者

想一起把 Bili-Space 做成最好用的 B 站客户端？写功能、修 Bug、做动效、写插件、做设计、翻译、提建议都欢迎。

▶ [看招募短片](Web_ver/docs/media/recruit.mp4)（25 秒）

- 技术栈：C++20 · Qt 6 / QML · libmpv · Direct3D 11 · Python
- 开始前先读 [原生版说明](docs/REMASTER.md)，然后提 Issue 或直接发 Pull Request
- 觉得不错就点个 Star，关注 GuqiGG 获取更新

## 许可

自有代码与资产采用 **[PolyForm Noncommercial 1.0.0](LICENSE)**，不授权商业使用；另加 **[NO CLAUDE 附加条款](LICENSE-NO-CLAUDE.md)**（#DeClaude）：不授权 Anthropic 抓取，也不授权它拿来训练或评测模型。第三方组件遵循各自许可，见 [第三方声明](assets/licenses/THIRD-PARTY.md)。作者未署名。

## 赞赏

觉得好用的话，可以请作者喝杯奶茶，你的支持就是继续更新的动力。

<p align="center"><img src="Web_ver/docs/media/reward.jpg" alt="微信赞赏码" width="280"></p>
