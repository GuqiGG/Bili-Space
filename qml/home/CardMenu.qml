import QtQuick
import BiliSpace

// 卡片右下角三个点的菜单，从三个点那里长出来
PopCard {
    id: menu
    property var card
    property Item owner
    // 下面放不下时放到上面，长出来的方向也跟着反过来
    property bool above: false
    signal picked(int reason)
    width: 143.6; height: 105.6
    corner: 12
    plain: true
    color: Theme.dark ? "#202023" : "#ffffff"
    outline: Theme.edge
    shadeBlur: 40
    shadeY: 8
    shadeColor: Theme.dark ? "#66000000" : "#1f000000"
    originX: width - 10
    originY: above ? height : 0
    rise: above ? 4 : -4
    small: .86
    enterMs: 320
    fadeAt: .3
    Column {
        y: 12.8
        Repeater {
            model: [["内容不感兴趣", 1], ["不想看此UP主", 4]]
            Rectangle {
                id: line
                required property var modelData
                objectName: "reason-" + modelData[1]
                x: .8
                width: 142; height: 40
                color: hot.hovered ? Theme.bone : Qt.alpha(Theme.bone, 0)
                Behavior on color { ColorAnimation { duration: 300 } }
                Label { anchors.centerIn: parent; text: line.modelData[0]; color: Theme.text2; px: 14 }
                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { menu.open = false; menu.picked(line.modelData[1]) } }
            }
        }
    }
}
