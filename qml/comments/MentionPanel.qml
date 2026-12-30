import QtQuick
import BiliSpace
import BiliSpace.Core

// 打 @ 的时候弹出来：最近联系的、关注的，继续打字就按名字找
Item {
    id: panel
    property bool open: false
    property string word
    property var groups: []
    property var pick: null
    property int at: 0
    readonly property var flat: [].concat(...groups.map(g => g.items))
    // 装下几条就多高，最多 282
    readonly property real need: groups.reduce((s, g) => s + 26 + g.items.length * 56 - 4, 0)
    width: 220.6; height: 42.6 + Math.min(282, need)
    visible: open && flat.length > 0
    function ask(keyword, done) {
        pick = done
        if (open && keyword === word) return
        word = keyword
        open = true
        soon.restart()
    }
    function shut() { open = false; soon.stop() }
    Timer {
        id: soon
        interval: panel.groups.length ? 200 : 1
        onTriggered: {
            const now = panel.word
            Account.get("/x/v2/reply/at", { keyword: now }, (data, error) => { if (now !== panel.word || error) return; panel.at = 0; panel.groups = (data?.groups ?? []).filter(g => g.items?.length).map(g => ({ group_name: g.group_name, items: g.items })) })
        }
    }
    // 输入框把上下和回车先给这里
    function key(code) {
        if (!visible) return false
        if (code === Qt.Key_Up || code === Qt.Key_Down) { at = (at + (code === Qt.Key_Up ? -1 : 1) + flat.length) % flat.length; show(); return true }
        if (code === Qt.Key_Return || code === Qt.Key_Enter || code === Qt.Key_Tab) { choose(flat[at]); return true }
        if (code === Qt.Key_Escape) { shut(); return true }
        return false
    }
    function show() {
        let y = 0, n = 0
        for (const g of groups) { y += 22; for (let i = 0; i < g.items.length; i++, n++) { if (n === at) { list.goal = list.contentY = Math.max(0, Math.min(list.contentHeight - list.height, Math.max(y + 52 - list.height, Math.min(list.contentY, y)))); return } y += 56 } }
    }
    function choose(one) { const done = pick; shut(); done?.(one.name, String(one.mid)) }
    Shade { corner: 6; blur: 20; offset: Qt.vector2d(0, 4); color: "#40000000" }
    Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.page; borderWidth: 1; borderColor: Theme.dark ? "#36363b" : "#e3e5e7" }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: wheel => wheel.accepted = true }
    Label { x: 12.8; y: 12; height: 18; text: "选择或输入你想@的人"; px: 12; bold: true; color: Theme.text2 }
    Smooth {
        id: list
        x: .8; y: 41.8; width: 219; height: parent.height - 42.6
        contentHeight: panel.need
        Column {
            Repeater {
                model: panel.groups
                Item {
                    id: group
                    required property var modelData
                    required property int index
                    readonly property int first: panel.groups.slice(0, index).reduce((s, g) => s + g.items.length, 0)
                    width: 219; height: 22 + modelData.items.length * 56
                    Label { x: 12; height: 18; text: group.modelData.group_name; px: 12; bold: true; color: Theme.text2 }
                    Repeater {
                        model: group.modelData.items
                        Item {
                            id: man
                            required property var modelData
                            required property int index
                            readonly property int n: group.first + index
                            readonly property int hit: panel.word ? modelData.name.indexOf(panel.word) : -1
                            objectName: "mention-" + n
                            y: 22 + index * 56; width: 215; height: 52
                            Rectangle { anchors.fill: parent; color: Theme.bone; visible: panel.at === man.n || on.hovered }
                            Picture { x: 12; y: 8; width: 36; height: 36; circle: true; address: man.modelData.face }
                            Row {
                                x: 56; y: 8; width: 150; height: 18; clip: true
                                Label { height: 18; text: man.hit < 0 ? man.modelData.name : man.modelData.name.slice(0, man.hit); px: 12; bold: true; color: Theme.text1 }
                                Label { visible: man.hit >= 0; height: 18; text: panel.word; px: 12; bold: true; color: "#00aeec" }
                                Label { visible: man.hit >= 0; height: 18; text: man.hit < 0 ? "" : man.modelData.name.slice(man.hit + panel.word.length); px: 12; bold: true; color: Theme.text1 }
                            }
                            Label { x: 56; y: 26; height: 18; text: (man.modelData.fan >= 1e4 ? Math.floor(man.modelData.fan / 1e3) / 10 + "万" : man.modelData.fan ?? 0) + " 粉丝"; px: 12; bold: true; color: Theme.text3 }
                            HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
                            Tap { onTapped: panel.choose(man.modelData) }
                        }
                    }
                }
            }
        }
    }
}
