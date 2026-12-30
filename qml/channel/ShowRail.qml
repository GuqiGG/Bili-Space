import QtQuick
import BiliSpace
import BiliSpace.Core

// 一排卡片，放不下的用两边的圆按钮翻
Item {
    id: rail
    property var cards: []
    property bool tall: false
    property bool ranked: false
    property var desk
    property string tag
    readonly property real gap: 20
    readonly property int columns: Math.max(3, Math.round((width + gap) / (tall ? 173 : 208)))
    readonly property real cell: (width - gap * (columns - 1)) / columns
    readonly property int most: Math.max(0, cards.length - columns)
    property int at: 0
    onCardsChanged: at = 0
    onMostChanged: at = Math.min(at, most)
    height: cell * (tall ? 4 / 3 : 105 / 188) + 52
    Item {
        anchors.fill: parent
        clip: true
        Item {
            x: -rail.at * (rail.cell + rail.gap)
            Behavior on x { enabled: !Theme.still; NumberAnimation { duration: 480; easing: Curves.ease } }
            Repeater {
                model: rail.cards
                ShowTile { required property var modelData; required property int index; objectName: rail.tag + "-" + index; x: index * (rail.cell + rail.gap); width: rail.cell; card: modelData; tall: rail.tall; rank: rail.ranked ? index + 1 : 0; desk: rail.desk; visible: index >= rail.at - rail.columns && index < rail.at + rail.columns * 2 }
            }
        }
    }
    Repeater {
        model: [-1, 1]
        Item {
            id: arrow
            required property int modelData
            objectName: rail.tag + (modelData > 0 ? "Next" : "Prev")
            visible: modelData > 0 ? rail.at < rail.most : rail.at > 0
            x: modelData > 0 ? rail.width - 38 : -12
            y: rail.cell * (rail.tall ? 4 / 3 : 105 / 188) / 2 - 25
            width: 50; height: 50
            Shade { corner: 25; blur: 8; offset: Qt.vector2d(0, 2); color: "#33000000" }
            Plate { anchors.fill: parent; radius: 25; plain: true; color: Theme.dark ? (hot.hovered ? "#303034" : "#202023") : "#ffffff" }
            Icon { anchors.centerIn: parent; size: 18; name: "right"; rotation: arrow.modelData > 0 ? 0 : 180; color: Theme.text1 }
            scale: tap.pressed ? .92 : 1
            Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 120 } }
            // 压在卡片上，用 MouseArea 收点击，不会漏到下面的卡片
            HoverHandler { id: hot }
            MouseArea { id: tap; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: rail.at = Math.max(0, Math.min(rail.most, rail.at + arrow.modelData * Math.max(1, rail.columns - 1))) }
        }
    }
}
