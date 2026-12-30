import QtQuick
import BiliSpace

// 「直播中」小标，三根柱子一直在跳
Item {
    id: tag
    property real px: 12
    readonly property color ink: Theme.dark ? "#d44e7d" : "#ff6699"
    width: words.implicitWidth + 24.6
    height: 18
    Plate { anchors.fill: parent; radius: 4; plain: true; color: "transparent"; borderColor: tag.ink; borderWidth: 1 }
    Repeater {
        model: 3
        Rectangle {
            id: bar
            required property int index
            property real k: .5
            x: 6 + index * 3.6
            width: 1.8
            height: 9 * k
            y: 13.5 - height
            radius: .9
            color: tag.ink
            antialiasing: true
            SequentialAnimation on k {
                running: tag.visible && Application.active && !Theme.still
                loops: Animation.Infinite
                PauseAnimation { duration: bar.index * 130 }
                NumberAnimation { from: .35; to: 1; duration: 320; easing.type: Easing.InOutSine }
                NumberAnimation { from: 1; to: .35; duration: 320; easing.type: Easing.InOutSine }
                PauseAnimation { duration: (2 - bar.index) * 130 }
            }
        }
    }
    Label { id: words; x: 19.8; anchors.verticalCenter: parent.verticalCenter; text: "直播中"; color: tag.ink; px: tag.px }
}
