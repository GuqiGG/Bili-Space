import QtQuick
import BiliSpace
import BiliSpace.Core

// 综合里最上面那位 UP 主：名片加最近的几个视频
Item {
    id: big
    property var card
    property bool followed: false
    property int most: 6
    property var laters: ({})
    signal open
    signal follow
    signal play(var film)
    signal keep(var film)
    signal all
    readonly property var films: (card?.films ?? []).slice(0, most)
    readonly property real cell: (width - (most - 1) * 16) / most
    height: 30 + 68 + (films.length ? 15 + cell * 9 / 16 + 72 : 0) + 30
    Item {
        y: 25.1; width: 68.8; height: 68.8
        Picture { anchors.fill: parent; circle: true; address: big.card?.face ?? "" }
        Rectangle {
            visible: (big.card?.proof ?? -1) >= 0
            x: 45; y: 46; width: 24; height: 24; radius: 12; antialiasing: true; color: "white"
            Rectangle { anchors { fill: parent; margins: 2 } radius: width / 2; antialiasing: true; color: big.card?.proof === 0 ? "#ffcc33" : "#47c1ff"; Icon { anchors.centerIn: parent; size: 17; name: "bolt"; color: "white" } }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: big.open() }
    }
    Label {
        id: name
        x: 84; y: 32; height: 32
        width: Math.min(implicitWidth, big.width - 84 - 160); elide: Text.ElideRight
        text: big.card?.name ?? ""; px: 18; bold: true; color: hot.hovered ? "#00aeec" : Theme.text1
        Behavior on color { ColorAnimation { duration: 200 } }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: big.open() }
    }
    LevelMark { id: mark; x: name.x + name.width + 10; y: 41; level: big.card?.level ?? 0; senior: big.card?.senior === true }
    FollowButton { objectName: "followBig"; x: mark.x + mark.width + 8; y: 32; px: 16; followed: big.followed; onClicked: big.follow() }
    Label { x: 84; y: 72; height: 19; width: big.width - 84; elide: Text.ElideRight; text: (big.card?.line ?? "") + (big.card?.sign ? "  " + big.card.sign : ""); px: 14; color: Theme.text2 }
    Repeater {
        model: big.films
        SearchCard {
            required property var modelData
            required property int index
            objectName: "film-" + index
            x: index * (big.cell + 16); y: 113
            width: big.cell
            card: modelData; film: true
            later: !!big.laters[modelData.bvid]
            onPlay: big.play(modelData)
            onKeep: big.keep(modelData)
        }
    }
    Rectangle { y: parent.height; width: parent.width; height: .8; color: Theme.dark ? "#27272c" : "#f1f2f3" }
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 16; width: more.implicitWidth + 47; height: 32
        // 底色盖住横线
        Rectangle { anchors.fill: parent; color: Theme.page }
        Plate { anchors.fill: parent; radius: 8; plain: true; color: Theme.dark ? "#26262b" : lit.hovered ? "#dff6fd" : Theme.page }
        Label { id: more; x: 15; height: 32; text: big.films.length ? "查看TA的所有稿件" : "暂无视频稿件，前往TA的空间"; px: 14; color: Theme.dark ? "#d4d4dc" : "#00aeec" }
        Nib { x: parent.width - 28; anchors.verticalCenter: parent.verticalCenter;  color: more.color }
        HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: big.all() }
    }
}
