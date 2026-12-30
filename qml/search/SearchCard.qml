import QtQuick
import BiliSpace
import BiliSpace.Core

// 搜出来的视频或直播间。film：UP 主名片里那几个视频，不写名字，只写日期
Item {
    id: tile
    property var card
    property bool film: false
    property bool later: false
    readonly property bool live: card?.kind === "live"
    readonly property real coverH: width * 9 / 16
    signal play
    signal owner
    signal keep
    height: coverH + 8 + (live ? 42 : 64)
    Item {
        width: parent.width; height: tile.coverH
        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.bone }
        Picture { anchors.fill: parent; radius: 6; plain: true; address: tile.card?.cover ?? "" }
        Loader { anchors.fill: parent; active: over.hovered && !tile.live; sourceComponent: Glimpse { card: tile.card } }
        CoverStats { width: parent.width; anchors.bottom: parent.bottom; card: tile.card; px: 13; eye: tile.live; dark: .5; icon: tile.live ? 16 : 18; hushed: over.hovered && !tile.live }
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: tile.play() }
        Loader {
            anchors { right: parent.right; rightMargin: 8 }
            y: 8
            active: over.hovered && !tile.live
            sourceComponent: Item {
                objectName: "searchLater"
                width: hot.hovered && tile.width >= 150 ? words.implicitWidth + 32 : 28; height: 28
                Plate { anchors.fill: parent; radius: 6; plain: true; color: "#cc212121" }
                Glyph { x: 3; y: 3; name: tile.later ? "check" : "watchNext"; size: 22 }
                Label { id: words; visible: parent.width > 28; x: 29; anchors.verticalCenter: parent.verticalCenter; text: tile.later ? "已添加稍后再看" : "添加至稍后再看"; color: "white"; px: 14 }
                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: tile.keep() }
            }
        }
    }
    HitText {
        y: tile.coverH + 8
        width: parent.width - (tile.live ? 16 : 22)
        readonly property real size: tile.live ? 15 : 14
        shown: (tile.live ? "\u00a0".repeat(Math.ceil(64.6 / (Theme.blank * size))) : "") + (tile.card?.shown ?? "")
        px: size; line: 22; bold: true
        wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight
        color: named.hovered ? "#00aeec" : Theme.text1
        Behavior on color { ColorAnimation { duration: 200 } }
        HoverHandler { id: named; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: tile.play() }
    }
    Loader { active: tile.live; y: tile.coverH + 9.2; sourceComponent: Living { px: 12 } }
    Label { visible: tile.film; y: tile.coverH + 56; height: 16; text: tile.card?.date ?? ""; px: 13; color: Theme.text3 }
    Owner { visible: !tile.film; y: tile.coverH + 56; width: parent.width; card: Object.assign({}, tile.card, { blocking: tile.knocking }); px: 13; mark: 16; block: Prefs.blacklistButtons && !!tile.card?.mid; onPicked: tile.owner(); onBlocked: { tile.knocking = Account.signedIn; Feed.block({ id: "", mid: String(tile.card.mid), name: tile.card.name }) } }
    // 拉黑以后淡掉，不让后面的卡片跳位置
    property bool knocking: false
    property bool knocked: false
    opacity: knocked ? .22 : 1
    enabled: !knocked
    Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 300 } }
    onCardChanged: knocked = knocking = false
    Connections { target: Feed; function onBlocked(mid) { if (String(tile.card?.mid ?? "") === mid) tile.knocked = true } function onSay() { tile.knocking = false } }
}
