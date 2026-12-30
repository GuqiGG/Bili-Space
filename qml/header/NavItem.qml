import QtQuick
import BiliSpace
import BiliSpace.Core

// 首页、精选、动态、历史。停在当前页上会换成刷新图标
Item {
    id: item
    property string text
    property bool current: false
    property bool settling: false
    property bool nearHover: false
    property bool spinning: false
    readonly property alias hovered: hover.hovered
    readonly property real u: Theme.ui
    readonly property bool offer: current && hovered && !settling
    readonly property real pop: Theme.bounce ? (hovered ? 1.16 : nearHover ? 1.03 : 1) : 1
    signal clicked

    implicitWidth: Math.max(48 * u, label.implicitWidth + 20 * u)
    implicitHeight: 32 * u
    activeFocusOnTab: true
    Accessible.role: Accessible.PageTab
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    scale: tap.pressed ? .92 : 1
    onClicked: if (current) spin.restart()

    Item {
        anchors.centerIn: parent
        width: label.width
        height: label.height
        scale: item.pop
        Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 650; easing: Curves.spring } }
        Label {
            id: label
            text: item.text
            color: item.hovered && !item.current ? Theme.accent : item.current ? Theme.ink : Theme.muted
            px: 14 * item.u
            line: 20 * item.u
            opacity: item.offer || item.spinning ? 0 : 1
            scale: item.offer && !Theme.still ? .8 : 1
            Behavior on opacity { NumberAnimation { duration: 160; easing: Curves.quick } }
            Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 260; easing: Curves.ease } }
        }
        Icon {
            id: glyph
            anchors.centerIn: parent
            name: "refresh"
            size: 22
            color: Theme.ink
            opacity: item.offer || item.spinning ? 1 : 0
            scale: item.offer || item.spinning || Theme.still ? 1 : .6
            rotation: item.offer || item.spinning || Theme.still ? 0 : -120
            Behavior on opacity { NumberAnimation { duration: 160; easing: Curves.quick } }
            Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 360; easing: Curves.ease } }
            Behavior on rotation { enabled: !Theme.still && !item.spinning; NumberAnimation { duration: 360; easing: Curves.ease } }
            transform: Rotation { id: turn; origin.x: glyph.width / 2; origin.y: glyph.height / 2 }
        }
    }
    SequentialAnimation {
        id: spin
        PropertyAction { target: item; property: "spinning"; value: true }
        NumberAnimation { target: turn; property: "angle"; from: 0; to: 360; duration: Theme.still ? 1 : 640; easing: Curves.ease }
        PropertyAction { target: turn; property: "angle"; value: 0 }
        PropertyAction { target: item; property: "spinning"; value: false }
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    Tap { id: tap; gesturePolicy: Tap.ReleaseWithinBounds; onTapped: item.clicked() }
}
