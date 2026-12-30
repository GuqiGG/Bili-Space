import QtQuick
import BiliSpace
import BiliSpace.Core

// 标题下面那行：UP 图标或推荐理由、名字、日期、拉黑
Item {
    id: row
    property var card
    property real px: 13
    property bool block: false
    signal picked
    signal blocked
    height: Math.max(17, block ? knock.height : 0)
    property real mark: 17
    readonly property string reason: card?.reason ?? ""
    readonly property bool tagged: !!reason && width >= 170
    readonly property real lead: tagged ? badge.width + 4 : mark + 2
    readonly property real tail: (date.text ? date.implicitWidth + 4 : 0) + (block ? knock.width + 6 : 0)

    Item {
        id: badge
        visible: row.tagged
        anchors.verticalCenter: parent.verticalCenter
        width: why.implicitWidth + 8; height: 17
        Plate { anchors.fill: parent; radius: 4; plain: true; color: Theme.dark ? "#31190f" : "#ffede2" }
        Label { id: why; anchors.centerIn: parent; text: row.reason; color: Theme.dark ? "#e1540d" : "#ff661a"; px: row.px }
    }
    Item {
        id: who
        objectName: "ownerName"
        anchors.verticalCenter: parent.verticalCenter
        width: row.lead + Math.min(name.width, name.inked) + (date.text ? date.implicitWidth + 4 : 0); height: 17
        readonly property color ink: over.hovered ? Theme.blue : Theme.text3
        Glyph { visible: !row.tagged; name: "up_"; size: row.mark; anchors.verticalCenter: parent.verticalCenter; color: who.ink }
        Label { id: name; x: row.lead; height: 17; width: Math.min(implicitWidth, Math.max(0, row.width - row.lead - row.tail)); elide: Text.ElideRight; text: row.card?.name ?? ""; color: who.ink; px: row.px }
        Label { id: date; x: name.x + Math.min(name.width, name.inked) + 4; height: 17; text: row.card?.date ? "· " + row.card.date : ""; color: who.ink; px: row.px }
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: row.picked() }
    }
    Item {
        id: knock
        objectName: "block"
        visible: row.block
        x: who.width + 6
        anchors.verticalCenter: parent.verticalCenter
        width: word.implicitWidth + 11.6; height: row.px * 1.6 + .4
        readonly property bool waiting: row.card?.blocking === true
        readonly property color ink: waiting ? Theme.dark ? "#40ffffff" : "#b8bcc0" : hot.hovered ? Theme.dark ? "#ff6b6b" : "#e25d5d" : Theme.dark ? "#80ffffff" : "#9499a0"
        scale: press.pressed ? .95 : 1
        Plate { anchors.fill: parent; radius: 4; plain: true; borderWidth: 1; borderColor: knock.waiting ? Theme.dark ? "#14ffffff" : "#d9dce0" : hot.hovered ? knock.ink : Theme.dark ? "#33ffffff" : "#c9ccd0"; color: hot.hovered && !knock.waiting ? Qt.alpha(knock.ink, .11) : "transparent" }
        Label { id: word; anchors.centerIn: parent; text: knock.waiting ? "拉黑中…" : "拉黑"; color: knock.ink; px: row.px }
        HoverHandler { id: hot; enabled: !knock.waiting; cursorShape: Qt.PointingHandCursor }
        Tap { id: press; enabled: !knock.waiting; onTapped: row.blocked() }
    }
}
