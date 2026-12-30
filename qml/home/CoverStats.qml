import QtQuick
import BiliSpace

// 封面下边那条：播放量、弹幕数、时长。鼠标放上去就淡掉，露出预览
Item {
    id: stats
    property var card
    property real px: 13
    property bool eye: false
    property real dark: .8
    property real icon: 18
    property real corner: 6
    property bool hushed: false
    height: 38
    opacity: hushed ? 0 : 1
    Behavior on opacity { enabled: !Theme.still; SequentialAnimation { PauseAnimation { duration: 200 } NumberAnimation { duration: 200 } } }
    Plate { anchors.fill: parent; plain: true; bottomLeft: stats.corner; bottomRight: stats.corner; color: Qt.rgba(0, 0, 0, stats.dark); fading: true }

    component Count: Row {
        property string mark
        property alias text: words.text
        spacing: 2
        Glyph { name: parent.mark; size: stats.icon; anchors.verticalCenter: parent.verticalCenter }
        Label { id: words; anchors.verticalCenter: parent.verticalCenter; color: "white"; px: stats.px }
    }
    Row {
        id: counts
        x: 8; y: 15
        height: 18
        spacing: 12
        Count { anchors.verticalCenter: parent.verticalCenter; visible: !!text; mark: stats.eye ? "eye" : "views"; text: stats.card?.play ?? "" }
        Count { anchors.verticalCenter: parent.verticalCenter; visible: !!text && stats.width >= 170; mark: "danmaku"; text: stats.card?.danmaku ?? "" }
    }
    // 两个数字太长时，时长让位，和网页一样变成省略号
    Label { width: Math.max(0, Math.min(implicitWidth, stats.width - 22 - counts.width)); elide: Text.ElideRight; anchors { right: parent.right; rightMargin: 8 } y: 15 + (18 - height) / 2; color: "white"; px: stats.px; text: stats.card?.length ?? stats.card?.area ?? "" }
}
