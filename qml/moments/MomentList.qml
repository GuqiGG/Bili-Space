import QtQuick
import BiliSpace
import BiliSpace.Core

// 从 B站要动态，往下滚自己接着要。host 是只看谁的；feed 是 all（我关注的）、hot（没登录时的热门）或 space（一个人的）；word 不空时是搜这个人的动态
Item {
    id: list
    property var desk
    property var booth
    property string feed: "space"
    property string host: ""
    property string kind: "all"
    property string word: ""
    property alias tiled: flow.tiled
    property alias bare: flow.bare
    property alias gap: flow.gap
    property alias view: flow.view
    property alias base: flow.base
    property alias flow: flow
    property string offset: ""
    // 有没有新动态靠它问
    property string newest: ""
    property int page: 1
    property int total: 0
    property bool busy: false
    property bool done: false
    property bool ready: false
    property string wrong: ""
    property bool gate: false
    property int turn: 0
    readonly property int count: flow.count
    height: flow.count ? flow.height + 80 : 400
    readonly property string features: "itemOpusStyle,listOnlyfans,opusBigCover,onlyfansVote,forwardListHidden,decorationCard,commentsNewVersion,onlyfansAssetsV2,ugcDelete,onlyfansQaCard,avatarAutoTheme"
    signal settled
    function load() { turn++; flow.reset(); offset = ""; page = 1; total = 0; done = false; busy = false; ready = false; wrong = ""; gate = false; more() }
    function more() {
        if (busy || done) return
        const now = turn
        busy = true
        const take = (data, error, code) => {
            if (now !== turn) return
            busy = false; ready = true
            gate = code === -352
            if (error || gate) { wrong = gate ? "" : error; done = true; return }
            if (page === 1 && data?.update_baseline) newest = data.update_baseline
            const got = Array.from(data?.items ?? [])
            // 说还有，给的却全是看过的：到头了，别一直要
            const have = new Set(flow.all.map(i => i.id_str)), stale = !got.some(i => !have.has(i.id_str))
            flow.add(got.filter(i => i.visible !== false && !(feed === "space" && kind === "video" && i.type !== "DYNAMIC_TYPE_AV" && i.type !== "DYNAMIC_TYPE_PGC")))
            total = data?.total ? Number(data.total) : total
            offset = data?.offset ?? ""; page++
            done = stale || (word ? flow.count >= total : !data?.has_more)
        }
        const ask = { offset: offset, timezone_offset: -480, platform: "web", features: features, web_location: feed === "all" ? "333.1365" : "333.1387" }
        if (word) Account.get("/x/polymer/web-dynamic/v1/feed/space/search", { host_mid: host, page: page, offset: offset, keyword: word, features: features, web_location: 333.1387 }, take)
        else if (feed === "hot") Account.get("/x/polymer/web-dynamic/v1/feed/hot", { page: page, platform: "web", features: features, web_location: "333.1365" }, take)
        else if (feed === "all") Account.get("/x/polymer/web-dynamic/v1/feed/all", Object.assign(ask, { page: page }, host ? { host_mid: host } : { type: kind }), take)
        else Account.get("/x/polymer/web-dynamic/v1/feed/space", Object.assign(ask, { host_mid: host, type: kind }), take)
    }
    // 剩下不到一屏半就接着要
    function hungry() { if (!busy && !done && view && base + flow.height - view.contentY - view.height < 900) more() }
    Timer { id: soon; interval: 0; onTriggered: list.hungry() }
    Connections { target: list.view; function onContentYChanged() { soon.restart() } }
    Connections { target: list.booth; function onGone(id) { flow.drop(id) } function onBond(mid, on) { flow.bonds = Object.assign({}, flow.bonds, { [mid]: on }) } }
    MomentFlow { id: flow; width: parent.width; booth: list.booth; onSettled: { list.settled(); soon.restart() } }
    Label { visible: flow.count > 0; anchors.horizontalCenter: parent.horizontalCenter; y: flow.height + 20; height: 40; text: list.wrong ? list.wrong : list.done ? "你已经到达了世界的尽头" : "加载中..."; px: 13; color: Theme.text3 }
    Hollow {
        readonly property bool blank: !list.wrong && !list.gate
        visible: list.ready && !flow.count
        width: parent.width; empty: blank; gate: list.gate; retry: !!list.wrong
        doubt: blank && !list.word && !Account.signedIn
        text: list.wrong || (list.word ? "这里什么都没有~" : list.feed !== "space" ? "还没有动态，去关注几个感兴趣的 UP 主吧" : "空间主人还没投过稿，这里什么也没有...")
        address: list.gate || doubt ? list.feed !== "space" ? "https://t.bilibili.com/" : list.desk.home + "/dynamic" : ""; desk: list.desk; onAgain: list.load()
    }
}
