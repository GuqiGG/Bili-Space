import QtQuick
import BiliSpace

// 控制栏上的一个按钮：图标或者文字，可以带一个弹出框（写在里面）
Item {
    id: button
    property string icon
    property string text
    // 开着的功能，字变蓝
    property bool lit: false
    property real u: 1
    property string tip
    // 子项里的 StageMenu
    property Item menu: null
    readonly property bool hovered: over.hovered || (menu?.hovered ?? false)
    signal clicked
    width: (text ? words.implicitWidth + 10 : 36) * (text ? 1 : u)
    height: 35 * u
    Accessible.role: Accessible.Button
    Accessible.name: tip || text
    Accessible.onPressAction: clicked()
    onHoveredChanged: if (menu) { if (hovered) { shut.stop(); menu.open = true } else shut.restart() }
    Timer { id: shut; interval: 160; onTriggered: if (button.menu) button.menu.open = false }

    // 「字幕」牌子，关着的时候多一道斜杠
    CaptionMark { visible: button.icon.startsWith("words"); anchors.horizontalCenter: parent.horizontalCenter; size: 22 * button.u; off: button.icon === "wordsOff"; opacity: over.hovered ? 1 : .9; scale: tap.pressed ? .9 : 1; Behavior on scale { NumberAnimation { duration: 120 } } }
    DmIcon { visible: button.icon.startsWith("dm"); anchors.horizontalCenter: parent.horizontalCenter; size: 22 * button.u; name: button.icon; color: Qt.rgba(1, 1, 1, over.hovered ? 1 : .9) }
    Icon { visible: !!button.icon && !button.icon.startsWith("dm") && !button.icon.startsWith("words"); anchors.horizontalCenter: parent.horizontalCenter; y: 0; size: 22 * button.u; name: visible ? button.icon : ""; color: Qt.rgba(1, 1, 1, over.hovered ? 1 : .9); scale: tap.pressed ? .9 : 1; Behavior on scale { NumberAnimation { duration: 120 } } }
    Label { id: words; visible: !!button.text; anchors.horizontalCenter: parent.horizontalCenter; y: 0; height: 22 * button.u; text: button.text; bold: true; px: 14 * (button.u > 1 ? 1.14 : 1); color: button.lit ? "#00aeec" : Qt.rgba(1, 1, 1, button.hovered ? 1 : .8) }
    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
    Tap { id: tap; onTapped: button.clicked() }
    // 没有弹出框的按钮，停一会儿出提示
    Item {
        visible: over.hovered && !button.menu && !!button.tip && late.done
        anchors { bottom: parent.top; bottomMargin: 8 }
        x: Math.min(0, (parent.width - width) / 2)
        width: hint.implicitWidth + 16; height: 28
        Plate { anchors.fill: parent; radius: 4; plain: true; color: "#e6141414" }
        Label { id: hint; anchors.centerIn: parent; text: button.tip; color: "white"; px: 12 }
    }
    Timer { id: late; property bool done: false; interval: 400; running: over.hovered; onTriggered: done = true; onRunningChanged: if (running) done = false }
}
