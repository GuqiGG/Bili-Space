import QtQuick
import BiliSpace

// 整页的新番时间表：上面选日期，下面按时间一行一行排
Item {
    id: part
    property var desk
    property var days: []
    property int day: 0
    readonly property var rows: { const out = []; for (const c of days[day]?.cards ?? []) { const last = out[out.length - 1]; if (last && last.time === c.clock) last.cards.push(c); else out.push({ time: c.clock, cards: [c] }) } return out }
    readonly property int columns: Math.max(1, Math.floor((width - 90 + 16) / 300))
    height: strip.height + 24 + list.height + 60
    Row {
        id: strip
        readonly property real cell: Math.min(96, (part.width - 8 * (part.days.length - 1)) / Math.max(1, part.days.length))
        spacing: 8; height: 58
        Repeater {
            model: part.days
            Item {
                id: tab
                required property var modelData
                required property int index
                readonly property bool on: index === part.day
                objectName: "day-" + index
                width: strip.cell; height: 58
                Plate { anchors.fill: parent; radius: 8; plain: true; color: tab.on ? "#d44e7d" : hot.hovered ? Theme.bone : "transparent"; Behavior on color { enabled: !Theme.still; ColorAnimation { duration: 160 } } }
                Label { anchors.horizontalCenter: parent.horizontalCenter; y: 8; height: 22; text: tab.modelData.name; px: 15; bold: true; color: tab.on ? "white" : tab.modelData.today ? "#d44e7d" : Theme.text1 }
                Label { anchors.horizontalCenter: parent.horizontalCenter; y: 31; height: 18; text: tab.modelData.date ?? ""; px: 12; color: tab.on ? "#ccffffff" : Theme.text3 }
                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: part.day = tab.index }
            }
        }
    }
    Column {
        id: list
        y: strip.height + 24; width: parent.width; spacing: 20
        Label { visible: !part.rows.length; width: parent.width; height: 160; horizontalAlignment: Text.AlignHCenter; text: part.days.length ? "这一天没有更新" : "加载中..."; px: 14; color: Theme.text3 }
        Repeater {
            model: part.rows
            Item {
                id: row
                required property var modelData
                width: list.width; height: grid.height
                Label { y: 24; height: 24; text: row.modelData.time; px: 18; bold: true; color: Theme.text1 }
                Rectangle { x: 70; width: 1; height: parent.height; color: Theme.edge }
                Rectangle { x: 66.5; y: 32; width: 8; height: 8; radius: 4; antialiasing: true; color: "#d44e7d" }
                Grid {
                    id: grid
                    x: 90; columns: part.columns; columnSpacing: 16; rowSpacing: 12
                    Repeater {
                        model: row.modelData.cards
                        Item {
                            id: card
                            required property var modelData
                            objectName: "weekly-" + modelData.sid
                            width: (part.width - 90 - 16 * (part.columns - 1)) / part.columns; height: 72
                            Plate { width: 72; height: 72; radius: 8; plain: true; color: Theme.bone }
                            Picture { width: 72; height: 72; radius: 8; plain: true; address: card.modelData.square; zoom: over.hovered ? 1.05 : 1 }
                            Label { x: 84; y: 6; width: parent.width - 84; height: 22; elide: Text.ElideRight; raw: true; text: card.modelData.title; px: 15; bold: true; color: over.hovered ? "#00aeec" : Theme.text1 }
                            Label { x: 84; y: 30; width: parent.width - 84; height: 18; elide: Text.ElideRight; text: card.modelData.late || card.modelData.sub; px: 13; color: card.modelData.late ? "#ff7f24" : card.modelData.out ? "#00aeec" : Theme.text3 }
                            Label { x: 84; y: 50; width: parent.width - 84; height: 16; elide: Text.ElideRight; text: card.modelData.fans; px: 12; color: Theme.text3 }
                            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                            Tap { onTapped: part.desk.enter(card.modelData) }
                        }
                    }
                }
            }
        }
    }
}
