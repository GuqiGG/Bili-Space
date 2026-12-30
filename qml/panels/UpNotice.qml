import QtQuick
import QtQuick.Window
import BiliSpace
import BiliSpace.Core

// 关注的 UP 发了新视频：屏幕右下角从右边滑进来。最多三条，十二秒没碰自己收起
Window {
    id: notice
    objectName: "upNotice"
    property var items: []
    // 全屏时先攒着
    property bool hold: false
    property var waiting: []
    property real slide: 0
    signal go(string bvid)
    readonly property var phrases: ["冲冲冲！", "抢前排！", "走走走！"]
    transientParent: null
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint | Qt.WindowDoesNotAcceptFocus | (App.testing ? Qt.WindowStaysOnBottomHint : Qt.WindowStaysOnTopHint)
    color: "transparent"
    width: 392; height: Math.max(60, box.height + 32)
    readonly property rect area: { const watch = [visible, Shell.zoom]; return Shell.area() }
    x: Math.round(area.x + area.width - width + (1 - slide) * width); y: Math.round(area.y + area.height - height)
    visible: false
    Behavior on slide { enabled: !Theme.still; NumberAnimation { duration: 420; easing: Curves.ease } }
    onSlideChanged: if (slide === 0 && !items.length) visible = false
    onHoldChanged: if (!hold && waiting.length) { const all = waiting; waiting = []; show(all) }

    function show(list) {
        if (hold) { waiting = list.concat(waiting).slice(0, 3); return }
        items = list.filter(v => !items.some(o => o.bvid === v.bvid)).map(v => Object.assign({ word: phrases[Math.floor(Math.random() * phrases.length)] }, v)).concat(items).slice(0, 3)
        visible = true; slide = 1; rest.restart()
    }
    function drop(bvid) { items = items.filter(v => v.bvid !== bvid); if (!items.length) leave() }
    function leave() { slide = 0; away.restart() }
    Timer { id: away; interval: Theme.still ? 1 : 430; onTriggered: { notice.items = []; notice.visible = false } }
    Timer { id: rest; interval: 12000; onTriggered: if (over.hovered) restart(); else notice.leave() }

    // 每四分钟查一次。第一次查只记下最新的时间，不弹
    function check() {
        if (!Prefs.upNotify || !Account.signedIn) return
        Account.get("/x/polymer/web-dynamic/v1/feed/all", { timezone_offset: -480, type: "video", page: 1 }, (data, error) => {
            if (error) return
            const list = Array.from(data?.items ?? []).map(i => { const a = i.modules?.module_author ?? {}, v = i.modules?.module_dynamic?.major?.archive ?? {}; return { bvid: v.bvid ?? "", title: v.title ?? "", cover: v.cover ?? "", name: a.name ?? "", face: a.face ?? "", at: Number(a.pub_ts) || 0 } }).filter(v => /^BV\w{10}$/.test(v.bvid) && v.at)
            if (!list.length) return
            let seen = {}
            try { seen = JSON.parse(Prefs.upSeen || "{}") } catch (e) {}
            const me = String(Account.me.mid), before = Number(seen[me]) || 0
            seen[me] = Math.max(before, ...list.map(v => v.at))
            Prefs.upSeen = JSON.stringify(seen)
            if (!before) return
            const fresh = list.filter(v => v.at > before && Date.now() / 1000 - v.at < 6 * 3600).sort((a, b) => b.at - a.at).slice(0, 3)
            if (fresh.length) show(fresh)
        })
    }
    Timer { interval: 45000; running: !App.testing; onTriggered: { notice.check(); often.start() } }
    Timer { id: often; interval: 240000; repeat: true; onTriggered: notice.check() }

    Item {
        id: box
        x: 16; y: 16; width: 360; height: column.height + 8
        HoverHandler { id: over }
        Shade { corner: 14; blur: 22; offset: Qt.vector2d(0, 5); color: "#60000000" }
        Plate { anchors.fill: parent; radius: 14; color: Theme.dark ? "#1f2023" : "white" }
        Column {
            id: column
            width: parent.width
            Item {
                width: parent.width; height: 36
                Label { x: 14; height: 36; text: "UP 主更新"; px: 12; bold: true; color: Theme.text2 }
                component Flat: Item {
                    property string text
                    signal clicked
                    height: 26; width: said.implicitWidth + 16
                    Rectangle { anchors.fill: parent; radius: 6; color: Theme.dark ? "#2a2b2f" : "#f1f2f3"; opacity: hot.hovered ? 1 : 0 }
                    Label { id: said; anchors.centerIn: parent; text: parent.text; px: 12; color: hot.hovered ? Theme.text1 : Theme.text2 }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: parent.clicked() }
                }
                Row { anchors { right: parent.right; rightMargin: 8 } y: 6; spacing: 2; Flat { text: "关闭通知"; onClicked: { Prefs.upNotify = false; notice.leave() } } Flat { text: "✕"; onClicked: notice.leave() } }
            }
            Repeater {
                model: notice.items
                Item {
                    id: row
                    required property var modelData
                    width: column.width; height: 88
                    Picture { id: art; x: 14; y: 12; width: 112; height: 63; radius: 8; plain: true; address: row.modelData.cover }
                    Rectangle { x: 17; y: 44; width: 27; height: 27; radius: 13.5; color: "white"; Picture { anchors.centerIn: parent; width: 24; height: 24; circle: true; address: row.modelData.face } }
                    Row { x: 138; y: 10; height: 20; Label { raw: true; width: Math.min(implicitWidth, 140); elide: Text.ElideRight; height: 20; text: row.modelData.name; px: 14; bold: true; color: Theme.text1 } Label { height: 20; text: " 更新啦！"; px: 14; bold: true; color: Theme.text1 } }
                    Label { raw: true; x: 138; y: 32; width: parent.width - 152; height: 18; elide: Text.ElideRight; text: row.modelData.title; px: 12; color: Theme.text2 }
                    Row {
                        anchors { right: parent.right; rightMargin: 14 } y: 52; spacing: 8
                        component Act: Rectangle {
                            property string text
                            property bool strong: false
                            signal clicked
                            width: word.implicitWidth + 28; height: 28; radius: 8
                            color: strong ? Theme.accent : Theme.dark ? "#2a2b2f" : "#f1f2f3"
                            scale: tap.pressed ? .95 : 1
                            Label { id: word; anchors.centerIn: parent; text: parent.text; px: 13; bold: parent.strong; color: parent.strong ? "white" : Theme.text2 }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            Tap { id: tap; onTapped: parent.clicked() }
                        }
                        Act { text: "不看"; onClicked: notice.drop(row.modelData.bvid) }
                        Act { strong: true; text: row.modelData.word; onClicked: { const id = row.modelData.bvid; notice.drop(id); notice.go(id) } }
                    }
                }
            }
        }
    }
    function state() { return { notice: true, visible: visible, slide: slide, names: items.map(v => v.name + "：" + v.title), waiting: waiting.length, x: x, y: y, width: width, height: height, words: items.map(v => v.word) } }
    function photo(file) { box.grabToImage(got => got.saveToFile(file)); return true }
}
