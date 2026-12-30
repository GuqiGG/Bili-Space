import QtQuick
import BiliSpace
import BiliSpace.Core

// 用户和主播的名片
Item {
    id: person
    property var card
    property bool followed: false
    readonly property bool host: card?.kind === "host"
    signal open
    signal follow
    height: 86
    Item {
        objectName: "personFace"
        width: 86; height: 86
        Picture { anchors.fill: parent; circle: true; address: person.card?.face ?? "" }
        Rectangle { anchors.fill: parent; radius: 43; antialiasing: true; color: "transparent"; border { width: .8; color: Theme.dark ? "#27272c" : "#f1f2f3" } }
        Rectangle {
            visible: !person.host && (person.card?.proof ?? -1) >= 0
            x: 56; y: 57; width: 30; height: 30; radius: 15; antialiasing: true; color: "white"
            Rectangle { anchors { fill: parent; margins: 2.4 } radius: width / 2; antialiasing: true; color: person.card?.proof === 0 ? "#ffcc33" : "#47c1ff"; Icon { anchors.centerIn: parent; size: 22; name: "bolt"; color: "white" } }
        }
        Loader {
            active: person.card?.live === true
            x: 7.6; y: 66.2
            sourceComponent: Item {
                width: 70.8; height: 23.8
                Plate { anchors.fill: parent; radius: 8; plain: true; color: Theme.page }
                Plate { anchors { fill: parent; margins: 2.4 } radius: 6; plain: true; color: "#ff6699" }
                Repeater {
                    model: 3
                    Rectangle {
                        id: bar
                        required property int index
                        property real k: .5
                        x: 11 + index * 4; width: 2; height: 10 * k; y: 17 - height; radius: 1; color: "white"; antialiasing: true
                        SequentialAnimation on k {
                            running: bar.visible && Application.active && !Theme.still
                            loops: Animation.Infinite
                            PauseAnimation { duration: bar.index * 130 }
                            NumberAnimation { from: .35; to: 1; duration: 320; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 1; to: .35; duration: 320; easing.type: Easing.InOutSine }
                            PauseAnimation { duration: (2 - bar.index) * 130 }
                        }
                    }
                }
                Label { x: 27; height: parent.height; text: "直播中"; px: 12; color: "white" }
            }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: person.open() }
    }
    HitText {
        id: name
        x: 101; y: 2; height: 22.5
        width: Math.min(implicitWidth, person.width - 101 - 60)
        elide: Text.ElideRight
        shown: person.card?.shown ?? person.card?.name ?? ""
        px: 18; bold: true
        color: hot.hovered ? "#00aeec" : Theme.text1
        Behavior on color { ColorAnimation { duration: 200 } }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: person.open() }
    }
    LevelMark { visible: !person.host; x: name.x + name.width + 10; y: 4; level: person.card?.level ?? 0; senior: person.card?.senior === true }
    Label { id: line; x: 101; y: 29.5; height: 17.6; width: Math.min(implicitWidth, person.width - 116); elide: Text.ElideRight; text: (person.card?.line ?? "") + (person.card?.sign ? "  " + person.card.sign : ""); px: 13; color: person.host ? Theme.text3 : Theme.text2 }
    Row {
        visible: person.host
        x: line.x + line.width + 10; y: 29.5; spacing: 5
        Repeater {
            model: person.host ? person.card.tags : []
            Item {
                required property string modelData
                // 放不下的整个不要，不截一半
                visible: x + width <= person.width - 15 - (line.x + line.width + 10)
                width: tag.implicitWidth + 11.6; height: 17.6
                Plate { anchors.fill: parent; radius: 4; plain: true; color: "transparent"; borderWidth: .8; borderColor: "#9499a0" }
                Label { id: tag; anchors.centerIn: parent; text: parent.modelData; px: 12; color: "#9499a0" }
            }
        }
    }
    FollowButton { objectName: "follow-" + (person.card?.mid ?? ""); x: 101; y: 52; followed: person.followed; onClicked: person.follow() }
}
