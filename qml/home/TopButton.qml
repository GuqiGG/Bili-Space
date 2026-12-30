import QtQuick
import BiliSpace

Bounce {
    id: button
    property bool shown: false
    width: 40
    height: 50
    shrink: .92 * .97
    tip: "回到顶部"
    opacity: shown ? 1 : 0
    visible: opacity > 0
    enabled: shown
    Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 240 } }
    Shade { corner: 18; blur: 18; offset: Qt.vector2d(0, 4); color: "#22000000" }
    Plate { anchors.fill: parent; radius: 18; color: Theme.pad; borderColor: button.hovered ? Theme.mix(Theme.accent, Theme.bg, .45) : Theme.line; borderWidth: Theme.frost ? 0 : 1 }
    Icon { name: "toTop"; size: 16; anchors.horizontalCenter: parent.horizontalCenter; y: 7; color: button.hovered ? Theme.accent : Theme.ink }
    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 26; text: "顶部"; px: 12; bold: true; line: 14; color: button.hovered ? Theme.accent : Theme.ink }
}
