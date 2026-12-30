import QtQuick
import BiliSpace
import BiliSpace.Core

// 发弹幕的样式：字号、模式、颜色。选过的记下来，换视频还是它（设置里能关）
StageMenu {
    id: panel
    width: 236; height: 226
    readonly property var colors: ["#FE0302", "#FF7204", "#FFAA02", "#FFD302", "#FFFF00", "#A0EE00", "#00CD00", "#019899", "#4266BE", "#89D5FF", "#CC0273", "#222222", "#9B9B9B", "#FFFFFF"]
    component Pick: Item {
        id: pick
        property string text
        property bool on: false
        property int kind: 0
        signal clicked
        width: kind ? 60 : 64; height: kind ? 44 : 24
        Rectangle { visible: !pick.kind; anchors.fill: parent; radius: 3; color: pick.on ? "#00aeec" : hot.hovered ? "#40ffffff" : "#24ffffff" }
        // 滚动、顶部、底部：一块小屏幕，字在哪儿
        Rectangle {
            visible: !!pick.kind
            x: 14; y: 2; width: 32; height: 22; radius: 3; color: "transparent"; border { width: 1.6; color: pick.on ? "#00aeec" : hot.hovered ? "white" : "#b3ffffff" }
            Rectangle { x: pick.kind === 1 ? 14 : 8; y: pick.kind === 5 ? 4 : pick.kind === 4 ? 15 : 7; width: pick.kind === 1 ? 14 : 16; height: 3; radius: 1.5; color: parent.border.color }
            Rectangle { visible: pick.kind === 1; x: 6; y: 13; width: 14; height: 3; radius: 1.5; color: parent.border.color }
        }
        Label { anchors.horizontalCenter: parent.horizontalCenter; y: pick.kind ? 26 : 0; height: pick.kind ? 18 : 24; text: pick.text; px: 12; color: pick.kind && pick.on ? "#00aeec" : "white" }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: pick.clicked() }
    }
    Column {
        x: 16; y: 14; spacing: 10
        Row { spacing: 10; Label { width: 32; height: 24; text: "字号"; px: 12; color: "#ccffffff" } Pick { objectName: "dmsize-18"; text: "小"; on: Prefs.dmSendSize === 18; onClicked: Prefs.dmSendSize = 18 } Pick { objectName: "dmsize-25"; text: "标准"; on: Prefs.dmSendSize === 25; onClicked: Prefs.dmSendSize = 25 } }
        Row { spacing: 0; Label { width: 32; height: 24; text: "模式"; px: 12; color: "#ccffffff" } Pick { objectName: "dmmode-1"; kind: 1; text: "滚动"; on: Prefs.dmSendMode === 1; onClicked: Prefs.dmSendMode = 1 } Pick { objectName: "dmmode-5"; kind: 5; text: "顶部"; on: Prefs.dmSendMode === 5; onClicked: Prefs.dmSendMode = 5 } Pick { objectName: "dmmode-4"; kind: 4; text: "底部"; on: Prefs.dmSendMode === 4; onClicked: Prefs.dmSendMode = 4 } }
        Row {
            spacing: 10
            Label { width: 32; height: 26; text: "颜色"; px: 12; color: "#ccffffff" }
            Rectangle {
                width: 104; height: 26; radius: 3; color: "#24ffffff"
                TextInput {
                    id: hex
                    objectName: "dmHex"
                    x: 8; width: parent.width - 16; height: parent.height; verticalAlignment: TextInput.AlignVCenter
                    color: "white"; font { family: Theme.font; pixelSize: 12 } maximumLength: 7; selectByMouse: true
                    text: Prefs.dmSendColor
                    onTextEdited: if (/^#[0-9a-f]{6}$/i.test(text)) Prefs.dmSendColor = text.toUpperCase()
                    Connections { target: Prefs; function onValueChanged(key) { if (key === "dmSendColor" && hex.text !== Prefs.dmSendColor) hex.text = Prefs.dmSendColor } }
                }
            }
            Rectangle { width: 46; height: 26; radius: 3; color: Prefs.dmSendColor }
        }
        Grid {
            columns: 7; spacing: 8
            Repeater { model: panel.colors; Rectangle { required property string modelData; objectName: "dmcolor-" + modelData.slice(1); width: 22; height: 22; radius: 3; color: modelData; scale: Prefs.dmSendColor === modelData ? 1.18 : tint.hovered ? 1.1 : 1; Rectangle { visible: Prefs.dmSendColor === modelData; anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: modelData === "#FFFFFF" || modelData === "#FFFF00" ? "#222222" : "white" } HoverHandler { id: tint; cursorShape: Qt.PointingHandCursor } Tap { onTapped: Prefs.dmSendColor = modelData } } }
        }
    }
}
