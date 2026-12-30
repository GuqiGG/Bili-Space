import QtQuick
import BiliSpace
import BiliSpace.Core

// 插件在窗口右边开的面板。内容是一条条的：标题、文字、按钮、链接、图片、输入框
Item {
    id: side
    property string plugin
    property string title
    property var items: []
    property int call: 0
    property bool open: false
    property real wide: 340
    function show(id, what) { plugin = id; title = what.title ?? ""; items = Array.from(what.items ?? []).slice(0, 300); call = what.close ?? 0; wide = Math.max(260, Math.min(560, Number(what.width) || 340)); open = true }
    function hide(id) { if (!id || id === plugin) open = false }
    signal go(string url)
    anchors { right: parent.right; rightMargin: 16 }
    width: Math.min(wide, parent.width - 32)
    visible: opacity > 0
    opacity: open ? 1 : 0
    transform: Translate { x: side.open || Theme.still ? 0 : 40; Behavior on x { NumberAnimation { duration: 320; easing: Curves.ease } } }
    Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 200 } }
    Shade { corner: 24; blur: 48; offset: Qt.vector2d(0, 18); color: "#55000000" }
    Plate { anchors.fill: parent; radius: 24; color: Theme.bg }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }
    Label { x: 22; y: 20; width: parent.width - 70; elide: Text.ElideRight; text: side.title; bold: true; px: 16 }
    Bounce {
        objectName: "pluginSideClose"
        x: parent.width - 42; y: 14; width: 30; height: 30; grow: 1.03; tip: "关闭"
        onClicked: { side.open = false; if (side.call) Plugins.press(side.plugin, side.call) }
        Icon { anchors.centerIn: parent; name: "close"; size: 18; color: parent.hovered ? Theme.accent : Theme.muted }
    }
    Smooth {
        x: 22; y: 56
        width: parent.width - 44; height: parent.height - y - 20
        contentHeight: list.height
        Column {
            id: list
            width: parent.width
            spacing: 10
            Repeater {
                model: side.items
                Loader {
                    id: slot
                    required property var modelData
                    required property int index
                    width: list.width
                    sourceComponent: ({ title: head, button: press, link: link, image: image, input: input })[modelData.type] ?? words
                    Component { id: head; Label { width: slot.width; topPadding: slot.index ? 6 : 0; wrapMode: Text.Wrap; text: slot.modelData.text ?? ""; bold: true; px: 14; line: 21 } }
                    Component { id: words; Label { width: slot.width; wrapMode: Text.Wrap; text: String(slot.modelData.text ?? ""); px: 13; line: 21; color: Theme.text1 } }
                    Component { id: press; Item { height: 34; PillButton { objectName: "pluginItem-" + slot.index; height: 34; primary: slot.modelData.primary === true; text: slot.modelData.text ?? ""; onClicked: Plugins.press(side.plugin, slot.modelData.call ?? 0) } } }
                    Component { id: link; Item { height: 18; Link { text: slot.modelData.text ?? ""; onClicked: if (slot.modelData.call) Plugins.press(side.plugin, slot.modelData.call); else side.go(slot.modelData.url ?? "") } } }
                    Component { id: image; Image { width: slot.width; fillMode: Image.PreserveAspectFit; asynchronous: true; source: /^data:image\/|^https:\/\//.test(slot.modelData.url ?? "") ? slot.modelData.url : "" } }
                    Component { id: input; Item { height: 40
                        Plate { anchors.fill: parent; radius: 13; color: Theme.field }
                        TextLine { objectName: "pluginInput-" + slot.index; anchors { fill: parent; leftMargin: 14; rightMargin: 14 } px: 13; hint: slot.modelData.placeholder ?? ""; text: slot.modelData.value ?? ""; onAccepted: Plugins.press(side.plugin, slot.modelData.call ?? 0, text) } } }
                }
            }
        }
    }
    function state() { return { panel: true, open: open, plugin: plugin, title: title, items: items.length, texts: items.map(i => i.text ?? "") } }
}
