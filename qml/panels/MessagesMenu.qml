import QtQuick
import BiliSpace
import BiliSpace.Core

PopCard {
    id: menu
    readonly property var counts: Account.inbox
    signal picked(string name)
    width: 168
    height: 200
    corner: 21
    frosted: true
    shadeBlur: 28; shadeY: 8; shadeColor: Theme.dark ? "#4d000000" : "#24292934"

    Column {
        x: 6; y: 6
        spacing: 2
        Repeater {
            model: ["回复我的", "@我的", "收到的赞", "系统消息", "我的消息"]
            Item {
                id: cell
                required property string modelData
                required property int index
                width: 156
                height: 36
                activeFocusOnTab: menu.open
                Accessible.role: Accessible.MenuItem
                Accessible.name: modelData
                Keys.onReturnPressed: menu.picked(modelData)
                scale: tap.pressed ? .92 : Theme.bounce && over.hovered ? 1.03 : 1
                Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 650; easing: Curves.spring } }
                Plate { anchors.fill: parent; radius: 12; color: over.hovered || cell.activeFocus ? Qt.alpha(Theme.ink, .09) : Qt.alpha(Theme.ink, 0); Behavior on color { ColorAnimation { duration: 140 } } }
                Label { x: 12; anchors.verticalCenter: parent.verticalCenter; text: cell.modelData; px: 13; line: 20 }
                Rectangle {
                    // 系统消息和私信只告诉你有没有，画一个小点
                    readonly property bool dot: menu.counts[cell.index] === true
                    readonly property int n: dot ? 0 : menu.counts[cell.index] || 0
                    visible: n > 0 || dot
                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    width: dot ? 8 : Math.max(18, num.implicitWidth + 10); height: dot ? 8 : 18; radius: height / 2; antialiasing: true
                    color: Theme.accent
                    Label { id: num; visible: !parent.dot; anchors.centerIn: parent; text: parent.n > 99 ? "99+" : parent.n; color: "white"; px: 11; bold: true }
                }
                HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                Tap { id: tap; onTapped: menu.picked(cell.modelData) }
            }
        }
    }
}
