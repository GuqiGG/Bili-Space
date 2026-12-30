import QtQuick
import BiliSpace

// 单选的圆点加字
Item {
    id: choice
    property string text
    property bool on: false
    signal picked
    width: 27 + words.implicitWidth; height: 22
    activeFocusOnTab: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: text
    Accessible.checked: on
    Accessible.onPressAction: picked()
    Keys.onSpacePressed: picked()
    Rectangle {
        width: 22; height: 22; radius: 11; antialiasing: true; color: "transparent"
        border { width: 1; color: choice.on || lit.hovered ? Theme.blue : Theme.dark ? "#73737e" : "#c9ccd0" }
        Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; antialiasing: true; color: Theme.blue; scale: choice.on ? 1 : 0; Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 150; easing.type: Easing.InQuad } } }
    }
    Label { id: words; x: 27; height: 22; text: choice.text; px: 14; bold: true; color: Theme.text1 }
    HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
    Tap { onTapped: if (!choice.on) choice.picked() }
}
