import QtQuick
import BiliSpace

// 单行输入框里的文字部分，字号处理和 Label 一样
FocusScope {
    id: line
    property alias text: input.text
    property alias maximumLength: input.maximumLength
    property alias name: input.objectName
    property alias echo: input.echoMode
    property alias hints: input.inputMethodHints
    property string hint
    property color color: Theme.ink
    property color hintColor: "#757575"
    property real px: 12
    readonly property alias editing: input.activeFocus
    readonly property bool blank: !input.text && !input.preeditText
    signal edited
    signal accepted
    signal escaped
    signal up
    signal down
    clip: true
    implicitHeight: input.implicitHeight / 8
    activeFocusOnTab: true
    function selectAll() { input.selectAll() }

    TextInput {
        id: input
        focus: true
        width: line.width * 8
        height: line.height * 8
        scale: .125
        transformOrigin: Item.TopLeft
        verticalAlignment: TextInput.AlignVCenter
        color: line.color
        selectionColor: Qt.alpha(Theme.accent, .45)
        selectedTextColor: line.color
        font.family: Theme.font
        font.pixelSize: Math.round(line.px * 8)
        selectByMouse: true
        clip: true
        Accessible.role: Accessible.EditableText
        Accessible.name: line.hint
        cursorDelegate: Rectangle {
            width: 9
            color: line.color
            visible: input.cursorVisible
        }
        onTextEdited: line.edited()
        Keys.onReturnPressed: line.accepted()
        Keys.onEnterPressed: line.accepted()
        Keys.onEscapePressed: line.escaped()
        Keys.onUpPressed: line.up()
        Keys.onDownPressed: line.down()
    }
    Label { visible: line.hint && line.blank; anchors.verticalCenter: parent.verticalCenter; width: parent.width; elide: Text.ElideRight; text: line.hint; color: line.hintColor; px: line.px }
    HoverHandler { cursorShape: Qt.IBeamCursor }
}
