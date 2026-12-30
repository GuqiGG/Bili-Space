pragma Singleton
import QtQuick
import BiliSpace
import BiliSpace.Core

// 首页预加载：鼠标停在一个视频上，后台先把信息、播放地址和开头几块画面要来，点进去就能放。
// 只备着最近停过的那一个。省内存模式、关掉视频坞时不做
QtObject {
    id: ahead
    readonly property bool on: Prefs.homePreload && Prefs.videoDock && !Prefs.memorySaver
    property string bvid
    // busy 正在要，ready 好了
    property string stage
    property var stash: ({})
    // 视频页，由主窗口给：只有它知道怎么挑清晰度
    property Item page: null
    property var aimed: null
    property int turn: 0
    property Timer late: Timer { interval: 260; onTriggered: if (ahead.aimed) ahead.fetch(ahead.aimed) }
    // 鼠标碰到了一个视频，视频页该准备了
    signal near
    function aim(card) { near(); if (!on || !card?.bvid || !card.cid || card.bvid === bvid) return; aimed = card; late.restart() }
    function calm(card) { if (aimed === card) aimed = null }
    function key(path, query) { return path + JSON.stringify(query) }
    function detail(bvid) { return ["/x/web-interface/view/detail", { bvid: bvid }] }
    function where(bvid, cid) { return ["/x/player/playurl", { bvid: bvid, cid: cid, qn: Prefs.playerQuality, fnval: 4048, fnver: 0, fourk: 1 }] }
    function fetch(card) {
        const now = ++turn, cid = String(card.cid)
        bvid = card.bvid; stage = "busy"; stash = ({})
        let left = 3
        const got = (ask, data) => {
            if (now !== turn) return
            stash[key(ask[0], ask[1])] = { data: data, at: Date.now() }
            if (--left === 0) stage = "ready"
        }
        const fail = () => { if (now === turn) { bvid = ""; stage = ""; stash = ({}) } }
        const one = detail(card.bvid), two = where(card.bvid, cid)
        Account.get(one[0], one[1], (data, error) => { if (error) fail(); else got(one, data) })
        Account.get(two[0], two[1], (data, error) => {
            if (error) return fail()
            got(two, data)
            const pick = page?.scout(data)
            if (pick && now === turn && Prefs["pref-btr"]) Nodes.warm(pick.videos, pick.audios)
            // 开头几块要一点时间
            settle.now = now; settle.done = got; settle.restart()
        })
    }
    property Timer settle: Timer { property int now; property var done; interval: 350; onTriggered: done(["warm", {}], null) }
    // 视频页要数据时先来这里拿，拿到就不用再问。播放地址放久了会失效
    function take(path, query) {
        const k = key(path, query), hit = stash[k]
        if (!hit || Date.now() - hit.at > 600000) return null
        delete stash[k]
        return hit
    }
}
