import QtQuick
import QtQuick.Dialogs
import BiliSpace
import BiliSpace.Core

// 设置里的一行：左边名字和说明，右边控件。row 来自 assets/settings.json
Item {
    id: cell
    property var row: ({})
    property bool divided: false
    property bool card: true
    // 左右留白；扩展页的行顶到两边
    property real inset: 16
    property bool tight: false
    property real z1: Theme.zoom
    property var values: ({})
    signal action(string id)
    readonly property bool list: row.type === "list"
    readonly property var value: row.key ? Prefs[row.key] : undefined
    readonly property real pad: (tight ? 8 : list ? 12 : 10) * z1
    // 控件右边那一列占掉的宽度，说明文字不会顶到控件上
    readonly property real side: control.item ? control.width : 0

    implicitHeight: Math.max((tight ? 46 : 50) * z1, Math.max(texts.implicitHeight, control.item ? control.height : 0) + 2 * pad + (divided ? .8 : 0))

    Rectangle { visible: cell.divided; width: parent.width; height: .8; color: Theme.cardLine }
    Column {
        id: texts
        x: cell.inset * cell.z1
        width: cell.width - (2 * cell.inset + 16) * cell.z1 - cell.side
        y: cell.list ? cell.pad + .8 : (cell.height - height) / 2 + (cell.divided ? .4 : 0)
        spacing: 2 * cell.z1
        Label { width: parent.width; text: cell.row.label || ""; bold: true; px: 13.5 * cell.z1; line: 18.9 * cell.z1; wrapMode: Text.Wrap }
        Label { visible: !!text; width: Math.min(parent.width, 430 * cell.z1); text: cell.values[cell.row.id + "-hint"] || cell.row.hint || ""; color: Theme.muted; px: 12 * cell.z1; line: 18 * cell.z1; wrapMode: Text.Wrap }
    }
    Loader {
        id: control
        anchors { right: parent.right; rightMargin: cell.inset * cell.z1 }
        y: cell.list ? cell.pad + .8 : (cell.height - height) / 2 + (cell.divided ? .4 : 0)
        sourceComponent: ({ toggle: toggle, select: select, range: range, color: colour, list: many, button: button, value: plain, status: status })[cell.row.type] || null
    }

    Component { id: toggle; Switch { z1: cell.z1; name: cell.row.label; enabled: !cell.row.disabled; checked: cell.row.disabled ? true : cell.value === true; onToggled: on => { Prefs[cell.row.key] = on; cell.action(cell.row.key) } } }
    Component { id: select; Select { z1: cell.z1; name: cell.row.label; enabled: !cell.row.disabled; options: cell.row.options; value: cell.value; onPicked: v => { Prefs[cell.row.key] = v; cell.action(cell.row.key) } } }
    Component { id: range; Row {
        spacing: 12 * cell.z1
        Slider { z1: cell.z1; anchors.verticalCenter: parent.verticalCenter; name: cell.row.label; from: cell.row.min; to: cell.row.max; step: cell.row.step; value: cell.value; onMoved: v => Prefs[cell.row.key] = v }
        Label { width: 36 * cell.z1; anchors.verticalCenter: parent.verticalCenter; text: Math.round(cell.value) + (cell.row ? cell.row.unit || "" : ""); color: Theme.muted; family: "Consolas"; px: 11 * cell.z1 }
    } }
    Component { id: colour; Item {
        implicitWidth: 34 * cell.z1
        implicitHeight: 28 * cell.z1
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: cell.row.label
        Keys.onSpacePressed: well.open()
        Plate { anchors.fill: parent; radius: 9 * cell.z1; color: Theme.field; borderColor: Theme.line; borderWidth: 1 }
        Rectangle { anchors { fill: parent; margins: 7 * cell.z1; leftMargin: 5.5 * cell.z1; rightMargin: 5.5 * cell.z1 } color: cell.value; border { color: "#40808080"; width: 1 } }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: well.open() }
        ColorDialog { id: well; selectedColor: cell.value; onAccepted: Prefs[cell.row.key] = String(selectedColor) }
    } }
    Component { id: many; Item {
        implicitWidth: 260 * cell.z1
        implicitHeight: 94.4 * cell.z1
        Plate { anchors.fill: parent; radius: 12 * cell.z1; color: Theme.field; borderColor: edit.activeFocus ? Theme.accent : Theme.line; borderWidth: 1 }
        Flickable {
            id: scroll
            anchors { fill: parent; topMargin: 8 * cell.z1; bottomMargin: 8 * cell.z1; leftMargin: 10 * cell.z1; rightMargin: 10 * cell.z1 }
            contentHeight: edit.height / 8
            clip: true
            TextEdit {
                id: edit
                width: scroll.width * 8
                height: Math.max(scroll.height * 8, implicitHeight)
                scale: .125
                transformOrigin: Item.TopLeft
                text: (cell.value || []).join("\n")
                color: Theme.ink
                selectionColor: Qt.alpha(Theme.accent, .45)
                font.family: Theme.font
                font.pixelSize: Math.round(12 * cell.z1 * 8)
                cursorDelegate: Rectangle { width: 9; color: Theme.ink; visible: edit.cursorVisible }
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                activeFocusOnTab: true
                Accessible.name: cell.row.label
                Keys.onTabPressed: nextItemInFocusChain().forceActiveFocus()
                onCursorRectangleChanged: scroll.contentY = Math.max(0, Math.min(scroll.contentY, cursorRectangle.y / 8), (cursorRectangle.y + cursorRectangle.height) / 8 - scroll.height)
                // 停一下再存，不是每个字都存
                onTextChanged: if (activeFocus) keep.restart()
                onActiveFocusChanged: if (!activeFocus) store()
                function store() { keep.stop(); Prefs.set(cell.row.key, text.split("\n").map(t => t.trim()).filter((t, i, all) => t && all.indexOf(t) === i)) }
            }
            Timer { id: keep; interval: 700; onTriggered: edit.store() }
        }
        Label { visible: !edit.text && !edit.activeFocus; x: 10.8 * cell.z1; y: 10 * cell.z1; text: cell.row.placeholder || ""; color: "#757575"; px: 12 * cell.z1 }
    } }
    // 选过壁纸以后，旁边多一个恢复默认
    Component { id: button; Row {
        spacing: 14 * cell.z1
        readonly property bool chosen: cell.row.id === "wallpaper-pick" && !!App.wallpaper
        Link { objectName: "act-" + cell.row.id; z1: cell.z1; text: parent.chosen ? "换一张" : cell.row.text; onClicked: cell.action(cell.row.id) }
        Link { visible: parent.chosen; z1: cell.z1; text: "恢复默认"; onClicked: cell.action("wallpaper-clear") }
    } }
    Component { id: plain; Label { text: cell.values[cell.row.id] || ""; px: 14 * cell.z1; bold: true
        Tap { onTapped: cell.action(cell.row.id) } } }
    Component { id: status; Label { text: cell.row.text; color: Theme.muted; px: 12 * cell.z1 } }

    // 从搜索结果跳过来时闪一下
    function flash() { if (Theme.still) return; hit.restart() }
    Plate { id: glow; anchors.fill: parent; radius: 18 * cell.z1; color: Qt.alpha(Theme.accent, .14); borderColor: Theme.accent; borderWidth: 2; opacity: 0; z: -1 }
    SequentialAnimation { id: hit; NumberAnimation { target: glow; property: "opacity"; to: 1; duration: 360 } PauseAnimation { duration: 500 } NumberAnimation { target: glow; property: "opacity"; to: 0; duration: 1100 } }
}
