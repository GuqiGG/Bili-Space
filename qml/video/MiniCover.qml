import QtQuick
import BiliSpace
import BiliSpace.Core

// 页面往下滚、播放器出了屏幕以后缩在右下角的小窗，盖在画面上面的那层：拖动、改大小、播放暂停、回到上面、关掉
Item {
    id: cover
    property Stage stage
    // 松手时报：离右边、离下边多远，多宽
    signal moved(real right, real bottom)
    signal sized(real width)
    signal back
    signal shut
    readonly property bool hovered: over.hovered
    HoverHandler { id: over }
    MouseArea {
        anchors.fill: parent
        cursorShape: pressed && dragged ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        property point from
        property bool dragged: false
        onPressed: mouse => { from = mapToItem(cover.stage.parent, mouse.x, mouse.y); dragged = false; cover.stage.forceActiveFocus() }
        onPositionChanged: mouse => {
            if (!pressed) return
            const now = mapToItem(cover.stage.parent, mouse.x, mouse.y)
            if (!dragged && Math.abs(now.x - from.x) + Math.abs(now.y - from.y) < 5) return
            dragged = true
            const room = cover.stage.parent
            cover.moved(room.width - cover.stage.x - cover.stage.width - (now.x - from.x), room.height - cover.stage.y - cover.stage.height - (now.y - from.y))
            from = now
        }
        onReleased: if (!dragged) cover.stage.toggle()
        onDoubleClicked: cover.stage.ask("full")
        onWheel: wheel => wheel.accepted = false
    }
    Item {
        anchors.fill: parent
        opacity: cover.hovered || cover.stage.view.paused ? 1 : 0; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 200 } }
        Rectangle { width: parent.width; height: 44; gradient: Gradient { GradientStop { position: 0; color: "#99000000" } GradientStop { position: 1; color: "transparent" } } }
        Label { x: 12; y: 8; width: parent.width - 84; height: 20; elide: Text.ElideRight; raw: true; text: cover.stage.title; px: 12; color: "white" }
        component Dot: Item {
            id: dot
            property string icon
            property string tip
            signal clicked
            width: 26; height: 26
            Rectangle { anchors.fill: parent; radius: 13; antialiasing: true; color: hot.hovered ? "#99000000" : "#59000000"; Behavior on color { ColorAnimation { duration: 150 } } }
            Icon { anchors.centerIn: parent; size: 12; name: dot.icon; color: "white" }
            Hint { text: dot.tip; shown: hot.hovered; under: true; anchors.horizontalCenter: undefined; x: parent.width - width }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: dot.clicked() }
        }
        Dot { objectName: "miniBack"; x: parent.width - 66; y: 7; icon: "up"; tip: "回到播放器"; onClicked: cover.back() }
        Dot { objectName: "miniClose"; x: parent.width - 34; y: 7; icon: "close"; tip: "关闭小窗"; onClicked: cover.shut() }
        Rectangle { anchors.centerIn: parent; width: 44; height: 44; radius: 22; antialiasing: true; color: "#73000000"; Icon { anchors.centerIn: parent; size: 20; name: cover.stage.view.paused ? "playFull" : "pause"; color: "white" } }
    }
    // 左上角拖着改大小
    MouseArea {
        width: 16; height: 16; cursorShape: Qt.SizeFDiagCursor
        property real start: 0
        property real wide: 0
        onPressed: mouse => { start = mapToItem(cover.stage.parent, mouse.x, 0).x; wide = cover.stage.width }
        onPositionChanged: mouse => { if (pressed) cover.sized(wide + start - mapToItem(cover.stage.parent, mouse.x, 0).x) }
    }
}
