import QtQuick
import BiliSpace
import BiliSpace.Core

// 鼠标停在封面上时放一小段预览，右下角显示播到哪了
Item {
    id: glimpse
    property var card
    Timer {
        interval: 200; running: true
        // 搜索结果里没有 cid，先问第一 P 是哪个
        onTriggered: { if (glimpse.card.cid) return glimpse.load(glimpse.card.cid); Account.get("/x/player/pagelist", { bvid: glimpse.card.bvid }, (list, error) => { if (glimpse && list?.length) glimpse.load(list[0].cid) }) }
    }
    function load(cid) {
        Account.get("/x/player/playurl", { bvid: glimpse.card.bvid, cid: cid, qn: 32, fnval: 1, platform: "html5" }, (data, error) => { if (glimpse) clip_.source = data?.durl?.[0]?.url ?? "" })
    }
    Preview { id: clip_; anchors.fill: parent; visible: false; layer.enabled: true; layer.smooth: true }
    ShaderEffect {
        anchors.fill: parent
        opacity: clip_.ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        readonly property var source: clip_
        readonly property real round_: 0
        readonly property real power: 2
        readonly property size size: Qt.size(width, height)
        readonly property vector4d radii: Qt.vector4d(6, 6, 6, 6)
        readonly property size crop: Qt.size(1, 1)
        fragmentShader: "qrc:/qt/qml/BiliSpace/shaders/picture.frag.qsb"
    }
    Label {
        visible: clip_.ready
        anchors { right: parent.right; rightMargin: 8; bottom: parent.bottom; bottomMargin: 9 }
        readonly property int s: clip_.seconds
        text: String(Math.floor(s / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0") + "/" + (glimpse.card?.length ?? "")
        color: "white"
        px: 13
        Shade { z: -1; corner: 6; blur: 8; color: "#66000000" }
    }
}
