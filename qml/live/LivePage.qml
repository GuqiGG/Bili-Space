import QtQuick
import BiliSpace
import BiliSpace.Core

// 直播：没有房间号是首页，有就是那一间
Item {
    id: page
    property var what: ({})
    property Item overlay
    property Item sheets
    // 一定要用网页开的：上舰
    signal site(string url)
    property bool shown: false
    readonly property string number: what.room ? String(what.room) : ""
    readonly property alias room: room
    readonly property alias lobby: lobby
    signal go(var next)
    signal space(string mid)
    signal web(string url)
    signal say(string text)
    signal login
    signal full(bool on)
    // 花钱多的再确认一次；从小窗回来
    signal sure(string title, string text, string word, var act)
    signal back
    readonly property var self: page
    readonly property real offset: lobby.view.contentY
    readonly property bool scrolled: !number && lobby.view.contentY > height * .6
    function open(next, y) {
        const same = shown && JSON.stringify(next ?? {}) === JSON.stringify(what)
        what = next ?? {}
        shown = true
        if (number) { if (room.number !== number || !room.info) room.open(number); return }
        room.close()
        if (same && lobby.cards.length && y !== undefined) return
        lobby.load()
        lobby.view.contentY = lobby.view.goal = 0
    }
    function reload() { if (number) room.open(number); else { lobby.load(); lobby.view.contentY = lobby.view.goal = 0 } }
    function toTop() { lobby.view.glide(0, 420) }
    function scrollTo(y) { const v = lobby.view; v.contentY = v.goal = Math.max(0, Math.min(y, v.contentHeight - v.height)) }
    property var launcher: null
    function ask(mode) {
        const was = room.mode
        if (was === mode) return
        const act = () => { room.mode = mode; if ((mode === "full") !== (was === "full")) full(mode === "full"); room.screen.forceActiveFocus() }
        if (visible && launcher && room.number && !room.floating) launcher.go(room.screen, was, mode, act); else act()
    }
    // 离开就停，不在后面偷偷放
    onVisibleChanged: if (!visible && !room.floating) { room.close(); shown = shown && !number }
    Rectangle { anchors.fill: parent; color: Theme.page }
    LiveHome { id: lobby; anchors.fill: parent; visible: !page.number; desk: page.self }
    LiveRoom { id: room; anchors.fill: parent; visible: !!page.number; desk: page.self; overlay: page.overlay; sheets: page.sheets; onAsk: mode => page.ask(mode) }
}
