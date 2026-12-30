import QtQuick
import BiliSpace
import BiliSpace.Core

// 能点的东西。悬停弹一下，旁边的跟着动一点，按下去缩一下。
Item {
    id: control
    property real grow: 1.16
    property real shrink: .92
    property bool lively: true
    property bool near: false
    property bool still: false
    property bool enabledLook: true
    readonly property alias hovered: hover.hovered
    readonly property alias pressed: tap.pressed
    property int cursor: Qt.PointingHandCursor
    property string tip
    signal clicked
    signal came
    signal went

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: tip
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()

    scale: !enabled || !lively ? 1 : pressed ? shrink : Theme.bounce && !still ? (hovered ? grow : near ? 1.03 : 1) : 1
    Behavior on scale {
        enabled: !Theme.still
        NumberAnimation { duration: 650; easing: Curves.spring }
    }

    HoverHandler {
        id: hover
        enabled: control.enabled
        cursorShape: control.cursor
        onHoveredChanged: hovered ? control.came() : control.went()
    }
    Tap {
        id: tap
        enabled: control.enabled
        gesturePolicy: Tap.ReleaseWithinBounds
        onTapped: control.clicked()
    }
    Plate {
        anchors.fill: parent
        anchors.margins: -5
        radius: 15
        borderColor: Theme.accent
        borderWidth: 2
        visible: control.activeFocus && control.Window.window && control.Window.window.keyboardUsed === true
        z: 9
    }
}
