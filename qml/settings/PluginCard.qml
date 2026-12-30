import QtQuick
import BiliSpace
import BiliSpace.Core

// 扩展页里的一个插件：名字、开关、删除、它自己的设置项
Item {
    id: card
    required property var plugin
    property real z1: 1
    signal log
    signal remove
    height: body.height + 26 * z1
    Shade { corner: 18 * card.z1; blur: Theme.liftBlur; offset: Qt.vector2d(0, 3); color: Theme.lift }
    Plate { anchors.fill: parent; radius: 18 * card.z1; color: Theme.card }
    Column {
        id: body
        x: 16 * card.z1; y: 13 * card.z1
        width: parent.width - 2 * x
        spacing: 9 * card.z1
        Item {
            width: parent.width; height: Math.max(words.height, 24 * card.z1)
            Column {
                id: words
                width: parent.width - (Market.updates[card.plugin.id] ? 270 : 170) * card.z1
                spacing: 3 * card.z1
                Label { raw: true; width: parent.width; elide: Text.ElideRight; text: card.plugin.name + (card.plugin.version ? "  " + card.plugin.version : ""); bold: true; px: 13.5 * card.z1 }
                Label { visible: !!text; raw: true; width: parent.width; wrapMode: Text.Wrap; text: card.plugin.description; px: 11.5 * card.z1; line: 17 * card.z1; color: Theme.muted }
                Label { visible: !!text; width: parent.width; wrapMode: Text.Wrap; text: card.plugin.problem; px: 11.5 * card.z1; line: 17 * card.z1; color: "#f0525a" }
            }
            Row {
                anchors { right: parent.right; top: parent.top }
                spacing: 14 * card.z1
                Link { objectName: "pluginUpdate-" + card.plugin.id; visible: !!Market.updates[card.plugin.id]; anchors.verticalCenter: parent.verticalCenter; z1: card.z1; text: Market.busy.includes(card.plugin.id) ? "正在更新…" : "更新到 " + Market.updates[card.plugin.id]; onClicked: Market.install(card.plugin.id) }
                Link { objectName: "pluginLog-" + card.plugin.id; anchors.verticalCenter: parent.verticalCenter; z1: card.z1; text: "日志"; onClicked: card.log() }
                Link { objectName: "pluginRemove-" + card.plugin.id; anchors.verticalCenter: parent.verticalCenter; z1: card.z1; text: "删除"; onClicked: card.remove() }
                Switch { objectName: "pluginOn-" + card.plugin.id; anchors.verticalCenter: parent.verticalCenter; z1: card.z1; name: card.plugin.name; checked: card.plugin.on; onToggled: Plugins.setOn(card.plugin.id, !card.plugin.on) }
            }
        }
        Repeater {
            model: card.plugin.on ? card.plugin.settings : []
            Item {
                id: row
                required property var modelData
                required property int index
                readonly property string mark: "pluginSet-" + card.plugin.id + "-" + modelData.key
                width: body.width; height: Math.max(34 * card.z1, side.height)
                function set(value) { Plugins.setSetting(card.plugin.id, modelData.key, value) }
                Column {
                    id: side
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 230 * card.z1
                    Label { width: parent.width; elide: Text.ElideRight; text: row.modelData.label ?? row.modelData.key; px: 12.5 * card.z1 }
                    Label { visible: !!text; width: parent.width; wrapMode: Text.Wrap; text: row.modelData.hint ?? ""; px: 11 * card.z1; color: Theme.muted }
                }
                Switch { visible: row.modelData.type === "toggle"; objectName: visible ? row.mark : ""; anchors { right: parent.right; verticalCenter: parent.verticalCenter } z1: card.z1; checked: row.modelData.value === true; onToggled: row.set(row.modelData.value !== true) }
                Select { visible: row.modelData.type === "select"; anchors { right: parent.right; verticalCenter: parent.verticalCenter } z1: card.z1; options: visible ? Array.from(row.modelData.options ?? []).map(o => typeof o === "object" && o?.length === 2 ? [o[0], String(o[1])] : o?.value !== undefined ? [o.value, o.label ?? o.value] : [o, String(o)]) : []; value: row.modelData.value; onPicked: value => row.set(value) }
                Item {
                    visible: ["text", "number", "color"].includes(row.modelData.type)
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: 200 * card.z1; height: 30 * card.z1
                    Plate { anchors.fill: parent; radius: 11 * card.z1; color: Theme.field }
                    Rectangle { visible: row.modelData.type === "color"; anchors { right: parent.right; rightMargin: 8 * card.z1; verticalCenter: parent.verticalCenter } width: 16 * card.z1; height: width; radius: width / 2; color: visible && /^#[0-9a-f]{6}$/i.test(line.text) ? line.text : "transparent"; antialiasing: true }
                    TextLine {
                        id: line
                        name: row.mark
                        anchors { fill: parent; leftMargin: 11 * card.z1; rightMargin: 30 * card.z1 }
                        px: 12.5 * card.z1
                        text: String(row.modelData.value ?? "")
                        function send() { if (row.modelData.type === "number") { if (isFinite(Number(text)) && text.trim()) row.set(Number(text)) } else if (row.modelData.type !== "color" || /^#[0-9a-f]{6}$/i.test(text)) row.set(text) }
                        onAccepted: send()
                        onEditingChanged: if (!editing) send()
                    }
                }
            }
        }
    }
}
