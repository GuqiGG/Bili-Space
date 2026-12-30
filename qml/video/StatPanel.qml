import QtQuick
import BiliSpace

// 视频统计信息，在画面左上角
Item {
    id: panel
    property VideoView view
    property bool open: false
    readonly property var facts: view?.facts ?? ({})
    readonly property var list: [
        ["Mime Type", facts["video-codec"] ?? ""], ["Player Type", "libmpv"],
        ["Resolution", facts.width ? facts.width + " x " + facts.height : ""], ["FPS", facts["container-fps"] ? Math.round(facts["container-fps"] * 1000) / 1000 : ""],
        ["Decoder", facts["hwdec-current"] === "no" || !facts["hwdec-current"] ? "CPU" : facts["hwdec-current"]],
        ["Dropped Frames", (facts["frame-drop-count"] ?? 0) + (facts["decoder-frame-drop-count"] ?? 0)]].concat(boost ? [["超分", boost.super || "未开启"], ["补帧", boost.fill || "未开启"], ["实际显示", boost.rate ? Math.round(boost.rate) + " 帧/秒 · 屏幕 " + Math.round(boost.refresh) + " Hz" : ""], ["显卡", boost.gpu]] : [])
    readonly property var boost: facts.enhance
    visible: open
    x: 10; y: 10; width: boost ? 600 : 342; height: 30 + list.length * 18
    Plate { anchors.fill: parent; radius: 4; plain: true; color: "#e6212121" }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    Item { objectName: "statClose"; x: parent.width - 28; y: 8; width: 20; height: 20; Icon { anchors.centerIn: parent; size: 12; name: "close"; color: "white" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: panel.open = false } }
    Column {
        x: 26; y: 15
        Repeater {
            model: panel.list
            Item {
                id: row
                required property var modelData
                width: panel.width - 52; height: 18
                Label { width: 104; height: 18; text: row.modelData[0] + ":"; px: 12; bold: true; color: "white" }
                Label { x: 104; width: parent.width - 110; height: 18; elide: Text.ElideRight; text: row.modelData[1]; px: 12; color: "#999999" }
            }
        }
    }
}
