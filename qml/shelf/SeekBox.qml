import QtQuick
import BiliSpace

// 收成一个放大镜，点开变成输入框。always 时一直开着
Item {
    id: box
    property string hint
    property string word
    property bool always: false
    property bool open: false
    property alias name: input.name
    readonly property bool wide: always || open || input.editing || input.text.length > 0
    signal seek(string word)
    onWordChanged: input.text = word
    function fire() { const t = input.text.trim(); if (t !== word) seek(t) }
    width: wide ? 200 : 34; height: 34
    Behavior on width { enabled: !Theme.still; NumberAnimation { duration: 300; easing.type: Easing.InOutQuad } }
    clip: true
    Plate { visible: box.wide; anchors.fill: parent; radius: 8; plain: true; color: "transparent"; borderWidth: .8; borderColor: Theme.dark ? "#303034" : "#e3e5e7" }
    Plate { visible: box.wide; x: 2.8; y: 2.8; width: box.width - 36; height: 28.4; radius: 6; plain: true; color: Theme.dark ? "#29292e" : "#f1f2f3" }
    TextLine { id: input; visible: box.wide; x: 13; y: 0; width: Math.max(0, box.width - 54); height: 34; px: 14; hint: box.hint; hintColor: Theme.dark ? "#73737e" : "#9499a0"; color: Theme.text1; onAccepted: box.fire(); onEscaped: { input.text = box.word; box.open = false; box.forceActiveFocus() } onEditingChanged: if (!editing && !text) { box.open = false; if (box.word) box.seek("") } }
    Item {
        objectName: "seekGo"
        x: parent.width - 34; width: 34; height: 34
        Icon { anchors.centerIn: parent; size: 20; name: "search"; color: hot.hovered ? "#00aeec" : Theme.text1 }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: if (box.wide && input.text.trim() !== box.word) box.fire(); else { box.open = true; input.forceActiveFocus() } }
    }
}
