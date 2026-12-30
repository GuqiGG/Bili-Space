# 插件市场服务端

Bili-Space「设置 → 扩展插件 → 插件市场」用的服务。一个 Node 程序，零依赖，不用数据库，数据都在一个文件夹里。

客户端固定访问 `https://bili.gvqi.top/plugins`，所以部署好以后，要让这个地址转到本服务。

## 1. 启动

先想一个管理员口令（至少 16 个字符），以后下架插件要用。

**用 Docker：**

```sh
cd plugin-server
echo "ADMIN_TOKEN=换成你自己的长口令" > .env
docker compose up -d --build
```

**不用 Docker**（要 Node 18 或更新）：

```sh
cd plugin-server
ADMIN_TOKEN=换成你自己的长口令 TRUST_PROXY=1 DATA_DIR=/var/lib/bili-market node server.mjs
```

长期运行可以用 systemd，新建 `/etc/systemd/system/bili-market.service`：

```ini
[Unit]
Description=Bili-Space plugin market
After=network-online.target

[Service]
WorkingDirectory=/opt/plugin-server
ExecStart=/usr/bin/node server.mjs
Environment=TRUST_PROXY=1 DATA_DIR=/var/lib/bili-market
EnvironmentFile=/etc/bili-market.env
DynamicUser=yes
StateDirectory=bili-market
Restart=always

[Install]
WantedBy=multi-user.target
```

口令写在 `/etc/bili-market.env` 里（`ADMIN_TOKEN=…`，权限设成 600），然后 `systemctl enable --now bili-market`。

## 2. 把 bili.gvqi.top/plugins 转过来

服务默认只监听本机 `127.0.0.1:8787`，不直接对外。在现有网站的配置里加一段，和 `/news`、`/feedback` 放一起。

**Caddy：**

```
handle /plugins* {
    reverse_proxy 127.0.0.1:8787
}
```

**Nginx：**

```nginx
location /plugins {
    proxy_pass http://127.0.0.1:8787;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    client_max_body_size 2m;
}
```

前面如果还套了一层 CDN（比如 Cloudflare 橙色云），服务看到的会是 CDN 的 IP，所有人会共用一份限流。这时要在 Caddy / Nginx 里把访客的真实 IP（`CF-Connecting-IP`）写进 `X-Forwarded-For`。

## 3. 检查

```sh
curl https://bili.gvqi.top/plugins
```

返回 `{"items":[],"total":0,...}` 就好了，客户端马上能用。没部署之前，客户端里会显示「插件市场还没开放」。

## 管理

打开 `https://bili.gvqi.top/plugins/admin`，输入管理员口令：看所有插件、看代码、看举报、下架、恢复、彻底删除。

- **下架**：市场里搜不到、装不了，作者也不能更新它，随时可以恢复。已经装了的人不受影响。
- **彻底删除**：文件一起删掉，这个 id 别人可以重新用。

备份：复制整个数据文件夹（Docker 是 `market-data` 卷）。

## 更新服务端

把新的 `server.mjs`、`scan.mjs`、`rules.json`、`admin.html` 覆盖上去，重启就行，数据不用动：

```sh
docker compose up -d --build          # 用 Docker 的
systemctl restart bili-market         # 用 systemd 的
```

检查：`curl "https://bili.gvqi.top/plugins?for=remaster"` 的结果里有 `"supports":["web","remaster"]`，重制版就能上传插件了。

## 设置

| 环境变量 | 默认 | 说明 |
| --- | --- | --- |
| `ADMIN_TOKEN` | 空 | 管理员口令。不设就没有管理功能 |
| `PORT` / `HOST` | `8787` / `127.0.0.1` | 监听地址 |
| `DATA_DIR` | `./data` | 数据文件夹 |
| `TRUST_PROXY` | 关 | 前面有反向代理时设成 `1`，按真实 IP 限流。没有代理时不要开，否则别人能伪造 IP |
| `NOTIFY_URL` | 空 | 有新插件、更新或举报时，往这里 POST 一段文字，可以直接填 ntfy 主题地址 |
| `UPLOADS_PER_HOUR` | `10` | 每个 IP 每小时最多上传几次 |

## 恶意代码检测

规则在 `rules.json` 和 `scan.mjs`。只拦正常插件不可能这么写的代码，拿不准的一律放行：

- **会拦**：加密隐藏的 PowerShell、删系统备份或整个磁盘、加开机自启、读浏览器密码 / 钱包 / SSH 密钥、读客户端账号数据、挖矿、`eval(atob(...))`、把登录 Cookie 发到 B 站以外的网站。把字符串拆开、转义或用 base64 藏起来也能认出来。
- **不拦**：压缩或混淆过的代码、`eval`、读 Cookie 调 B 站接口、联网、内嵌图片、去广告名单里的挖矿网址、运行程序、读写文件。

上传的代码只检查语法和内容，不会在服务器上运行。

检测只是过滤，不能保证安全：有心人总能写出绕过的代码。真正的防线在客户端：要读写文件或运行程序的插件，安装时一定会弹窗问用户。发现漏网的，在管理页下架。

`rules.json` 和客户端 `src/plugin_native.hpp` 里的 `codeRules()` 必须一致，改一处要改两处，`npm test` 会核对。

## 接口

| 请求 | 说明 |
| --- | --- |
| `GET /plugins?q=&sort=new\|hot&page=1&mine=1&for=remaster` | 列表，每页 20 个。不带 `for` 只给旧版（网页）的插件，`for=remaster` 只给重制版的；`supports` 说明服务端认得哪几种 |
| `GET /plugins/:id` | 单个插件的信息 |
| `GET /plugins/:id/download` | 信息加代码 |
| `POST /plugins` | 上传或更新，JSON：`id` `name` `description` `version` `author` `code`；重制版的再加 `for: "remaster"` 和 `grants`（`account` `network` `interface`） |
| `DELETE /plugins/:id` | 删除，作者或管理员 |
| `POST /plugins/:id/report` | 举报，JSON：`reason` |
| `POST /plugins/:id/hide`、`/show` | 下架、恢复，管理员 |

身份用 `Authorization: Bearer …`：客户端第一次上传时随机生成一把钥匙，加密存在用户电脑上，服务端只存它的哈希。换电脑或重装系统后钥匙就没了，那时要更新插件只能找管理员删掉旧的。
