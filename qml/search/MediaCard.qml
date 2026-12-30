import QtQuick
import BiliSpace
import BiliSpace.Core

// 番剧、影视
Item {
    id: tile
    property var card
    signal go(string url)
    readonly property real textW: Math.min(645, width - 180)
    readonly property var parts: card?.parts ?? []
    height: 198
    Item {
        width: 148; height: 198
        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.bone }
        Picture { anchors.fill: parent; radius: 6; plain: true; address: tile.card?.cover ?? "" }
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        Rectangle { x: 94; y: 144; width: 44; height: 44; radius: 22; color: "#99000000"; opacity: over.hovered ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } } Icon { anchors.centerIn: parent; anchors.horizontalCenterOffset: 1; size: 20; name: "playFull"; color: "white" } }
        Tap { onTapped: tile.go(tile.card.url) }
    }
    Item {
        x: 164; width: tile.textW; height: 198
        Item {
            id: tag
            visible: !!tile.card?.type
            y: 1.2; width: visible ? kind.implicitWidth + 11.6 : 0; height: 17.6
            Plate { anchors.fill: parent; radius: 4; plain: true; color: "transparent"; borderWidth: .8; borderColor: "#00aeec" }
            Label { id: kind; anchors.centerIn: parent; text: tile.card?.type ?? ""; px: 12; color: "#00aeec" }
        }
        HitText { x: tag.visible ? tag.width + 6 : 0; width: parent.width - x; height: 20; elide: Text.ElideRight; shown: tile.card?.shown ?? ""; px: 16; bold: true; color: named.hovered ? "#00aeec" : Theme.text1; HoverHandler { id: named; cursorShape: Qt.PointingHandCursor } Tap { onTapped: tile.go(tile.card.url) } }
        Label { y: 28; width: parent.width; height: 18; elide: Text.ElideRight; text: tile.card?.style ?? ""; px: 13; color: Theme.text2 }
        Label { y: 50; width: parent.width; height: 18; elide: Text.ElideRight; visible: !!tile.card?.cast; text: "出演:" + (tile.card?.cast ?? ""); px: 13; color: Theme.text2 }
        Label { y: tile.card?.cast ? 72 : 50; width: parent.width; wrapMode: Text.Wrap; lines: 3; elide: Text.ElideRight; visible: !!tile.card?.about; text: "简介:" + (tile.card?.about ?? ""); px: 13; line: 18; color: Theme.text3 }
        Label { id: voters; y: 137; height: 20; text: tile.card?.voters ?? ""; px: 13; color: Theme.text2 }
        Label { x: voters.text ? voters.implicitWidth + 6 : 0; y: 134; height: 24; text: tile.card?.score ?? ""; px: 20; bold: true; color: "#ffa058" }
        SortChip { objectName: "watchNow"; y: 164; width: 100; height: 34; kind: "main"; text: "立即观看"; onClicked: tile.go(tile.card.url) }
        // 集数多的番剧：一排小方块，放不下的收进最后一个
        Row {
            visible: tile.parts.length > 0 && tile.card?.grid === true
            x: 108; y: 164; spacing: 8
            readonly property int room: Math.max(1, Math.floor((tile.textW - 108 + 8) / 42))
            Repeater {
                model: parent.visible ? Math.min(parent.room, tile.parts.length) : 0
                SortChip {
                    required property int index
                    readonly property bool rest: index === parent.room - 1 && tile.parts.length > parent.room
                    implicitWidth: 34; width: 34; height: 34; px: 13; kind: "frame"
                    text: rest ? "···" : tile.parts[index].mark
                    onClicked: tile.go(rest ? tile.card.url : tile.parts[index].url)
                }
            }
        }
        Item {
            id: pick
            objectName: "pickPart"
            visible: tile.parts.length > 0 && tile.card?.grid !== true
            x: 108; y: 164; width: Math.min(340, tile.textW - 108); height: 34
            Plate { anchors.fill: parent; radius: 8; plain: true; color: Theme.dark ? "#26262b" : "#ffffff"; borderWidth: 1; borderColor: Theme.dark ? "#38383f" : "#e3e5e7" }
            Label { x: 12.8; width: parent.width - 76; height: 34; elide: Text.ElideRight; raw: true; text: tile.parts[0]?.title ?? ""; px: 14; color: Theme.dark ? "#61666d" : "#61666d" }
            Label { x: parent.width - 58; height: 34; text: "选集"; px: 14; color: Theme.dark ? "#d4d4dc" : Theme.text1 }
            Nib { x: parent.width - 26; anchors.verticalCenter: parent.verticalCenter;  rotation: list.open ? -90 : 90; color: Theme.dark ? "#d4d4dc" : Theme.text1; Behavior on rotation { NumberAnimation { duration: 200 } } }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: list.open = !list.open }
        }
    }
    PopCard {
        id: list
        x: 164 + pick.x; y: 164 - height - 6
        width: pick.width; height: Math.min(6, tile.parts.length) * 34 + 12
        corner: 8; plain: true; rise: 4; originY: height
        color: Theme.dark ? "#26262b" : "#ffffff"; outline: Theme.edge; shadeBlur: 30; shadeY: 6; shadeColor: "#33000000"
        Smooth {
            anchors { fill: parent; margins: 6 }
            contentHeight: tile.parts.length * 34
            Repeater {
                model: list.visible ? tile.parts : []
                Item {
                    id: part
                    objectName: "part-" + index
                    required property var modelData
                    required property int index
                    y: index * 34; width: list.width - 12; height: 34
                    Plate { anchors.fill: parent; radius: 6; plain: true; color: hot.hovered ? Theme.bone : "transparent" }
                    Label { x: 8; width: parent.width - 16; height: 34; elide: Text.ElideRight; raw: true; text: part.modelData.title; px: 13; color: hot.hovered ? "#00aeec" : Theme.text1 }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: { list.open = false; tile.go(part.modelData.url || tile.card.url) } }
                }
            }
        }
    }
}
