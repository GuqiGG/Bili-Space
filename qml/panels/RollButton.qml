import QtQuick
import BiliSpace
import BiliSpace.Core

Bounce {
    id: button
    width: 40
    height: Tongue.foreign ? 40 : 87.6
    shrink: .92 * .97
    tip: "换一换"
    onClicked: if (!Theme.still) { turn.from = icon.rotation % 360; turn.to = turn.from + 360; turn.restart() }
    Shade { corner: 18; blur: 18; offset: Qt.vector2d(0, 4); color: "#22000000" }
    Plate { anchors.fill: parent; radius: 18; color: Theme.pad; borderColor: Theme.line; borderWidth: Theme.frost ? 0 : 1 }
    Icon { id: icon; name: "roll"; size: 17; anchors.horizontalCenter: parent.horizontalCenter; y: 11.8; RotationAnimation on rotation { id: turn; running: false; duration: 620; easing: Curves.ease } }
    Column {
        visible: !Tongue.foreign
        anchors.horizontalCenter: parent.horizontalCenter
        y: 34.8
        Repeater { model: ["换", "一", "换"]; Label { required property string modelData; text: modelData; px: 12; bold: true; line: 14 } }
    }
}
