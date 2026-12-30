import QtQuick
import BiliSpace

// 能滚的区域
Flickable {
    id: view
    property alias goal: wheel.goal
    function glide(to, ms) { wheel.glide(to, ms) }
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    contentWidth: width
    interactive: contentHeight > height
    acceptedButtons: Qt.NoButton
    Wheel { id: wheel; view: view }
}
