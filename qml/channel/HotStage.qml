import QtQuick
import BiliSpace

// 新热推荐：左边大图，右边介绍和一排小图
Item {
    id: hot
    property var cards: []
    property var desk
    property int at: 0
    readonly property var card: cards[at] ?? null
    readonly property real pictureW: width * .6
    onCardsChanged: at = 0
    property bool loud: false
    // 露出来超过一半才放
    readonly property bool seen: { const watch = [desk?.offset, desk?.height, height, visible]; if (!visible || !desk?.visible) return false; let down = 0; for (let i = hot; i && i !== desk; i = i.parent) down += i.y; const top = down === down ? mapToItem(desk, 0, 0).y : 0; return top > -height * .5 && top + height * .5 < desk.height }
    height: pictureW * 9 / 16 + 24
    Plate { x: hot.width * .05; y: 24; width: hot.width * .95; height: hot.height - 24; radius: 12; plain: true; color: Theme.dark ? "#23292e" : "#e8f1f6" }
    Picture { x: hot.pictureW; y: 24; width: hot.width - x; height: hot.height - 24; topRight: 12; bottomRight: 12; plain: true; address: hot.card?.big ?? ""; opacity: .1 }
    Item {
        width: hot.pictureW; height: width * 9 / 16
        Plate { anchors.fill: parent; radius: 12; plain: true; color: Theme.bone }
        Picture { anchors.fill: parent; radius: 12; plain: true; address: hot.card?.big ?? "" }
        // 看得见的时候自动放这一段，放完换下一部
        Teaser {
            id: teaser
            objectName: "hotTeaser"
            anchors.fill: parent; corner: 12; desk: hot.desk
            clip: hot.card?.clip ?? null; on: hot.seen; loud: hot.loud
            onDone: next.restart()
            onFailed: if (hot.cards.length > 1) skip.restart()
        }
        Timer { id: next; interval: 400; onTriggered: hot.at = (hot.at + 1) % Math.max(1, Math.min(6, hot.cards.length)) }
        Timer { id: skip; interval: 6000; onTriggered: if (hot.seen) next.restart() }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: hot.desk.enter(hot.card) }
        Item {
            objectName: "hotLoud"
            visible: teaser.playing
            anchors { right: parent.right; bottom: parent.bottom; margins: 12 }
            width: 34; height: 34
            Rectangle { anchors.fill: parent; radius: 17; antialiasing: true; color: ear.hovered ? "#99000000" : "#66000000" }
            Icon { anchors.centerIn: parent; size: 18; name: hot.loud ? "loud" : "hush"; color: "white" }
            HoverHandler { id: ear; cursorShape: Qt.PointingHandCursor }
            Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: hot.loud = !hot.loud }
        }
    }
    Item {
        x: hot.pictureW + 28; y: 24; width: hot.width - x - 16; height: hot.height - 24
        clip: true
        Label { id: name; y: 32; width: parent.width; height: 38; elide: Text.ElideRight; raw: true; text: hot.card?.title ?? ""; px: 26; bold: true; color: Theme.text1 }
        Row {
            y: 78; spacing: 8
            visible: !!hot.card?.score
            Label { id: points; height: 40; text: hot.card?.score ?? ""; px: 32; bold: true; italic: true; color: Theme.text1 }
            Column { y: 6; spacing: 3; Row { spacing: 3; Repeater { model: 5; Glyph { required property int index; name: "star5"; size: 12; color: index < Math.round((hot.card?.score ?? 0) / 2) ? Theme.text1 : Theme.text3 } } } Label { text: (hot.card?.voters ?? "") + "人点评"; px: 12; color: Theme.text3; visible: !!hot.card?.voters } }
        }
        Label { y: hot.card?.score ? 126 : 84; width: parent.width; height: 44; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; text: hot.card?.about ?? ""; px: 14; line: 21; color: Theme.text2 }
        Row {
            y: hot.card?.score ? 184 : 142; spacing: 20
            Repeater {
                model: ["play", "follow"]
                Item {
                    id: knob
                    required property string modelData
                    readonly property bool on: modelData === "follow" && (hot.desk.follows[hot.card?.sid ?? ""] ?? false)
                    objectName: "hot-" + modelData
                    width: 48; height: 48
                    Plate { anchors.fill: parent; radius: 24; plain: true; color: knob.on ? "#d44e7d" : Theme.dark ? (lit.hovered ? "#4deeeef0" : "#33eeeef0") : (lit.hovered ? "#33000000" : "#1f000000") }
                    Icon { anchors.centerIn: parent; size: 22; name: knob.modelData === "play" ? "playFull" : knob.on ? "check" : "heart"; color: knob.on ? "white" : Theme.text1 }
                    HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: if (knob.modelData === "play") hot.desk.enter(hot.card); else hot.desk.follow(hot.card.sid) }
                }
            }
        }
        Row {
            anchors { bottom: parent.bottom; bottomMargin: 22 } spacing: 8
            Repeater {
                model: hot.cards.slice(0, 6)
                Item {
                    id: small
                    required property var modelData
                    required property int index
                    readonly property bool on: index === hot.at
                    objectName: "hotThumb-" + index
                    width: 104; height: 59; anchors.bottom: parent.bottom
                    opacity: on ? 1 : over.hovered ? .9 : .6
                    Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 180 } }
                    Plate { visible: small.on; x: -3; y: -3; width: parent.width + 6; height: parent.height + 6; radius: 11; plain: true; color: Theme.dark ? "#b3ffffff" : "#d44e7d" }
                    Picture { anchors.fill: parent; radius: 8; plain: true; address: small.modelData.big }
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: hot.at = small.index }
                }
            }
        }
    }
}
