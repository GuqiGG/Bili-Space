import QtQuick
import BiliSpace
import BiliSpace.Core

// 新番时间表：选一天，一排卡片；鼠标停着的那张展开成宽的
Item {
    id: week
    property var days: []
    property int day: 0
    property var desk
    readonly property var cards: days[day]?.cards ?? []
    readonly property real gap: 20
    readonly property int columns: Math.max(3, Math.floor((width - 356 + gap) / 172))
    readonly property real cell: (width - 356 - gap * columns) / columns
    property int at: 0
    property int wide: 0
    readonly property int most: Math.max(0, cards.length - columns - 1)
    onDayChanged: { at = 0; wide = 0 }
    onDaysChanged: { at = 0; wide = 0 }
    height: 300
    Label { visible: !week.cards.length; anchors.centerIn: parent; text: "这一天没有更新"; px: 14; color: Theme.text3 }
    Item {
        anchors.fill: parent
        clip: true
        Item {
            x: -week.at * (week.cell + week.gap)
            Behavior on x { enabled: !Theme.still; NumberAnimation { duration: 480; easing: Curves.ease } }
            Repeater {
                model: week.cards
                Item {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property bool on: index === week.wide
                    objectName: "week-" + index
                    x: index * (week.cell + week.gap) + (index > week.wide ? 356 - week.cell : 0); width: on ? 356 : week.cell; height: 300
                    Behavior on x { enabled: !Theme.still; NumberAnimation { duration: 320; easing: Curves.ease } }
                    Behavior on width { enabled: !Theme.still; NumberAnimation { duration: 320; easing: Curves.ease } }
                    Shade { corner: 10; blur: 10; offset: Qt.vector2d(0, 2); color: Theme.lift }
            Plate { anchors.fill: parent; radius: 10; plain: true; color: Theme.dark ? "#202023" : "#ffffff" }
                    Item {
                        width: parent.width; height: 200; clip: true
                        Picture { anchors.fill: parent; topLeft: 10; topRight: 10; plain: true; address: card.on ? card.modelData.big : card.modelData.cover }
                        Label { visible: !!card.modelData.score && !card.on; anchors { right: parent.right; rightMargin: 10; bottom: parent.bottom; bottomMargin: 4 } text: card.modelData.score ?? ""; px: 24; bold: true; italic: true; color: "white"; shadow: true }
                        Row {
                            visible: card.on; anchors { right: parent.right; bottom: parent.bottom; margins: 12 } spacing: 12
                            Item { id: love; objectName: "weekFollow"; width: 40; height: 40; readonly property bool on: week.desk.follows[card.modelData.sid] ?? false; Plate { anchors.fill: parent; radius: 20; plain: true; color: parent.on ? "#d44e7d" : "#66000000" } Icon { anchors.centerIn: parent; size: 20; name: parent.on ? "check" : "heart"; color: "white" } HoverHandler { id: loveOver } Tap { onTapped: week.desk.follow(card.modelData.sid) } readonly property alias hovered: loveOver.hovered }
                            Item { width: 40; height: 40; Plate { anchors.fill: parent; radius: 20; plain: true; color: "#d44e7d" } Icon { anchors.centerIn: parent; size: 20; name: "playFull"; color: "white" } }
                        }
                    }
                    Label { x: 12; y: 210; width: parent.width - 24; height: 20; elide: Text.ElideRight; raw: true; text: card.modelData.title; px: 15; bold: true; color: Theme.text1 }
                    Label { x: 12; y: 234; width: parent.width - 24; height: 16; elide: Text.ElideRight; text: card.modelData.sub; px: 12; color: Theme.text3 }
                    Plate { x: 10; y: 260; width: parent.width - 20; height: 28; radius: 14; plain: true; color: Theme.bone; Label { anchors.centerIn: parent; text: card.modelData.time; px: 13; bold: true; color: card.modelData.out ? Theme.text1 : Theme.text3 } }
                    HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) settle.restart(); else settle.stop() }
                    Timer { id: settle; interval: 180; onTriggered: week.wide = card.index }
                    Tap { onTapped: if (!(card.on && love.hovered)) week.desk.enter(card.modelData) }
                }
            }
        }
    }
    Repeater {
        model: [-1, 1]
        Item {
            id: arrow
            required property int modelData
            objectName: "week" + (modelData > 0 ? "Next" : "Prev")
            visible: modelData > 0 ? week.at < week.most : week.at > 0
            x: modelData > 0 ? week.width - 38 : -12; y: 75; width: 50; height: 50
            Shade { corner: 25; blur: 8; offset: Qt.vector2d(0, 2); color: "#33000000" }
            Plate { anchors.fill: parent; radius: 25; plain: true; color: Theme.dark ? "#202023" : "#ffffff" }
            Icon { anchors.centerIn: parent; size: 18; name: "right"; rotation: arrow.modelData > 0 ? 0 : 180; color: Theme.text1 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { week.at = Math.max(0, Math.min(week.most, week.at + arrow.modelData * Math.max(1, week.columns))); week.wide = Math.min(week.cards.length - 1, week.at) } }
        }
    }
}
