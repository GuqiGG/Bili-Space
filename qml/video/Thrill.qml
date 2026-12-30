import QtQuick
import BiliSpace
import BiliSpace.Core

// 前方高能：「前方高能」「吓死」这类弹幕扎堆的地方算一处，进度条上标黄，快到时提前四秒提醒。
// 规则照旧版：「前方高能」一般提前几秒发，所以往后推三秒；「吓死」是吓到以后发的，往前推一秒半，再找扎堆的地方
Item {
    id: thrill
    property VideoView view
    property DanmakuLayer rain
    readonly property bool on: Prefs.highEnergy
    property var points: []
    property var dismissed: ({})
    property real u: 1
    // 打开开关以后，找完了说一声
    property bool telling: false
    signal say(string text)
    readonly property int lead: 4
    readonly property real next: {
        if (!on || !view?.ready) return -1
        const now = view.position
        for (const t of points) if (now >= t - lead && now < t + 1 && !dismissed[t]) return t
        return -1
    }
    function flip() {
        Prefs.highEnergy = !Prefs.highEnergy
        if (!Prefs.highEnergy) return say("前方高能提醒已关闭")
        say("前方高能提醒已打开，正在找高能的地方…")
        telling = true
        begin()
        settle.restart()
    }
    function begin() { if (on && view?.ready && rain) { rain.whole(view.duration); settle.restart() } }
    function clear() { points = []; dismissed = ({}); telling = false }
    onOnChanged: if (on) begin(); else clear()
    Connections { target: thrill.view; function onReadyChanged() { if (thrill.view.ready) thrill.begin(); else thrill.clear() }
        // 退回去再看，要重新提醒
        function onPositionChanged() { for (const t in thrill.dismissed) if (thrill.view.position < t - thrill.lead - 2) { const left = Object.assign({}, thrill.dismissed); delete left[t]; thrill.dismissed = left; break } } }
    Connections { target: thrill.rain; function onCountChanged() { if (thrill.on) settle.restart() } }
    Timer {
        id: settle
        interval: 500
        onTriggered: {
            if (!thrill.on || !thrill.view.ready) return
            thrill.points = thrill.find(thrill.rain.list(), thrill.view.duration)
            if (!thrill.telling || !thrill.rain.settled) return
            thrill.telling = false
            thrill.say(thrill.points.length ? "这个视频有 " + thrill.points.length + " 处高能，进度条上标黄了" : "这个视频没找到高能的地方")
        }
    }
    readonly property var warn: /前方(高能|核能)|高能(预警|警告|注意|来了|[!！])|^高能$|非战斗人员|胆小(的)?(慎|勿|撤|退|别|快)|心脏不好|保护好(耳朵|心脏)|捂(住)?眼|别回头|跳脸|jump\s*scare/i
    readonly property var react: /吓(死|尿|哭|到|一跳|我一跳|人|疯)|好吓人|妈呀|救命|啊{4,}|卧槽|我草|魂(都)?(吓)?飞|心脏(骤停|病)/i
    readonly property var skip: /系统|上线|[吗？?]/
    function find(items, duration) {
        const len = Math.max(1, Math.ceil(duration) + 6), score = new Array(len).fill(0), smooth = new Array(len).fill(0)
        // 开头几秒是「高能预警系统上线」这类打招呼，带问号的是在问，都不算
        for (const d of items) {
            if (d.at < 8 || skip.test(d.text)) continue
            const w = warn.test(d.text) ? 3 : react.test(d.text) ? 1 : 0, at = d.at + (w === 3 ? 3 : -1.5)
            if (w && at >= 0 && at < len) score[Math.floor(at)] += w
        }
        let top = 0
        for (let i = 0; i < len; i++) { for (let j = Math.max(0, i - 2); j <= Math.min(len - 1, i + 2); j++) smooth[i] += score[j]; top = Math.max(top, smooth[i]) }
        // 弹幕特别多的视频，随手发的「卧槽」也多，门槛跟着抬高；不到最高那处一成半的也不算
        const need = Math.max(6, Math.round(items.length / 2500) * 3, top * .15), peaks = []
        for (let i = 0; i < len; i++) if (smooth[i] >= need && (i === 0 || smooth[i] >= smooth[i - 1]) && (i === len - 1 || smooth[i] > smooth[i + 1])) peaks.push([i, smooth[i]])
        peaks.sort((a, b) => b[1] - a[1])
        const middle = i => { let w = 0, sum = 0; for (let j = Math.max(0, i - 2); j <= Math.min(len - 1, i + 2); j++) { w += score[j]; sum += score[j] * (j + .5) } return w ? Math.round(sum / w * 10) / 10 : i }
        const out = []
        for (const p of peaks) { if (out.length >= 40) break; const t = middle(p[0]); if (out.every(x => Math.abs(x - t) >= 20)) out.push(t) }
        return out.sort((a, b) => a - b)
    }

    visible: next >= 0
    anchors { horizontalCenter: parent?.horizontalCenter; top: parent?.top; topMargin: 18 * u }
    width: row.width + 24; height: 44
    onVisibleChanged: if (visible && !Theme.still) come.restart()
    ParallelAnimation {
        id: come
        NumberAnimation { target: thrill; property: "opacity"; from: 0; to: 1; duration: 320; easing: Curves.ease }
        NumberAnimation { target: thrill; property: "scale"; from: .96; to: 1; duration: 320; easing: Curves.ease }
    }
    Shade { corner: 22; blur: 40; offset: Qt.vector2d(0, 12); color: "#80000000" }
    Rectangle { anchors.fill: parent; radius: 22; color: "#e61c1c1e" }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    Row {
        id: row
        x: 16; height: parent.height; spacing: 12
        Icon { anchors.verticalCenter: parent.verticalCenter; size: 18; name: "bolt"; color: "#ffb21a" }
        Label { height: parent.height; text: "前方高能"; px: 14; bold: true; color: "white" }
        Label { height: parent.height; width: 20; horizontalAlignment: Text.AlignHCenter; text: { const left = Math.ceil(thrill.next - (thrill.view?.position ?? 0)); return left > 0 ? left : "!" } px: 18; bold: true; color: "#ffb21a" }
        component Go: Rectangle {
            property string text
            property bool strong: false
            signal clicked
            anchors.verticalCenter: parent.verticalCenter
            width: said.implicitWidth + 24; height: 28; radius: 14
            color: strong ? "#ffb21a" : hot.hovered ? "#2effffff" : "#1cffffff"
            Label { id: said; anchors.centerIn: parent; text: parent.text; px: 13; bold: true; color: parent.strong ? "#1c1c1e" : "white" }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: parent.clicked() }
        }
        function done() { thrill.dismissed = Object.assign({}, thrill.dismissed, { [thrill.next]: true }) }
        Go { objectName: "thrillSkip"; strong: true; text: "跳过这段"; onClicked: { const to = thrill.next + 5; row.done(); thrill.view.seek(to); thrill.say("已跳过高能片段") } }
        Go { objectName: "thrillOk"; text: "知道了"; onClicked: row.done() }
    }
}
