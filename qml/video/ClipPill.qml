import QtQuick
import BiliSpace
import BiliSpace.Core

// 播到片头片尾时冒出来一个「跳过」，不点就照常放
Item {
    id: pill
    property VideoView view
    property var clips: []
    property var gone: ({})
    readonly property var now: { const t = view.position; return clips.find(c => t >= c.start && t < Math.min(c.start + 12, c.end - 1) && !gone[c.start]) ?? null }
    property var last: null
    onNowChanged: if (now) last = now
    onClipsChanged: gone = {}
    width: words.implicitWidth + 32; height: 36
    opacity: now ? 1 : 0; visible: opacity > 0
    transform: Translate { y: (1 - pill.opacity) * 8 }
    Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 240; easing: Curves.quick } }
    Shade { corner: 8; blur: 24; offset: Qt.vector2d(0, 8); color: "#59000000" }
    Plate { anchors.fill: parent; radius: 12; color: hot.hovered ? "#eb2c2c31" : "#eb161618" }
    Label { id: words; anchors.centerIn: parent; text: pill.last?.clipType === "CLIP_TYPE_ED" ? "跳过片尾" : "跳过片头"; px: 13; bold: true; color: "#f5f5f7" }
    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
    Tap { onTapped: { const c = pill.now; if (!c) return; pill.gone = Object.assign({}, pill.gone, { [c.start]: true }); pill.view.seek(Math.min(c.end, pill.view.duration - .5)) } }
    objectName: "clipSkip"
}
