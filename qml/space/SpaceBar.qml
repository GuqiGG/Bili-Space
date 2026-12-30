import QtQuick
import BiliSpace
import BiliSpace.Core

// 标签栏：滚下去以后粘在最上面
Rectangle {
    id: bar
    property var desk
    readonly property bool big: width >= 1340
    height: 64
    color: Theme.page
    // 空白处点了不漏给下面的内容
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = false }
    Rectangle { y: 64; width: parent.width; height: 1; color: Theme.dark ? "#29292e" : "#f1f2f3" }
    readonly property bool tight: names.width + 180 + figures.width > desk.inner
    Row {
        id: names
        x: bar.desk.pad; spacing: bar.big ? 30 : 20
        Repeater {
            id: links
            model: bar.desk.tabs
            Item {
                id: link
                required property var modelData
                readonly property bool on: bar.desk.tab === modelData[1]
                objectName: "tab-" + modelData[1]
                width: words.x + words.implicitWidth + (many.visible ? 4 + many.implicitWidth : 0); height: 64
                Icon { y: 22; size: 20; name: link.modelData[2]; color: link.modelData[3] }
                Label { id: words; x: 24; height: 64; text: link.modelData[0]; px: bar.big ? 16 : 14; bold: true; color: link.on || hot.hovered ? "#00aeec" : Theme.text1; Behavior on color { ColorAnimation { duration: 300 } } }
                Label { id: many; visible: link.modelData[4] > 0; x: words.x + words.implicitWidth + 4; height: 64; text: link.modelData[4]; px: 12; color: link.on || hot.hovered ? "#00aeec" : Theme.text2 }
                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: if (!link.on || Object.keys(bar.desk.what).length > 2) bar.desk.visit(link.modelData[1]) }
            }
        }
    }
    Rectangle {
        readonly property Item to: { names.width; const at = bar.desk.tabs.findIndex(t => t[1] === bar.desk.tab); return at < 0 ? null : links.itemAt(at) }
        visible: !!to
        x: names.x + (to?.x ?? 0); y: 61; width: to?.width ?? 0; height: 3; radius: 1.5; antialiasing: true; color: "#00aeec"
        Behavior on x { enabled: !Theme.still && bar.desk.visible; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: !Theme.still && bar.desk.visible; NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
    }
    Item {
        visible: !bar.tight
        x: names.x + names.width + 30; y: 17; width: 150; height: 30
        Plate { anchors.fill: parent; radius: 6; plain: true; color: "transparent"; borderWidth: 1; borderColor: word.editing || over.hovered ? "#00aeec" : Theme.dark ? "#303034" : "#e3e5e7" }
        TextLine { id: word; name: "spaceWord"; anchors { fill: parent; leftMargin: 10; rightMargin: 28 } px: 12; hint: "搜索视频、动态"; hintColor: Theme.text3; color: Theme.text1; onAccepted: find.fire() }
        Icon { id: find; x: 127; y: 7; size: 16; name: "search"; color: Theme.dark ? "#6b6b74" : "#9499a0"; function fire() { const w = word.text.trim(); if (w) bar.desk.visit("search", { word: w }) } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: find.fire() } }
        HoverHandler { id: over }
        Connections { target: bar.desk; function onWhatChanged() { word.text = bar.desk.what.word ?? "" } }
    }
    Row {
        id: figures
        x: bar.width - bar.desk.pad - width; y: 12; spacing: 16
        Repeater {
            model: [["关注数", bar.desk.fame.following, "follow"], ["粉丝数", bar.desk.fame.follower, "fans"], ["获赞数", bar.desk.stats.likes, ""], ["播放数", bar.desk.stats.archive?.view, ""]].filter(f => f[1] !== undefined)
            Item {
                id: figure
                required property var modelData
                readonly property bool on: bar.desk.tab === modelData[2]
                readonly property bool lit: on || (hot.hovered && !!modelData[2])
                objectName: "figure-" + modelData[2]
                width: Math.max(52, number.implicitWidth); height: 40
                Label { width: parent.width; height: 18; horizontalAlignment: Text.AlignHCenter; text: figure.modelData[0]; px: 13; color: figure.lit ? "#00aeec" : Theme.text2 }
                Label { id: number; y: 20; height: 20; x: (parent.width - implicitWidth) / 2; text: bar.desk.cut(figure.modelData[1]); px: 14; bold: true; color: figure.lit ? "#00aeec" : Theme.text1 }
                HoverHandler { id: hot; cursorShape: figure.modelData[2] ? Qt.PointingHandCursor : Qt.ArrowCursor }
                Tap { enabled: !!figure.modelData[2]; onTapped: if (!figure.on) bar.desk.visit(figure.modelData[2]) }
            }
        }
    }
}
