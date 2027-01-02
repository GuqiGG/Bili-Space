import QtQuick
import QtQuick.Window
import BiliSpace
import BiliSpace.Core

// 一个直播间：左边画面，右边弹幕，下面主播的公告
Item {
    id: room
    property var desk
    property Item overlay
    property Item sheets
    property string number
    // 长号、短号都能进，接口认长号
    property string real_
    property var info: null
    property var host: null
    property int crowd: 0
    property string watched: ""
    property bool living: false
    property string wrong: ""
    property bool busy: false
    property int turn: 0
    // 清晰度和线路
    property var qualities: []
    property int quality: 0
    property var lines: []
    property int line: 0
    property bool friend: false
    // normal web full
    property string mode: "normal"
    readonly property bool big: mode !== "normal"
    readonly property bool active: visible && !!number
    readonly property alias screen: screen
    readonly property alias chat: chat
    signal ask(string mode)
    // 礼物名 → 图；弹幕里 [文字] 这种小表情 → 图
    property var giftFaces: ({})
    property var emoteWords: ({})
    // 画面在小窗里
    property bool floating: false
    // 点了几下赞，攒一会儿一起报
    property int likes: 0
    property int total: 0
    function cheer() { if (!Account.signedIn) return desk.login(); likes++; total++; chat.puff(); cheers.restart() }
    Timer { id: cheers; interval: 900; onTriggered: { const n = room.likes; room.likes = 0; if (n && room.info) Account.post("/xlive/app-ucenter/v1/like_info_v3/like/likeReportV3", { click_time: n, room_id: room.real_, uid: String(Account.me.mid), anchor_id: String(room.info.uid), web_location: "444.8" }, (data, error) => { if (error) room.desk.say(error) }) } }
    function shoot(unique) {
        Account.post("/msg/send", { bubble: 0, msg: unique, color: 16777215, mode: 1, dm_type: 1, emoticonOptions: "[object Object]", room_type: 0, jumpfrom: 0, reply_mid: 0, fontsize: 25, rnd: Math.floor(Date.now() / 1000), roomid: real_ }, (data, error) => { if (error) desk.say(error) })
    }

    function open(id) {
        close()
        const now = ++turn
        number = id; busy = true
        Account.get("/room/v1/Room/get_info", { room_id: id }, (data, error) => {
            if (now !== turn) return
            busy = false
            if (error || !data?.room_id) { wrong = error || "没有这个直播间"; return }
            info = data; real_ = String(data.room_id); living = data.live_status === 1
            goods.load()
            if (Prefs.liveFx) Fx.load(real_, String(info.parent_area_id ?? 0), String(info.area_id ?? 0))
            // 进来之前就有的醒目留言
            Account.get("/av/v1/SuperChat/getMessageList", { room_id: real_ }, (more, bad) => { if (now !== turn || bad) return; for (const n of Array.from(more?.list ?? [])) chat.notes.put({ id: String(n.id), name: n.user_info?.uname ?? "", face: n.user_info?.face ?? "", mid: String(n.uid ?? ""), price: n.price ?? 0, text: n.message ?? "", color: n.background_color || "#EDF5FF", dark: n.background_bottom_color || "#2A60B2", from: Number(n.start_time), to: Number(n.end_time) }) })
            if (Account.signedIn) head.medals.load()
            chat.crowdList.load()
            Account.get("/live_user/v1/Master/info", { uid: String(data.uid) }, (more, bad) => { if (now === turn && !bad) host = more })
            if (Account.signedIn) Account.get("/x/relation", { fid: String(data.uid) }, (more, bad) => { if (now === turn && !bad) friend = [2, 6].includes(more?.attribute) })
            // 刚进来先补上最近的几条
            Account.get("/xlive/web-room/v1/dM/gethistory", { roomid: real_ }, (more, bad) => { if (now !== turn || bad) return; for (const c of Array.from(more?.room ?? [])) { const faces = {}; for (const k in c.emots ?? {}) faces[k] = c.emots[k].url; learn(faces); chat.put({ kind: "say", name: c.nickname ?? "", text: c.text ?? "", mid: String(c.uid ?? ""), badge: c.medal?.[1] ?? "", badgeLevel: c.medal?.[0] ?? 0 }) } })
            Account.get("/room/v1/Danmu/getConf", { room_id: real_, platform: "pc", player: "web" }, (more, bad) => { if (now !== turn) return; if (bad) { chat.put({ kind: "note", text: "弹幕服务器连不上" }); return } wire.open(real_, Array.from(more?.host_server_list ?? []), more?.token ?? "") })
            if (living) stream(Prefs.liveQuality)
        })
    }
    function close() { turn++; floating = false; goods.picked = null; goods.wide = false; chat.shut(); head.shut(); fx.clear(); superb.open = false; stepped = false; cheers_ = 0; giftFaces = ({}); emoteWords = ({}); likes = total = 0; wire.close(); view.close(); chat.clear(); rain.clear(); number = real_ = ""; info = host = null; living = false; crowd = 0; watched = ""; wrong = ""; qualities = []; lines = []; line = 0; quality = 0; friend = false; busy = false; tries = 0; if (big) ask("normal") }
    property int tries: 0
    function noteOf(w) { return { id: w.id, name: w.name, face: w.face ?? "", mid: w.mid, price: w.price, text: w.text, color: w.light, dark: w.color, from: Number(w.from), to: Number(w.to) } }
    // 上舰：网页自己的直播间带上这一句，会直接弹出大航海的窗口，付款也在里面
    function board() { if (!Account.signedIn) return desk.login(); desk.site("https://live.bilibili.com/blanc/" + real_ + "?type=openGuardStore") }
    // 充值：直播缩成小窗接着放，回来再看余额
    property bool stepped: false
    function topUp() { if (!Account.signedIn) return desk.login(); if (view.ready) { stepped = true; floating = true } desk.web("https://pay.bilibili.com/pay-v2-web/bcoin_index") }
    onVisibleChanged: if (visible && stepped) { stepped = false; floating = false; goods.purse() }
    // 认得的小表情：[dog] → 图的地址
    function learn(faces) { let more = null; for (const k in faces) if (faces[k] && !emoteWords[k]) { more = more ?? Object.assign({}, emoteWords); more[k] = String(faces[k]).replace(/^http:(?=\/\/[^/]*hdslb\.com)/, "https:") } if (more) emoteWords = more }
    function facesIn(text) { const out = {}; for (const w of text.match(/\[[^\[\]]{1,12}\]/g) ?? []) if (emoteWords[w]) out[w] = emoteWords[w]; return out }
    // 要播放地址。先用显卡能硬解的格式，地址每次进来都要重新要
    function stream(want) {
        const now = turn
        Account.get("/xlive/web-room/v2/index/getRoomPlayInfo", { room_id: real_, protocol: "0,1", format: "0,1,2", codec: "0,1", qn: want || 10000, platform: "web", ptype: 8, dolby: 5, panorama: 1 }, (data, error) => {
            if (now !== turn) return
            if (error) { wrong = error; return }
            living = data?.live_status === 1
            const url = data?.playurl_info?.playurl, names = {}, all = []
            for (const q of Array.from(url?.g_qn_desc ?? [])) names[q.qn] = q.desc
            for (const s of Array.from(url?.stream ?? [])) for (const f of Array.from(s.format ?? [])) for (const c of Array.from(f.codec ?? [])) all.push({ flv: f.format_name === "flv", kind: c.codec_name, codec: c })
            if (!living || !all.length) { if (living) wrong = "这个直播间暂时放不出来"; return }
            const can = view.codecs(), able = all.filter(a => a.kind === "avc" || can.includes(a.kind)), pool = able.length ? able : all
            // 同一个直播间，两种编码能选的清晰度常常不一样（原画多半只有 AVC 有）：合在一起列，再挑真给了想要那一档的
            const fits = a => a.codec.current_qn === (want || 10000), best = pool.sort((a, b) => (fits(b) - fits(a)) || (b.codec.current_qn - a.codec.current_qn) || (b.flv - a.flv) || ((b.kind === "hevc") - (a.kind === "hevc")))[0]
            const grades = new Set()
            for (const a of pool) for (const q of Array.from(a.codec.accept_qn ?? [])) grades.add(q)
            qualities = [...grades].sort((a, b) => b - a).map(q => ({ id: q, name: names[q] ?? String(q) }))
            quality = best.codec.current_qn
            lines = Array.from(best.codec.url_info ?? []).map(u => u.host + best.codec.base_url + u.extra)
            line = Math.min(line, Math.max(0, lines.length - 1))
            wrong = ""
            start()
        })
    }
    function start() { if (lines[line]) { view.open(lines[line], "", 0); view.paused = false } }
    function pick(q) { Prefs.liveQuality = q; stream(q) }
    function shift(n) { line = n; start() }
    function refresh() { if (living) stream(quality) }
    // 断流：先换线路，再重新要地址；主播下播了就停
    function broken() {
        if (!number || !living) return
        if (++tries > 6) { wrong = "直播断开了，点刷新再试一次"; view.close(); return }
        if (tries % 2 && lines.length > 1) shift((line + 1) % lines.length); else again.restart()
    }
    Timer { id: again; interval: 1500; onTriggered: room.refresh() }
    Timer { interval: 30000; running: view.ready; onTriggered: room.tries = 0 }
    function send(text) {
        const now = Math.floor(Date.now() / 1000)
        Account.post("/msg/send", { bubble: 0, msg: text, color: 16777215, mode: 1, room_type: 0, jumpfrom: 0, reply_mid: 0, fontsize: 25, rnd: now, roomid: real_ }, (data, error) => { if (error) desk.say(error) })
    }
    function bond() { if (!Account.signedIn) return desk.login(); const on = !friend; friend = on; Account.post("/x/relation/modify", { fid: String(info.uid), act: on ? 1 : 2, re_src: 11 }, (data, error) => { if (error) { friend = !on; desk.say(error) } else desk.say(on ? "关注成功" : "已取消关注") }) }

    LiveTalk {
        id: wire
        onHeard: w => {
            if (w.kind === "say") {
                const mine = Account.signedIn && w.mid === String(Account.me.mid)
                if (w.words) learn(w.words)
                chat.put({ kind: "say", name: w.name, text: w.text, mid: w.mid, badge: w.badge ?? "", badgeLevel: w.badgeLevel ?? 0, badgeColor: w.badgeColor ?? "#5866c7", captain: w.captain, host: w.host, emote: w.emote ?? "", emoteW: w.emoteW ?? 0, emoteH: w.emoteH ?? 0, mine: mine })
                if (!w.emote) rain.pop(w.text, w.mode, w.size, w.color, facesIn(w.text))
            } else if (w.kind === "gift") { if (w.id && !w.quiet) fx.add(w.id, "", w.mid === String(Account.me.mid)); chat.put({ kind: "gift", name: w.name, mid: w.mid, text: (w.act || "投喂") + " " + w.gift + " x" + w.count, icon: room.giftFaces[w.gift] ?? "" }) }
            else if (w.kind === "super") { chat.put({ kind: "super", name: w.name, mid: w.mid, text: w.text, price: w.price, color: w.color }); chat.notes.put(noteOf(w)) }
            else if (w.kind === "unsay") chat.notes.drop(Array.from(w.ids))
            else if (w.kind === "toast") fx.add("", w.effect, w.mid === String(Account.me.mid))
            else if (w.kind === "enter") chat.put({ kind: "enter", name: w.name, mid: w.mid, text: "进入直播间" })
            else if (w.kind === "watched") room.watched = w.text
            else if (w.kind === "rank") room.crowd = w.count
            else if (w.kind === "likes") { room.cheers_ = w.count; room.total = room.likes }
            else if (w.kind === "title") room.info = Object.assign({}, room.info, { title: w.text })
            else if (w.kind === "live" && !room.living) { room.living = true; room.stream(Prefs.liveQuality) }
            else if (w.kind === "over") { room.living = false; view.close() }
        }
        onLost: chat.put({ kind: "note", name: "", text: "弹幕连接断开了，点刷新重连" })
    }

    // 照网页：左边一整张白卡片，上面 52 高的头、中间画面、下面 84 高的礼物栏；右边 300 宽的弹幕栏，一样高
    readonly property real edge: width < 1000 ? 14 : Math.max(20, Math.min(60, width * .032))
    readonly property real chatW: width < 1000 ? 260 : 300
    readonly property real screenW: Math.min(width - edge * 2 - chatW - 12, Math.max(320, (height - 12 - 52 - 84 - 16)) * 16 / 9)
    readonly property real left_: (width - screenW - 12 - chatW) / 2
    // B站报来的总点赞数
    property real cheers_: 0
    Item {
        visible: !!room.info
        x: room.left_; y: 12; width: room.screenW; height: 52 + slot.height + 84
        Shade { corner: 12; blur: 8; offset: Qt.vector2d(0, 2); color: "#14000000" }
        Plate { anchors.fill: parent; radius: 12; plain: true; color: Theme.dark ? "#1c1c1f" : "#ffffff" }
    }
    LiveHead { id: head; room: room.self; visible: !!room.info; x: room.left_; y: 12; width: room.screenW; z: 3 }
    readonly property alias head: head
    // ---- 画面
    Item {
        id: slot
        x: room.left_; y: 64; width: room.screenW; height: width * 9 / 16
    }
    FocusScope {
        id: screen
        parent: room.big ? room.overlay : slot
        anchors.fill: parent
        focus: true
        clip: true
        property bool awake: true
        readonly property bool pinned: tone.menu.open || sharp.menu.open || route_.menu.open || !view.ready
        readonly property Item popLayer: pops
        readonly property alias view: view
        readonly property alias rain: rain
        function wake() { awake = true; doze.restart() }
        Timer { id: doze; interval: 2500; onTriggered: if (screen.pinned) restart(); else screen.awake = false }
        Keys.onPressed: event => {
            event.accepted = true
            if (event.key === Qt.Key_F) room.ask(room.mode === "full" ? "normal" : "full")
            else if (event.key === Qt.Key_Escape && room.big) room.ask("normal")
            else if (event.key === Qt.Key_M) Prefs.playerMuted = !Prefs.playerMuted
            else if (event.key === Qt.Key_D) Prefs.dmOn = !Prefs.dmOn
            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) Prefs.playerVolume = Math.max(0, Math.min(100, Prefs.playerVolume + (event.key === Qt.Key_Up ? 5 : -5)))
            else if (event.key === Qt.Key_R) room.refresh()
            else if (event.key === Qt.Key_K) room.cheer()
            else if (event.key === Qt.Key_G && !room.friend) room.bond()
            else event.accepted = false
        }
        Rectangle { anchors.fill: parent; color: "black"; radius: 0 }
        Picture { anchors.fill: parent; visible: !view.ready; radius: 0; plain: true; address: room.info?.keyframe || room.info?.user_cover || ""; opacity: .35 }
        Item { id: picture; anchors.fill: parent }
        VideoView {
            id: view
            parent: picture
            anchors.fill: parent
            visible: ready
            balanced: Prefs.soundBalance
            volume: Prefs.playerVolume * Prefs.volumeBoost / 100
            muted: Prefs.playerMuted
            readonly property string way: Prefs.srMode === "off" || Prefs.srScale < 2 ? "off" : (Prefs.srMode === "auto" ? rtx() : Prefs.srMode === "nvidia") ? "rtx" : "general"
            enhance: ({ sr: way, fine: Prefs.srMode === "quality", scale: way === "rtx" ? 4 : Prefs.srScale, fi: Prefs.fiMode, fps: Prefs.fiFps, split: 0 })
            onFailed: room.broken()
            onEndedChanged: if (ended) room.broken()
        }
        LoadMark { anchors.centerIn: parent; z: 1; on: view.waiting && !view.paused && !room.wrong }
        LiveFx { id: fx; anchors.fill: parent; on: Prefs.liveFx && room.active && !room.floating }
        Item { id: sky; anchors.fill: parent }
        DanmakuLayer {
            id: rain
            parent: sky
            anchors.fill: parent
            streaming: true
            video: view; on: Prefs.dmOn; opacity: Prefs.dmOpacity / 100; size: Prefs.dmSize / 100; area: Prefs.dmArea / 100; pace: Prefs.dmPace / 100; density: Prefs.dmDensity; edge: Prefs.dmEdge; hidden: Prefs.dmHidden; words: Prefs.dmWords; face: Prefs.dmFont; heavy: Prefs.dmBold; fitted: Prefs.dmFit
        }
        Label { visible: !view.ready || !!room.wrong; anchors.centerIn: parent; text: room.wrong || (!room.info ? "" : room.living ? "正在连接直播..." : "主播不在，先去看看别的直播间吧"); px: 16; color: "white"; shadow: true }
        Column {
            visible: room.floating
            anchors.centerIn: parent; spacing: 16
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: "画中画"; color: "#b3ffffff"; px: 14 }
            PillButton { anchors.horizontalCenter: parent.horizontalCenter; text: "退出画中画"; onClicked: room.floating = false }
        }
        MouseArea { id: glass; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton; cursorShape: room.big && !screen.awake ? Qt.BlankCursor : Qt.ArrowCursor; onPositionChanged: screen.wake(); onClicked: { screen.forceActiveFocus(); head.calm(); goods.calm() } onDoubleClicked: room.ask(room.mode === "full" ? "normal" : "full") }
        // ---- 控制栏
        Item {
            id: bar
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 80
            opacity: screen.awake || screen.pinned ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Rectangle { anchors.fill: parent; radius: 0; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "#b3000000" } } }
            MouseArea { anchors { fill: parent; topMargin: 40 } hoverEnabled: true; onPositionChanged: screen.wake() }
            Row {
                x: 12; y: 42
                StageButton { objectName: "livePlay"; icon: view.paused ? "playFull" : "pause"; tip: view.paused ? "播放" : "暂停"; onClicked: if (view.paused) room.refresh(); else view.paused = true }
                StageButton { objectName: "liveRefresh"; icon: "refresh"; tip: "刷新 (r)"; onClicked: { room.tries = 0; room.refresh(); if (!wire.linked) room.open(room.number) } }
                StageButton { id: tone; objectName: "liveSound"; icon: Prefs.playerMuted || !Prefs.playerVolume ? "hush" : Prefs.playerVolume < 50 ? "soft" : "loud"; onClicked: Prefs.playerMuted = !Prefs.playerMuted
                    menu: StageMenu { button: tone; width: 150; height: 44; Slider { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 122; name: "音量"; from: 0; to: 100; step: 5; value: Prefs.playerMuted ? 0 : Prefs.playerVolume; onMoved: v => { Prefs.playerVolume = v; Prefs.playerMuted = false } } } }
                StageButton { objectName: "liveRain"; icon: Prefs.dmOn ? "dmOn" : "dmOff"; tip: Prefs.dmOn ? "关闭弹幕 (d)" : "开启弹幕 (d)"; onClicked: Prefs.dmOn = !Prefs.dmOn }
                StageButton { objectName: "liveFx"; icon: "parcel"; lit: Prefs.liveFx; tip: Prefs.liveFx ? "关闭礼物特效" : "开启礼物特效"; onClicked: { Prefs.liveFx = !Prefs.liveFx; if (Prefs.liveFx && room.info) Fx.load(room.real_, String(room.info.parent_area_id ?? 0), String(room.info.area_id ?? 0)) } }
            }
            Row {
                anchors { right: parent.right; rightMargin: 12 } y: 42; spacing: 4
                StageButton { id: route_; objectName: "liveLine"; visible: room.lines.length > 1; text: "线路" + (room.line + 1); menu: StageMenu { button: route_; width: 110; height: lineList.implicitHeight; MenuList { id: lineList; tag: "line"; items: room.lines.map((l, i) => ({ name: String(i), text: "线路 " + (i + 1), on: room.line === i, act: () => room.shift(i) })) } } }
                StageButton { id: sharp; objectName: "liveQuality"; visible: room.qualities.length > 0; text: room.qualities.find(q => q.id === room.quality)?.name ?? "清晰度"; menu: StageMenu { button: sharp; width: Math.max(110, 40 + 13 * Math.max(0, ...room.qualities.map(q => q.name.length))); height: sharpList.implicitHeight; MenuList { id: sharpList; tag: "qn"; items: room.qualities.map(q => ({ name: String(q.id), text: q.name, on: room.quality === q.id, act: () => room.pick(q.id) })) } } }
                StageButton { objectName: "livePip"; icon: "pip"; tip: room.floating ? "退出画中画" : "开启画中画"; onClicked: room.floating = !room.floating }
                StageButton { objectName: "liveWeb"; icon: room.mode === "web" ? "webOut" : "webIn"; tip: room.mode === "web" ? "退出网页全屏" : "网页全屏"; onClicked: room.ask(room.mode === "web" ? "normal" : "web") }
                StageButton { objectName: "liveFull"; icon: room.mode === "full" ? "fullOut" : "fullIn"; tip: room.mode === "full" ? "退出全屏 (f)" : "进入全屏 (f)"; onClicked: room.ask(room.mode === "full" ? "normal" : "full") }
            }
        }
        Item { id: pops; anchors.fill: parent }
    }
    // ---- 小窗。画面搬过去，不是另外放一份
    Pip {
        id: pip
        show: view
        title: room.info?.title ?? "直播"
        onBack: { room.floating = false; room.desk.back() }
        onShut: { room.floating = false; if (!room.active) room.close() }
    }
    onFloatingChanged: {
        if (floating) { if (big) ask("normal"); pip.appear(room.Screen); view.parent = pip.holder; rain.parent = pip.holder }
        else { view.parent = picture; rain.parent = sky; settle.restart() }
    }
    Connections { target: view; function onLanded() { if (!room.floating) pip.visible = false } }
    Timer { id: settle; interval: 1000; onTriggered: if (!room.floating && pip.visible) { if (view.held()) restart(); else pip.visible = false } }
    GiftBar { id: goods; room: room.self; visible: !!room.info; x: room.left_; y: slot.y + slot.height; width: room.screenW; z: 2 }
    readonly property alias goods: goods
    readonly property alias fx: fx
    readonly property alias superb: superb
    NoteDialog { id: superb; room: room.self; parent: room.sheets; onClosed: screen.forceActiveFocus() }
    LiveChat { id: chat; room: room.self; x: room.left_ + room.screenW + 12; y: 12; width: room.chatW; height: Math.max(360, 52 + slot.height + 84); visible: !!room.info; onSay: text => room.send(text); onShoot: unique => room.shoot(unique) }
    readonly property var self: room
    // ---- 公告
    Item {
        visible: !!room.info
        // 让开左下角的齿轮
        x: Math.max(room.left_, 76); y: goods.y + goods.height + 10; width: room.screenW - x + room.left_; height: 44
        Label { visible: !!text; width: parent.width; height: 44; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; text: room.host?.room_news?.content ? "公告：" + room.host.room_news.content : ""; px: 13; line: 20; color: Theme.text3 }
    }
    Hollow { visible: !room.info && !!room.wrong; width: parent.width; y: 60; empty: false; retry: true; address: "https://live.bilibili.com/" + room.number; text: room.wrong; desk: room.desk; onAgain: room.open(room.number) }
}
