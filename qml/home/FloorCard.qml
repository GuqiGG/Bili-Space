import QtQuick
import BiliSpace
import BiliSpace.Core

// 夹在推荐里的大卡片：直播、番剧、国创、综艺、课堂、电影、电视剧、纪录片、漫画
Item {
    id: tile
    property var card
    property bool big: false
    readonly property bool empty: card?.empty === true
    readonly property real coverH: (width - 1.6) * 9 / 16
    readonly property real titlePx: Math.max(11, Math.min(15, width * .0625))
    readonly property real smallPx: Math.max(10, Math.min(13, width * .054))
    readonly property var tints: ({ "直播": "#23ade5", "番剧": "#fb813a", "国创": "#f25d6e", "综艺": "#ff8a34", "课堂": "#ffb11b", "电影": "#7b8cff", "电视剧": "#36b7a0", "纪录片": "#4aa3f0", "漫画": "#f06aa7" })
    readonly property var marks: ({ "直播": "kindLive", "番剧": "kindTv", "国创": "kindFruit", "综艺": "kindMic", "课堂": "kindBook", "电影": "kindFilm", "电视剧": "kindTv", "纪录片": "kindLens", "漫画": "kindPage" })
    signal play
    height: coverH + (big ? 95.6 : 89.6)

    Shade { corner: 6; blur: 40; color: "#08000000" }
    Plate { anchors.fill: parent; radius: 6; plain: true; borderWidth: .8; borderColor: Theme.edge; color: over.hovered && !tile.empty ? Theme.bone : Theme.dark ? "#202023" : "#ffffff"; Behavior on color { ColorAnimation { duration: 200 } } }
    Item {
        x: .8; y: .8
        width: parent.width - 1.6; height: tile.coverH
        Plate { anchors.fill: parent; radius: 5; plain: true; color: Theme.bone }
        Picture { anchors.fill: parent; radius: 5; plain: true; address: tile.card?.cover ?? "" }
        CoverStats { visible: !tile.empty && !!(tile.card?.play || tile.card?.area); width: parent.width; anchors.bottom: parent.bottom; corner: 5; card: tile.card; px: tile.smallPx; eye: tile.card?.living === true }
        Item {
            x: 6; y: 6
            width: kind.implicitWidth + (tile.big ? 38 : 34); height: 27
            Plate { anchors.fill: parent; radius: 6; plain: true; color: "white" }
            Glyph { x: 6; anchors.verticalCenter: parent.verticalCenter; size: tile.big ? 24 : 20; name: tile.marks[tile.card?.type] ?? "kindTv"; color: tile.tints[tile.card?.type] ?? "#fb7299" }
            Label { id: kind; x: tile.big ? 32 : 28; anchors.verticalCenter: parent.verticalCenter; text: tile.card?.type ?? ""; color: "#18191c"; bold: true; px: tile.titlePx }
        }
    }
    Item {
        visible: !tile.empty
        x: 12.8
        y: tile.coverH + 8.8
        width: parent.width - 25.6
        Label {
            id: title
            width: parent.width
            text: (tile.card?.living ? "\u00a0".repeat(Math.ceil((tile.titlePx * 3 + 28.6) / (Theme.blank * tile.titlePx))) : "") + (tile.card?.shown ?? "")
            px: tile.titlePx; line: tile.titlePx * 1.45
            topPadding: tile.card?.living ? 3 : 0
            bold: true
            wrapMode: Text.Wrap
            lines: 2
            elide: Text.ElideRight
            color: Theme.dark ? "#d4d4dc" : "#202024"
        }
        Loader { active: tile.card?.living === true; y: 1; sourceComponent: Living { px: tile.titlePx } }
        Glyph { visible: tile.card?.up === true; y: 47; name: "up_"; size: 17; color: Theme.text3 }
        Label { x: tile.card?.up ? 19 : 0; y: 47; height: 17; width: parent.width - x; elide: Text.ElideRight; text: tile.card?.sub ?? ""; color: Theme.text3; px: tile.smallPx }
    }
    HoverHandler { id: over; cursorShape: tile.empty ? Qt.ArrowCursor : Qt.PointingHandCursor }
    Tap { enabled: !tile.empty; onTapped: tile.play() }
}
