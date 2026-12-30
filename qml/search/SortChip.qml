import QtQuick
import BiliSpace

// 排序、筛选那种小方块按钮。kind：tab 没有边框，frame 有边框，main 是主要的那个
Item {
    id: chip
    property string text
    property bool on: false
    property string kind: "tab"
    property real px: 14
    property real round: 8
    property bool dim: false
    // 字淡一点的：官方动态、评论
    property bool quiet: false
    property real tail: 0
    signal clicked
    readonly property alias hovered: hot.hovered
    readonly property bool main: kind === "main" || (kind === "frame" && on)
    readonly property color ink: Theme.dark ? (on || main ? "#ff9fbb" : "#d4d4dc") : main ? "#ffffff" : on || (hot.hovered && kind === "tab") ? "#00aeec" : kind === "frame" && !quiet ? Theme.text1 : Theme.text2
    implicitWidth: Math.max(100, words.implicitWidth + 32 + tail); implicitHeight: 32
    enabled: !dim
    opacity: dim ? .5 : 1
    scale: press.pressed && kind !== "tab" ? .95 : 1
    Behavior on scale { NumberAnimation { duration: Theme.still ? 0 : 200 } }
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Plate {
        anchors.fill: parent; radius: chip.round; plain: true
        color: Theme.dark ? (chip.on || chip.main ? "#35303a" : "#26262b") : chip.main ? (hot.hovered ? "#40c5f1" : "#00aeec") : chip.on ? "#dff6fd" : chip.kind === "frame" ? "#ffffff" : Theme.page
        borderWidth: chip.kind === "tab" ? 0 : 1
        borderColor: Theme.dark ? "#38383f" : chip.main ? "transparent" : "#e3e5e7"
        Behavior on color { ColorAnimation { duration: 200 } }
    }
    Label { id: words; x: (parent.width - chip.tail - implicitWidth) / 2; height: parent.height; text: chip.text; px: chip.px; color: chip.ink; Behavior on color { ColorAnimation { duration: 200 } } }
    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
    Tap { id: press; gesturePolicy: Tap.ReleaseWithinBounds; onTapped: chip.clicked() }
}
