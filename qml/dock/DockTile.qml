import QtQuick
import BiliSpace

// 视频坞里的一个视频。位置、大小、透明度由 DockBar 每帧算好
Item {
    id: tile
    required property int index
    required property int no
    required property string title
    required property string cover
    required property bool active
    required property bool leaving
    property real s: 1
    property real spot: -1
    property real spotV: 0
    property real grow: .5
    property real growV: 0
    property real alpha: 0
    property real hover: 0
    // 关闭标记变红：指着它，或者按住了 Alt
    property bool hot: false
    width: 44 * s; height: width
    Item {
        anchors.fill: parent
        scale: tile.grow
        opacity: Math.max(0, Math.min(1, tile.alpha))
        Shade { corner: 12 * tile.s; blur: (tile.active ? 14 : 8) * tile.s; offset: Qt.vector2d(0, 3 * tile.s); color: tile.active ? "#80000000" : "#48000000" }
        Rectangle { anchors.fill: parent; radius: 12 * tile.s; color: Theme.dark ? "#323238" : "#e8e8ec"; Icon { visible: !art.ready; anchors.centerIn: parent; size: 20 * tile.s; name: "playFull"; color: Theme.dark ? "#96ebebf0" : "#8c28282e" } }
        Picture { id: art; anchors.fill: parent; address: tile.cover; radius: 12 * tile.s; plain: true; fade: 160 }
    }
    // 压在右上角的关闭
    Rectangle {
        readonly property real r: 10 * tile.s * (.75 + .25 * tile.hover)
        readonly property real half: 22 * tile.s * tile.grow
        visible: tile.hover > .01
        opacity: tile.hover
        x: 22 * tile.s + half - r * .3 - r; y: 22 * tile.s - half + r * .3 - r
        width: r * 2; height: r * 2; radius: r
        color: tile.hot ? "#e84854" : Theme.dark ? "#3e3e44" : "white"
        Shade { z: -1; corner: parent.r; blur: 8 * tile.s; offset: Qt.vector2d(0, 2 * tile.s); color: "#60000000" }
        Icon { anchors.centerIn: parent; size: parent.r * 1.15; name: "close"; color: tile.hot ? "white" : Theme.dark ? "#f0f0f4" : "#28282e" }
    }
}
