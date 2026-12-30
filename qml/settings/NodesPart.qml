import QtQuick
import BiliSpace
import BiliSpace.Core

// 视频线路选了「指定节点」时，下面列出每个节点，勾哪几个就用哪几个
Column {
    id: part
    property var row: ({})
    property real z1: 1
    readonly property bool shown: Prefs["cdn-mode"] === "custom"
    function flash() {}
    visible: shown
    height: shown ? implicitHeight : 0
    spacing: 2 * z1
    Item { width: 1; height: 26 * part.z1; Link { objectName: "act-cdn-fastest"; x: 16 * part.z1; y: 4 * part.z1; z1: part.z1; text: "选最快的 3 个"; onClicked: if (!Nodes.pickFastest()) Nodes.say("先点「测速」"); else Nodes.say("已选最快的节点，重新打开视频后生效") } }
    Repeater {
        model: part.shown ? Nodes.list : []
        Item {
            id: node
            required property var modelData
            width: part.width; height: 40 * part.z1
            Column {
                x: 16 * part.z1; anchors.verticalCenter: parent.verticalCenter
                Label { text: node.modelData.name; px: 13 * part.z1 }
                Label { text: node.modelData.host; px: 10.5 * part.z1; color: Theme.muted }
            }
            Label { anchors { right: tick.left; rightMargin: 14 * part.z1; verticalCenter: parent.verticalCenter } text: node.modelData.ms === -2 ? "" : node.modelData.ms < 0 ? "超时" : node.modelData.ms + " ms"; px: 12 * part.z1; color: node.modelData.ms > 0 && node.modelData.ms < 120 ? Theme.accent : Theme.muted }
            Switch { id: tick; objectName: "node-" + node.modelData.host; anchors { right: parent.right; rightMargin: 16 * part.z1; verticalCenter: parent.verticalCenter } z1: part.z1; name: node.modelData.name; checked: node.modelData.on; onToggled: Nodes.toggle(node.modelData.host) }
        }
    }
    Label { visible: part.shown && !Nodes.list.some(n => n.on); x: 16 * part.z1; text: "一个都没选，会按 B站给的地址放"; px: 11 * part.z1; color: Theme.muted }
}
