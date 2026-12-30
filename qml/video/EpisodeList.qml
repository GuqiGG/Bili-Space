import QtQuick
import BiliSpace

// 合集和分 P
Item {
    id: box
    property var list: null
    signal picked(var item)
    readonly property int count: list?.items.length ?? 0
    height: visible ? 58 + Math.min(8, count) * 35 : 0
    function time(s) { const two = n => String(n).padStart(2, "0"); return s >= 3600 ? two(Math.floor(s / 3600)) + ":" + two(Math.floor(s / 60) % 60) + ":" + two(s % 60) : two(Math.floor(s / 60)) + ":" + two(s % 60) }
    Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.bone }
    Label { id: title; x: 16; y: 14; width: Math.min(implicitWidth, parent.width - 100); elide: Text.ElideRight; raw: true; text: box.list?.title ?? ""; px: 15; bold: true; color: Theme.text1; height: 20 }
    Label { x: title.x + title.width + 8; y: 14; height: 20; text: "(" + ((box.list?.at ?? 0) + 1) + "/" + box.count + ")"; px: 13; color: Theme.text3 }
    ListView {
        id: rows
        objectName: "episodes"
        x: 8; y: 46
        width: parent.width - 16; height: parent.height - 54
        clip: true
        interactive: false
        boundsBehavior: Flickable.StopAtBounds
        model: box.list?.items ?? []
        Wheel { view: rows }
        onModelChanged: Qt.callLater(() => positionViewAtIndex(Math.max(0, box.list?.at ?? 0), ListView.Center))
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool current: index === box.list?.at
            objectName: "episode-" + index
            width: rows.width; height: 35
            Plate { anchors.fill: parent; radius: 6; plain: true; color: row.current ? Theme.dark ? "#161618" : "#ffffff" : over.hovered ? Qt.alpha(Theme.text1, .06) : "transparent" }
            Label { x: 8; width: parent.width - 70; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.title; elide: Text.ElideRight; px: 14; bold: true; color: row.current || over.hovered ? "#00aeec" : Theme.text1 }
            Label { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: box.time(row.modelData.length || 0); px: 13; color: Theme.text3 }
            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: if (!row.current) box.picked(row.modelData) }
        }
    }
}
