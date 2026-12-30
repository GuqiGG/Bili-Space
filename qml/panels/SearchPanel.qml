import QtQuick
import BiliSpace
import BiliSpace.Core

// 搜索框下面那块：没打字时是搜索历史，打了字是联想。两份内容都在 Search 里
PopCard {
    id: panel
    readonly property var history: Search.history
    readonly property var hints: Search.hints
    // 键盘选到第几条
    property int at: -1
    property bool all: false
    property bool typing: false
    readonly property real u: Theme.ui
    readonly property var list: typing ? hints : all ? history : history.slice(0, 6)
    onListChanged: at = -1
    signal chosen(string term)
    corner: 21 * u
    rise: -4
    small: .98
    smallY: .88
    enterMs: 180
    fadeAt: 1
    height: body.implicitHeight + 32 * u
    onOpenChanged: if (open) { at = -1; all = false }

    function move(by) {
        if (!list.length) return
        at = at < 0 ? (by < 0 ? list.length - 1 : 0) : (at + by + list.length) % list.length
    }
    Column {
        id: body
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 * panel.u }
        spacing: 0
        Item {
            width: parent.width
            height: 31.4 * panel.u
            Label { y: 5 * panel.u; height: 14.4 * panel.u; text: panel.typing ? "猜你想搜" : "搜索历史"; color: Theme.muted; px: 11 * panel.u; tracking: .4 * panel.u }
            Link { objectName: "pastClear"; visible: panel.history.length > 0 && !panel.typing; anchors.right: parent.right; y: 12.2 * panel.u - height / 2; text: "清空"; color: Theme.muted; onClicked: Search.clear() }
        }
Label { visible: !panel.list.length && !!text; leftPadding: 2 * panel.u; height: 27.7 * panel.u; bottomPadding: 12 * panel.u; text: panel.typing ? Search.hintNote : "暂无搜索历史"; color: Theme.muted; px: 12 * panel.u }
        Repeater {
            model: panel.typing ? panel.hints : []
            Item {
                id: hint
                required property string modelData
                required property int index
                readonly property bool on: hot.hovered || panel.at === index
                objectName: "hint-" + index
                width: body.width; height: 39 * panel.u
                scale: Theme.bounce && hot.hovered ? 1.03 : 1
                Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 650; easing: Curves.spring } }
                Plate { anchors.fill: parent; radius: 12 * panel.u; color: hint.on ? Theme.field : Qt.alpha(Theme.field, 0); Behavior on color { ColorAnimation { duration: 140 } } }
                Label { x: 10 * panel.u; width: parent.width - 20 * panel.u; height: parent.height; elide: Text.ElideRight; text: hint.modelData; px: 13 * panel.u; color: hint.on ? Theme.accent : Theme.ink; Behavior on color { ColorAnimation { duration: 140 } } }
                Accessible.role: Accessible.ListItem
                Accessible.name: modelData
                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: panel.chosen(hint.modelData) }
            }
        }
        Flow {
            visible: !panel.typing && panel.history.length > 0
            width: parent.width
            spacing: 7 * panel.u
            Repeater {
                model: panel.typing ? [] : panel.list
                Item {
                    id: chip
                    required property string modelData
                    required property int index
                    objectName: "past-" + index
                    // 窄的时候不能伸到面板外面
                    readonly property real room: Math.min(200 * panel.u, body.width - 40 * panel.u)
                    width: Math.min(word.implicitWidth, room) + 40 * panel.u
                    height: 26 * panel.u
                    scale: Theme.bounce && over.hovered ? 1.06 : 1
                    Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 650; easing: Curves.spring } }
                    Plate { anchors.fill: parent; radius: 9 * panel.u; color: Theme.field }
                    Label { id: word; x: 9 * panel.u; width: Math.min(implicitWidth, chip.room); anchors.verticalCenter: parent.verticalCenter; text: chip.modelData; elide: Text.ElideRight; px: 12 * panel.u; color: over.hovered || panel.at === chip.index ? Theme.accent : Theme.ink }
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: event => event.position.x > chip.width - 24 * panel.u ? Search.remove(chip.modelData) : panel.chosen(chip.modelData) }
                    Icon { objectName: "pastDrop-" + chip.index; anchors { right: parent.right; rightMargin: 7 * panel.u; verticalCenter: parent.verticalCenter } name: "close"; size: 11 * panel.u; stroke: 2.4; color: Theme.muted }
                }
            }
        }
        Item { visible: !panel.typing && panel.history.length > 0; width: 1; height: 14 * panel.u }
        Link { objectName: "pastMore"; visible: !panel.typing && panel.history.length > 6; text: panel.all ? "收起历史" : "更多历史"; color: Theme.muted; onClicked: panel.all = !panel.all }
    }
}
