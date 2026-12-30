import QtQuick
import QtQuick.Controls.Basic as Basic
import BiliSpace
import BiliSpace.Core

Item {
    id: control
    property var options: []
    property var value
    property real z1: 1
    property real maxWidth: 220
    property bool lined: false
    property string name
    signal picked(var value)
    readonly property int index: options.findIndex(o => String(o[0]) === String(value))
    implicitWidth: Math.min(maxWidth, widest.width / z1 + 59.6) * z1
    implicitHeight: 30 * z1
    opacity: enabled ? 1 : .7
    activeFocusOnTab: true
    Accessible.role: Accessible.ComboBox
    Accessible.name: name
    Accessible.onPressAction: menu.open()
    Keys.onSpacePressed: menu.open()
    Keys.onUpPressed: if (index > 0) picked(options[index - 1][0])
    Keys.onDownPressed: if (index < options.length - 1) picked(options[index + 1][0])

    // 和网页的下拉框一样，宽度按最长的选项来
    Item {
        id: widest
        width: childrenRect.width
        opacity: 0
        Column { Repeater { model: control.options; Label { required property var modelData; text: modelData[1]; px: 12.5 * control.z1 } } }
    }
    Shade { visible: !control.lined; corner: 12 * control.z1; blur: Theme.liftBlur * control.z1; offset: Qt.vector2d(0, 3 * control.z1); color: Theme.lift }
    Plate {
        anchors.fill: parent
        radius: 12 * control.z1
        color: control.lined ? Theme.field : Theme.sheen(Theme.field)
        borderColor: control.activeFocus && menu.opened ? Theme.accent : control.lined ? Theme.line : "transparent"
        borderWidth: control.lined || menu.opened ? 1 : 0
    }
    Label {
        anchors { left: parent.left; leftMargin: (control.lined ? 12 : 14.8) * control.z1; right: arrow.left; verticalCenter: parent.verticalCenter }
        text: control.index >= 0 ? control.options[control.index][1] : ""
        px: (control.lined ? 12 : 12.5) * control.z1
        elide: Text.ElideRight
    }
    Icon {
        id: arrow
        name: "chevron"
        anchors { right: parent.right; rightMargin: 5 * control.z1; verticalCenter: parent.verticalCenter }
        size: 13 * control.z1
        rotation: menu.opened ? 180 : 0
        Behavior on rotation { enabled: !Theme.still; NumberAnimation { duration: 260; easing: Curves.ease } }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    Tap { onTapped: { control.forceActiveFocus(); menu.opened ? menu.close() : menu.open() } }

    Basic.Popup {
        id: menu
        y: control.height + 6 * control.z1
        x: control.width - width
        width: Math.max(control.width, 120 * control.z1)
        padding: 6 * control.z1
        margins: 8
        transformOrigin: Basic.Popup.Top
        implicitHeight: Math.min(list.contentHeight + 2 * padding, 320 * control.z1)
        background: Item {
            Shade { corner: 18 * control.z1; blur: 48; offset: Qt.vector2d(0, 18); color: "#55000000" }
            Plate { anchors.fill: parent; radius: 18 * control.z1; color: Theme.panel; borderColor: Qt.alpha(Theme.ink, .07); borderWidth: 1 }
        }
        contentItem: ListView {
            id: list
            clip: true
            model: control.options
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: control.index
            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                width: ListView.view.width
                height: 32 * control.z1
                Plate { anchors.fill: parent; radius: 12 * control.z1; color: over.hovered ? Qt.alpha(Theme.ink, .09) : "transparent" }
                Label {
                    anchors { left: parent.left; leftMargin: 10 * control.z1; right: parent.right; rightMargin: 8 * control.z1; verticalCenter: parent.verticalCenter }
                    text: cell.modelData[1]
                    px: 12.5 * control.z1
                    color: cell.index === control.index ? Theme.accent : Theme.ink
                    elide: Text.ElideRight
                }
                HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { menu.close(); control.picked(cell.modelData[0]) } }
            }
        }
        enter: Transition { ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.still ? 0 : 135 }
            NumberAnimation { property: "scale"; from: Theme.still ? 1 : .97; to: 1; duration: Theme.still ? 0 : 300; easing: Curves.ease }
        } }
        exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Theme.still ? 0 : 140; easing: Curves.leave } }
    }
}
