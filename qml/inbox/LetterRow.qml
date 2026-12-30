import QtQuick
import BiliSpace
import BiliSpace.Core

// 左边的一行：头像、名字、最后一句话、几条没看
Item {
    id: row
    property var pane
    property var talk
    readonly property bool on: !!talk && talk.key === pane.active
    readonly property string name: talk ? talk.box ? talk.name : pane.named(talk) : ""
    readonly property string said: !talk ? "" : talk.box === 2 && talk.who && pane.faces[talk.who]?.name ? (talk.unread ? "[" + talk.unread + "条]" : "") + pane.faces[talk.who].name + "：" + talk.said : talk.said
    objectName: talk ? "talk-" + talk.key : ""
    height: 78
    Rectangle { anchors.fill: parent; color: row.on || over.hovered ? Theme.bone : row.talk?.pinned > 0 ? Theme.dark ? "#202023" : "#f1f2f3" : "transparent" }
    Picture { visible: !row.talk?.box; x: 24; y: 19; width: 40; height: 40; circle: true; address: row.talk && !row.talk.box ? row.pane.faced(row.talk) : "" }
    Rectangle { visible: !!row.talk?.box; x: 24; y: 19; width: 40; height: 40; radius: 20; antialiasing: true; color: row.talk?.box === 5 ? "#ffc65c" : row.talk?.box === 3 ? "#ff6d8d" : "#ff9db5"; Glyph { anchors.centerIn: parent; size: 22; name: row.talk?.box === 5 ? "funnel" : row.talk?.box === 3 ? "team" : "mail"; color: "white" } }
    Label { x: 72; y: 19; width: 126; height: 22; elide: Text.ElideRight; text: row.name; px: 14; bold: true; color: Theme.text1 }
    Label { x: 72; y: 41; width: 155; height: 18; elide: Text.ElideRight; text: row.said; px: 12; color: Theme.text3 }
    readonly property int n: talk?.unread ?? 0
    readonly property color pink: Theme.dark ? "#d44e7d" : "#ff6699"
    Rectangle { visible: row.n > 0 && !row.talk.box && !row.talk.muted; x: parent.width - 8 - width; y: 20; width: Math.max(16, num.implicitWidth + 8); height: 16; radius: 8; antialiasing: true; color: row.pink; Label { id: num; anchors.centerIn: parent; text: row.n > 99 ? "99+" : row.n; px: 12; bold: true; color: "white" } }
    Rectangle { visible: row.n > 0 && !!row.talk.box; x: parent.width - 21; y: 27; width: 6; height: 6; radius: 3; antialiasing: true; color: row.pink }
    Glyph { visible: !!row.talk?.muted; x: parent.width - 26 - (row.n ? 10 : 0); y: 20; size: 16; name: "bellMute"; color: Theme.dark ? "#73737e" : "#c9ccd0" }
    Rectangle { visible: row.n > 0 && !!row.talk?.muted; x: parent.width - 14; y: 25; width: 6; height: 6; radius: 3; antialiasing: true; color: row.pink }
    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
    // 点叉的那一下不算打开
    Tap { onTapped: if (row.talk && !off.hovered) row.pane.pick(row.talk) }
    Item {
        visible: !row.talk?.box
        objectName: row.talk ? "talkDrop-" + row.talk.key : ""
        x: over.hovered ? 0 : -24; width: 24; height: 78
        opacity: over.hovered ? 1 : 0
        Behavior on x { NumberAnimation { duration: Theme.still ? 0 : 300; easing: Curves.ease } }
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 300 } }
        Glyph { x: 5; y: 32; size: 14; name: "close"; color: off.hovered ? Theme.text1 : Theme.text2 }
        HoverHandler { id: off; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: row.pane.forget(row.talk) }
    }
}
