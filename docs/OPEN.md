# 开放接口

两种用法，底下是同一套命令：

- **JS 插件**：装在软件里，能加按钮和面板、改颜色、改软件的步骤、控制播放。
- **本机接口**：这台电脑上的别的程序（脚本、直播工具、手柄软件）用 HTTP 控制软件、听软件里发生了什么。

旧版（WebView2）的插件改的是网页，重制版没有网页，不能直接用。`api.css`、`api.shell()`、`api.watch()` 这些会提示用不了，其余名字尽量和旧版一样。

## 写一个插件

一个 `.js` 文件，开头用注释写清单，在 设置 → 扩展插件 → 导入插件 里选它：

```js
// @id          skip-op
// @name        跳过片头
// @version     1.0.0
// @description 顶栏多一个按钮，按一下往后跳 90 秒
api.ui.button({ text: '⏭', title: '跳过片头 90 秒', onClick: () => api.player.skip(90) });
```

也可以是一个文件夹，里面放 `plugin.json`（`id name version description main grant`）和代码。

- `id` 只能用小写字母、数字和 `. _ -`，最长 40；代码最大 512 KB；最多 32 个插件。
- 每个插件单独一个脚本引擎，互相碰不到。出错只影响自己：连续出错 20 次自动停，一次跑超过两秒会被打断（改软件步骤的函数是半秒）。
- 引擎是 Qt 自带的，**没有 `async / await` 和 `??=`**。要等结果用 `.then`，或者写成 `api.flow(function* () { const me = yield api.biliApi('/x/web-interface/nav') })`。
- 没有 `fetch`、`XMLHttpRequest`、`document`。有 `setTimeout`、`setInterval`、`console.log`（在插件卡片的「日志」里看）。

### 传到插件市场

先在自己这里导入、试好，再到 设置 → 扩展插件 → 上传。只收单个 `.js`，最大 512 KB；要名字、至少五个字的简介和 `1.0.0` 这样的版本号，更新时版本号要更大。`id` 不能和市场里别人的重复。上传时会自动检查恶意代码，没问题立刻上架。换电脑以后就不能再更新原来的了。

### 权限

默认的插件碰不到网络、账号和电脑上的文件。要用就在开头写明，导入时会弹窗问用户，点了允许才运行；代码改过要重新允许。

| 写法 | 能做什么 |
| --- | --- |
| `// @grant account` | `api.biliApi(path, query)`：用登录的账号读 `api.bilibili.com` 上 `/x/`、`/pgc/` 的接口，只能读 |
| `// @grant network` | `api.http(url, { method, headers, body, timeout })`：连任何网站，回来 `{ status, headers, text }`，不带 B站的登录资料 |
| `// @grant interface` | `api.ui.qml(代码)`：直接往界面里加 QML 组件，能摸到软件内部的一切，等于能用你的账号做任何事 |

可以一行写几个：`// @grant account network`。旧版的 `native`（读写任意文件、运行程序）不给。

### 改软件的步骤

`api.wrap(步骤, (original, 值) => 新的值)`。软件走到这一步时先过一遍插件，`original(值)` 是别的插件改完的结果。返回 `null` 就是拦下。出错或太慢，软件当你没改过。

| 步骤 | 值 |
| --- | --- |
| `home` | 首页卡片的数组：`{ id, bvid, title, author, … }`。去掉就不显示，改了就显示改过的 |
| `related` | 视频页右边的推荐，B站原样的数据 |
| `comments` | 评论的数组：`{ n, id, text, user, mid, level, likes }`，能去掉、改 `text` |
| `danmaku` | 弹幕的数组：`{ n, time, text, mode, color, size }`，能去掉、改 |
| `open` | 要打开的地址（字符串） |
| `play` | 要放的视频：`{ bvid, title, cid, … }` |
| `search` | 搜索的词（字符串） |

`n` 是对号用的，要原样留着。首页和评论改的是之后加载的内容，首页在插件开关时会马上重排。

### 其余的

| 名字 | 说明 |
| --- | --- |
| `api.on(事件, 函数)` | `tick`（每秒）、`route`（换页）、`video`（换视频）、`player`（播放、暂停、倍速、音量变了）、`settings`、`message`、`destroy`。返回取消用的函数 |
| `api.player` | `state() play() pause() toggle() seek(秒) skip(±秒) rate(倍速) volume(0~2) mute(开关) danmaku(开关) quality(编号) next() previous()` |
| `api.video` | `info() danmaku()`，`subtitles()` 要用 `.then` |
| `api.open(地址或 { bvid })`、`api.search(词, 分类)`、`api.go(页)`、`api.state()` | 去哪里、现在在哪 |
| `api.window` | `minimize() maximize() fullscreen(开关) pip(开关) close() back() forward()` |
| `api.theme({ accent: '#00aeec' })` | 改颜色：`accent bg panel ink muted line field page text1 text2 text3 blue bone edge` |
| `api.ui.button({ text, title, onClick })` | 顶栏加按钮，返回移除用的函数 |
| `api.ui.dialog({ title, text, lines, buttons: [{ text, primary, onClick }] })` | 弹窗，最多四个按钮 |
| `api.ui.panel({ title, width, items, onClose })` | 右边的面板。`items` 每项 `{ type, text, … }`，类型有 `title text button link image input`；按钮、链接、输入框用 `onClick`。返回 `{ set(新的 items), close() }` |
| `api.hotkey('Ctrl+Shift+K', 函数)` | 快捷键，打字时不触发 |
| `api.settings.define([...])` | 设置项，显示在插件卡片里：`key label hint type default options`，类型 `toggle text number color select`；`get(key) set(key, 值) all()` |
| `api.storage`、`api.files` | 存东西，只在插件自己的文件夹里，一共 64 MB |
| `api.prefs()`、`api.setPrefs({ … })` | 读、改软件的设置 |
| `api.toast(字)`、`api.log(…)`、`api.after(毫秒, 函数)`、`api.every(毫秒, 函数)` | 提示、日志、定时器。插件停用时定时器、按钮、快捷键、颜色全部自动收回 |

### 例子

[屏蔽关键词](examples/block-words.js)、[倍速快捷键](examples/speed-keys.js)。

## 本机接口

设置 → 扩展插件 → 本机接口，打开「让别的程序控制 Bili-Space」，点「复制钥匙」。

- 地址 `http://127.0.0.1:27222/v1`，端口可以换。只有这台电脑连得上。
- 每次都要带 `Authorization: Bearer 钥匙`。钥匙加密存在本机，可以随时换一把，旧的马上失效。
- `GET` 是看，`POST` 是做，参数是一个 JSON 对象。回来 `{ "ok": true, "data": … }` 或 `{ "ok": false, "error": "…" }`。
- `GET /v1` 列出全部命令和说明，软件里点「接口说明」也能看。
- `GET /v1/events` 一直连着（SSE），换页、换视频、播放暂停都会发过来。
- 网页发来的请求一律拒绝，钥匙对也不行。读账号内容的命令不给外面的程序用。

```python
import json, urllib.request
key = '粘贴钥匙'
def call(name, body=None):
    ask = urllib.request.Request('http://127.0.0.1:27222/v1/' + name, json.dumps(body).encode() if body is not None else None, {'Authorization': 'Bearer ' + key})
    return json.load(urllib.request.urlopen(ask))['data']
print(call('video.info'))
call('player.seek', {'by': 10})
```

## 代码在哪

`src/open/open`：命令和事件的中转。`src/open/plugins`：插件的引擎、权限、掐表。`src/open/door`：本机接口。`assets/open/api.js`：插件看到的 `api`。`qml/open/Desk.qml`：每个命令怎么做，加命令只改这一张表。
