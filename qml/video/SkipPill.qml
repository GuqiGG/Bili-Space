import QtQuick
import BiliSpace
import BiliSpace.Core

// 自动跳过恰饭。播到某一段的开头就跳到结尾，右下角冒出一个能撤销的提示。
// 一段只自动跳一次，撤销以后这段不再跳
Item {
    id: pill
    property VideoView view
    property string bvid
    property string cid
    // 番剧和电影没有恰饭
    property bool wanted: true
    property var parts: []
    property var done: ({})
    property var last: null
    property string asked
    readonly property bool on: wanted && Prefs.sponsorCommunityLookup && !!bvid && !!cid
    readonly property string key: on ? bvid + ":" + cid + ":" + Prefs.sponsorSelfPromo : ""
    onKeyChanged: { parts = []; done = {}; asked = ""; leave.stop(); opacity = 0 }
    // 真的开始放才去查，光打开页面不发请求
    function look() {
        if (!key || asked === key || !view.ready || view.paused) return
        asked = key
        const now = key
        Skips.find(bvid, cid, Prefs.sponsorSelfPromo, list => { if (pill && now === pill.key) pill.parts = Array.from(list) })
    }
    function check() {
        const t = view.position
        for (const p of parts) {
            if (done[p.start] || t < p.start || t >= p.end - .5 || t >= p.start + 2) continue
            done = Object.assign({}, done, { [p.start]: true })
            view.seek(p.end)
            last = p; opacity = 1; leave.restart()
            return
        }
    }
    Connections {
        target: pill.view
        enabled: pill.on
        function onPositionChanged() { pill.look(); if (pill.parts.length) pill.check() }
    }
    width: row.width + 22; height: 40
    opacity: 0; visible: opacity > 0
    transform: Translate { y: (1 - pill.opacity) * 8 }
    Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 280; easing: Curves.quick } }
    Timer { id: leave; interval: 4200; onTriggered: pill.opacity = 0 }
    HoverHandler { onHoveredChanged: if (hovered) leave.stop(); else if (pill.opacity > 0) leave.restart() }
    Shade { corner: 8; blur: 24; offset: Qt.vector2d(0, 8); color: "#59000000" }
    Plate { anchors.fill: parent; radius: 12; color: "#eb161618" }
    Row {
        id: row
        x: 14; height: 40; spacing: 10
        Label { height: 40; text: !pill.last ? "" : "已跳过" + (pill.last.own ? "自我推广" : pill.last.brand && pill.last.brand !== "赞助商" ? pill.last.brand + " 广告" : "恰饭片段") + " · " + Math.round(pill.last.end - pill.last.start) + " 秒"; px: 13; bold: true; color: "#f5f5f7" }
        Item {
            objectName: "skipUndo"
            y: 7; width: 50; height: 26
            Plate { anchors.fill: parent; radius: 7; color: hot.hovered ? Qt.lighter(Theme.accent, 1.08) : Theme.accent }
            Label { anchors.centerIn: parent; text: "撤销"; px: 13; bold: true; color: "white" }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: { pill.view.seek(pill.last.start); leave.stop(); pill.opacity = 0 } }
        }
    }
}
