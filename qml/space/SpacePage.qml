import QtQuick
import BiliSpace
import BiliSpace.Core

// 个人主页。头图、标签栏在这里，每个标签的内容是单独的文件，用 desk 找回这里要东西
Item {
    id: page
    // 现在看的是：mid、tab，还有各标签自己的条件（sub、order、page、word、list、folder、group）
    property var what: ({ mid: "", tab: "home" })
    property string shown: ""
    property var info: null
    property var fame: ({})
    property var stats: ({})
    property var counts: ({})
    property var setup: ({})
    property string notice: ""
    property string problem: ""
    property int bond: 0
    property bool blocked: false
    property int turn: 0
    property real landing: 0
    property var laters: ({})
    // 关注状态：mid 到 0、1、2。各标签共用
    property var bonds: ({})
    readonly property string mid: what.mid
    readonly property string tab: what.tab || "home"
    readonly property bool mine: Account.signedIn && mid === String(Account.me.mid ?? "")
    readonly property real offset: view.contentY
    readonly property bool scrolled: view.contentY > height * .6
    readonly property Item part: body.item
    signal go(var next)
    signal play(var card)
    signal space(string mid)
    signal web(string url)
    signal say(string text)
    signal login
    // 去稍后再看
    signal later
    signal look(var pictures, int at)
    signal save(string address)
    signal files
    signal freed
    // 动态要用的浮层；标签里要知道的滚动层和自己从哪开始
    property Item sheets
    readonly property alias booth: booth_
    readonly property alias scroller: view
    readonly property real partY: body.y

    readonly property real pad: (width < 1560 ? 60 : 140) + Math.max(0, (width - 280 - 1980) / 2)
    readonly property real inner: width - pad * 2
    readonly property int columns: width < 960 ? 3 : width < 1340 ? 4 : 5
    readonly property real asideW: width < 960 ? 0 : width < 1760 ? 240 : 300
    // 左边那列粘住的时候要往下挪多少
    readonly property real stick: Math.max(0, view.contentY - 150)
    readonly property string home: "https://space.bilibili.com/" + mid

    function change(more, fresh) { go(Object.assign(fresh ? { mid: mid, tab: tab } : {}, fresh ? {} : what, more)) }
    function visit(name, more) { go(Object.assign({ mid: mid, tab: name }, more ?? {})) }
    function open(next, y) {
        const other = next.mid !== mid
        // 从视频退回来，东西还在
        if (!other && shown === (next.tab || "home") && !problem && info && JSON.stringify(next) === JSON.stringify(what)) return
        const same = !other && shown === (next.tab || "home")
        landing = y || 0
        wait.stop()
        what = next
        if (other) { clear(); load() }
        view.contentY = same && landing === 0 ? Math.min(view.contentY, 136) : 0
        view.goal = view.contentY
        if (same) body.item?.load(); else { shown = ""; shown = tab }
    }
    function reload() { const to = shown; shown = ""; load(); shown = to }
    function clear() { info = null; fame = ({}); stats = ({}); counts = ({}); setup = ({}); notice = ""; problem = ""; topFilm = null; bests = []; line_ = null; bond = 0; blocked = false }
    function toTop() { view.glide(0, 420) }
    function scrollTo(y) { view.contentY = view.goal = Math.max(0, Math.min(y, view.contentHeight - view.height)) }
    // 标签里的东西来了：回到上次滚到的地方
    function settled() { if (landing) Qt.callLater(() => { view.fit(); scrollTo(landing); landing = 0 }) }
    function amount(n) { return Words.amount(n ?? 0) }
    // 上面那排数字网页是直接舍掉零头的，不四舍五入
    function cut(n) { const v = n ?? 0, one = v >= 1e8 ? 1e7 : v >= 1e4 ? 1e3 : 1; return Words.amount(Math.floor(v / one) * one) }

    function load() {
        const now = ++turn, id = mid
        const ask = (path, query, take) => Account.get(path, query, (data, error, code) => { if (now === turn) take(data, error, code) })
        problem = ""
        ask("/x/space/wbi/acc/info", { mid: id, token: "", platform: "web", web_location: 1550101 }, (data, error, code) => {
            if (data?.mid) { info = data; if (data.is_followed && !bond) bond = 1; return }
            // 要验证的时候换成名片接口，名字头像还是有的
            ask("/x/web-interface/card", { mid: id, photo: true }, (more, wrong) => {
                const c = more?.card
                if (!c) { problem = code === -404 ? "这个用户不存在" : wrong || error || "获取空间up主信息发生错误"; return }
                info = { mid: c.mid, name: c.name, face: c.face, sign: c.sign, level: c.level_info?.current_level ?? 0, sex: c.sex, official: c.Official, vip: c.vip, top_photo_v2: { l_img: more.space?.l_img ?? "" }, live_room: null, thin: true }
            })
        })
        ask("/x/relation/stat", { vmid: id }, data => { if (data) fame = data })
        ask("/x/space/navnum", { mid: id }, data => { if (data) counts = data })
        ask("/x/space/notice", { mid: id }, data => notice = typeof data === "string" ? data.split("\n").map(l => Words.plain(l)).join("\n").trim() : "")
        askShown()
        ask("/x/space/setting", { mid: id }, data => { if (data) setup = data })
        ask("/x/space/upstat", { mid: id }, data => { if (data) stats = data })
        if (Account.signedIn && !mine) ask("/x/space/wbi/acc/relation", { mid: id }, data => { const n = data?.relation?.attribute ?? 0; blocked = n >= 128; bond = n === 6 ? 2 : n > 0 && n < 128 ? 1 : 0 })
    }
    Connections { target: Account; function onSwitched() { page.laters = ({}); page.bonds = ({}); if (page.visible && page.mid) { page.clear(); page.reload() } } }

    // 换了头图以后只重新要一次资料
    function askInfo() { const now = turn; Account.get("/x/space/wbi/acc/info", { mid: mid, token: "", platform: "web", web_location: 1550101 }, (data, error) => { if (now === turn && data?.mid) info = data }) }
    readonly property alias skin: skin
    signal pickBanner
    onMidChanged: skin.shut()
    SkinPanel { id: skin; desk: page; width: parent.width; onPick: page.pickBanner() }
    // ---- 自己的主页：签名、公告、置顶视频、代表作
    property var topFilm: null
    property var bests: []
    function editSign() {
        writer.ask({ title: "个性签名", text: info?.sign ?? "", hint: "编辑个性签名", most: 70, rows: 3, empty: true }, (text, shut) => Account.post("/x/member/web/sign/update", { user_sign: text }, (data, error) => { if (error) return say("修改个性签名失败：" + error); shut(); info = Object.assign({}, info, { sign: text }); say("修改个性签名成功") }))
    }
    function editNotice() {
        writer.ask({ title: "公告", text: notice, hint: "写点什么告诉来的人", most: 150, rows: 5, empty: true }, (text, shut) => Account.post("/x/space/notice/set", { notice: text }, (data, error) => { if (error) return say("修改公告失败，" + error); shut(); notice = text; say("公告修改成功") }))
    }
    function askShown() {
        const now = turn, id = mid
        Account.get("/x/space/top/arc", { vmid: id }, (data, error) => { if (now === turn) topFilm = !error && data?.bvid ? Object.assign(Words.film(data), { reason: data.reason ?? "" }) : null })
        if (mine) Account.get("/x/space/masterpiece", { vmid: id }, (data, error) => { if (now === turn && !error) bests = Array.from(data ?? []).map(v => String(v.aid)) })
    }
    function cardMenu(from, card) {
        const at = from.mapToItem(page, 0, from.height + 4), top = String(topFilm?.aid ?? "") === String(card.aid), best = bests.includes(String(card.aid))
        ownMenu.card = card; ownMenu.items = [[top ? "取消置顶" : "设为置顶视频", top ? "untop" : "top"], [best ? "取消代表作" : "设为代表作", best ? "unbest" : "best"]]
        ownMenu.x = Math.max(8, Math.min(page.width - ownMenu.width - 8, at.x)); ownMenu.y = at.y; ownMenu.open = true
    }
    function pin(what_, card) {
        const post = (path, form, good, shut) => Account.post(path, form, (data, error) => { if (error) return say(error); shut?.(); say(good); askShown() })
        if (what_ === "top") writer.ask({ title: "设置置顶视频", hint: "请输入置顶理由", most: 40, empty: true, word: "确定" }, (text, shut) => post("/x/space/top/arc/set", { aid: card.aid, reason: text }, "设置置顶视频成功", shut))
        else if (what_ === "untop") post("/x/space/top/arc/cancel", { aid: card.aid }, "已取消置顶")
        else post("/x/space/masterpiece/" + (what_ === "best" ? "add" : "cancel"), { aid: card.aid }, what_ === "best" ? "设置代表作成功" : "已取消代表作")
    }
    // 一个一个来，隔一会儿一次，太快 B站会拦。出错就停
    property var line_: null
    function oneByOne(list, act, over) { line_ = { left: list.slice(), act: act, over: over, done: [] }; step_() }
    function step_() {
        const l = line_
        if (!l) return
        if (!l.left.length) { line_ = null; return l.over(l.done, "") }
        const one = l.left.shift()
        l.act(one, error => { if (line_ !== l) return; if (error) { line_ = null; return l.over(l.done, error) } l.done.push(one); gap.restart() })
    }
    Timer { id: gap; interval: App.testing ? 20 : 400; onTriggered: page.step_() }
    readonly property alias writing: writer
    readonly property alias grouping: grouper
    readonly property alias asking: sure_

    // ---- 关注、拉黑、稍后再看、播放全部
    function follow(id, was, done) {
        if (!Account.signedIn) return login()
        Account.post("/x/relation/modify", { fid: id, act: was ? 2 : 1, re_src: 11 }, (data, error) => { if (error) return say(error); say(was ? "取消关注成功(ง •̀_•́)ง" : "关注成功(ง •̀_•́)ง"); done() })
    }
    function followHere() { const was = bond > 0; follow(mid, was, () => { bond = was ? 0 : 1; fame = Object.assign({}, fame, { follower: (fame.follower ?? 0) + (was ? -1 : 1) }) }) }
    function block() {
        if (!Account.signedIn) return login()
        const off = blocked
        Account.post("/x/relation/modify", { fid: mid, act: off ? 6 : 5, re_src: 11 }, (data, error) => { if (error) return say(error); blocked = !off; if (blocked) bond = 0; say(off ? "解除拉黑成功" : "拉黑成功") })
    }
    function askBonds(list) {
        const ids = list.filter(id => !(id in bonds))
        if (!Account.signedIn || !ids.length) return
        Account.get("/x/relation/relations", { fids: ids.join(",") }, (data, error) => { if (error) return; const next = Object.assign({}, bonds); for (const id of ids) { const n = data?.[id]?.attribute ?? 0; next[id] = n === 6 ? 2 : n > 0 && n < 128 ? 1 : 0 } bonds = next })
    }
    function keep(card) {
        if (!Account.signedIn) return login()
        const on = !laters[card.bvid]
        Account.post(on ? "/x/v2/history/toview/add" : "/x/v2/history/toview/del", { aid: card.aid }, (done, error, code) => { if (error) return say(code === 90001 ? "稍后再看满了，先清理一些" : error); laters = Object.assign({}, laters, { [card.bvid]: on }) })
    }
    // 从头放，放完一个接着下一个
    function playAll(title, films) {
        const items = films.filter(f => f.bvid && !f.gone).map(f => ({ title: f.title, length: f.seconds, bvid: f.bvid, aid: f.aid, cid: f.cid || "", cover: f.cover }))
        if (items.length) play(Object.assign({}, items[0], { queue: { title: title, items: items } }))
    }

    // 投稿列表。B站嫌太快就等一会儿再问一次，只补一次
    function posts(query, take) {
        const ask = Object.assign({ mid: mid, order_avoided: true, platform: "web", web_location: 333.1387 }, query)
        Account.get("/x/space/wbi/arc/search", ask, (data, error, code) => { if (code !== -799) return take(data, error, code); wait.again = () => Account.get("/x/space/wbi/arc/search", ask, take); wait.restart() })
    }
    Timer { id: wait; property var again; interval: 1500; onTriggered: again() }

    // ---- 标签
    readonly property var tabs: {
        const c = counts, list = [["主页", "home", "house", "#0eb350", 0], ["动态", "dynamic", "windmill", "#ff6699", 0], ["投稿", "video", "posted", "#00aeec", (c.video ?? 0) + (c.opus ?? 0) + (c.audio ?? 0)], ["合集和系列", "lists", "stack", "#00aeec", ((mine ? c.channel?.master : c.channel?.guest) ?? 0) + (c.season_num ?? 0)]]
        const open = setup.privacy ?? {}
        if (mine || (open.fav_video === 1 && (c.favourite?.guest ?? 0) > 0)) list.push(["收藏", "fav", "star5", "#ffb027", (mine ? c.favourite?.master : c.favourite?.guest) ?? 0])
        if (mine || (open.bangumi === 1 && (c.bangumi ?? 0) + (c.cinema ?? 0) > 0)) list.push(["追番追剧", "shows", "heart", "#f85a54", 0])
        if (mine) list.push(["设置", "setting", "hexagon", "#00aeec", 0])
        return list
    }

    Rectangle { anchors.fill: parent; color: Theme.page }
    Smooth {
        id: view
        objectName: "spaceView"
        anchors.fill: parent
        function fit() { contentHeight = Math.max(200 + 30 + (body.item?.height ?? 0) + 60, height) }
        onContentYChanged: Qt.callLater(page.hungry)
        SpaceHead { width: view.width; height: 136; desk: page }
        Loader {
            id: body
            x: page.pad
            y: page.shown === "fav" || page.shown === "follow" || page.shown === "fans" ? 200 : 230
            width: page.inner
            // 名字头像先出来，内容等知道是谁的空间再要
            // 先清空再放新的，一次只建一个。分页里有叫 page 的属性，所以从这里拿 desk
            readonly property var desk: page
            sourceComponent: !page.shown || !page.info ? null : ({ home: homePart, dynamic: dynamicPart, video: videoPart, search: videoPart, lists: listsPart, fav: favPart, shows: showsPart, follow: peoplePart, fans: peoplePart, setting: settingPart })[page.shown] ?? homePart
            onLoaded: { item.load(); Qt.callLater(view.fit) }
        }
        Connections { target: body.item; function onHeightChanged() { Qt.callLater(view.fit); Qt.callLater(page.hungry) } }
        Hollow { visible: !!page.problem; y: 260; width: view.width; text: page.problem; retry: true; desk: page; onAgain: page.reload() }
    }
    function hungry() { if (visible && view.contentHeight - view.contentY - view.height < 900) body.item?.more?.() }
    onVisibleChanged: if (!visible) booth_.shut()
    SpaceBar { id: bar; y: Math.max(0, 136 - view.contentY); width: parent.width; desk: page }

    MomentDesk {
        id: booth_
        anchors.fill: parent
        sheets: page.sheets; view: view
        onPlay: card => page.play(card)
        onSpace: mid => page.space(mid)
        onWeb: url => page.web(url)
        onSay: text => page.say(text)
        onLogin: page.login()
        onLook: (pictures, at) => page.look(pictures, at)
        onSave: address => page.save(address)
        onFiles: page.files()
        onFreed: page.freed()
        onBond: (mid, on) => { page.bonds = Object.assign({}, page.bonds, { [mid]: on ? 1 : 0 }); if (mid === page.mid) page.bond = on ? 1 : 0 }
        // 置顶、转发以后重新要一次
        onPosted: if (page.mine && page.tab === "dynamic") late.restart()
    }
    Timer { id: late; interval: 1500; onTriggered: if (page.visible && page.tab === "dynamic") body.item?.load() }
    Component { id: homePart; SpaceHome { desk: body.desk } }
    Component { id: dynamicPart; SpaceMoments { desk: body.desk } }
    Component { id: videoPart; SpaceVideos { desk: body.desk } }
    Component { id: listsPart; SpaceLists { desk: body.desk } }
    Component { id: favPart; SpaceFavs { desk: body.desk } }
    Component { id: showsPart; SpaceShows { desk: body.desk } }
    Component { id: peoplePart; SpacePeople { desk: body.desk } }
    Component { id: settingPart; SpaceSettings { desk: body.desk } }
    WriteDialog { id: writer; parent: page.sheets; onClosed: page.freed() }
    GroupDialog { id: grouper; parent: page.sheets; onSay: text => page.say(text); onClosed: page.freed() }
    AskDialog { id: sure_; parent: page.sheets; onClosed: page.freed() }
    PopCard {
        id: ownMenu
        property var card: null
        property var items: []
        width: 140; height: items.length * 36 + 12; corner: 6; plain: true; small: .94; originX: 0; originY: 0
        color: Theme.dark ? "#29292e" : "#ffffff"
        z: 6
        Column {
            y: 6
            Repeater {
                model: ownMenu.items
                Item {
                    id: choice_
                    required property var modelData
                    objectName: "own-" + modelData[1]
                    width: ownMenu.width; height: 36
                    Rectangle { anchors.fill: parent; color: Theme.text1; opacity: lit.hovered ? .07 : 0 }
                    Label { x: 16; height: 36; text: choice_.modelData[0]; px: 13; bold: true; color: lit.hovered ? "#00aeec" : Theme.text1 }
                    HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: { ownMenu.open = false; page.pin(choice_.modelData[1], ownMenu.card) } }
                }
            }
        }
        readonly property bool wanted: hovered || !open
        onWantedChanged: if (wanted) going.stop(); else going.restart()
        Timer { id: going; interval: 1500; onTriggered: ownMenu.open = false }
    }
}
