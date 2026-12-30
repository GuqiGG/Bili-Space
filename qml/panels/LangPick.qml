import QtQuick
import BiliSpace
import BiliSpace.Core

// 第一次打开先选语言。点一下就换，马上看得到
Modal {
    id: pick
    property var names: []
    property string choice: Prefs.language || Tongue.language
    round: 24; crossed: false; fill: Theme.bg
    boxWidth: Math.min(620, width - 48); boxHeight: Math.min(150 + Math.ceil(names.length / 2) * 54, height - 40)
    function set(k) { choice = k; Prefs.language = k }
    onOpenChanged: if (!open) { Prefs.language = choice; Prefs.languageChosen = true }
    Keys.onReturnPressed: open = false
    Label { x: 28; y: 22; height: 18; raw: true; text: "Bili-Space"; px: 12; bold: true; color: Theme.accent }
    Label { x: 28; y: 42; height: 30; raw: true; text: "\u9009\u62e9\u8bed\u8a00 \u00b7 Language"; px: 22; bold: true }
    Smooth {
        x: 28; y: 88; width: parent.width - 56; height: parent.height - y - 66; contentHeight: grid.height
        Grid {
            id: grid
            columns: 2; spacing: 8
            Repeater {
                model: pick.names
                Item {
                    id: cell
                    required property var modelData
                    readonly property bool on: pick.choice === modelData[0]
                    objectName: "lang-" + modelData[0]
                    width: (pick.boxWidth - 64) / 2; height: 46
                    Plate { anchors.fill: parent; radius: 12; color: cell.on ? Qt.alpha(Theme.accent, .16) : hot.hovered ? Theme.field : Qt.alpha(Theme.field, .55); Behavior on color { ColorAnimation { duration: 180 } } }
                    Label { x: 16; anchors.verticalCenter: parent.verticalCenter; raw: true; text: cell.modelData[1]; px: 15; bold: cell.on; color: cell.on ? Theme.accent : Theme.ink }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: pick.set(cell.modelData[0]) }
                }
            }
        }
    }
    PillButton { objectName: "langOk"; anchors { right: parent.right; rightMargin: 28; bottom: parent.bottom; bottomMargin: 20 } primary: true; text: "OK"; onClicked: pick.open = false }
}
