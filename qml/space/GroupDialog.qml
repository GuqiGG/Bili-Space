import QtQuick
import BiliSpace
import BiliSpace.Core

// 设置分组：给一个或几个关注的人选分组
Modal {
    id: dialog
    property var groups: []
    property var people: []
    property var chosen: ({})
    property bool busy: false
    signal say(string text)
    signal done
    boxWidth: 360; boxHeight: 150 + Math.min(7, Math.max(1, groups.length)) * 40
    // 只选了一个人时，先勾上现在在的分组
    function ask(all, list) {
        groups = all.filter(g => g.tagid !== 0); people = list; chosen = ({}); busy = false; open = true
        if (list.length !== 1) return
        const who = list[0]
        Account.get("/x/relation/tag/user", { fid: who }, (data, error) => { if (!error && people[0] === who && people.length === 1) { const now = {}; for (const id in data ?? {}) now[id] = true; chosen = now } })
    }
    function fire() {
        if (busy) return
        const ids = Object.keys(chosen).filter(id => chosen[id])
        busy = true
        Account.post("/x/relation/tags/addUsers", { fids: people.join(","), tagids: ids.length ? ids.join(",") : "0" }, (data, error) => { busy = false; say(error || "设置成功"); if (!error) { open = false; done() } })
    }
    Label { x: 28; y: 26; height: 24; text: "设置分组"; px: 16; bold: true; color: Theme.text1 }
    Label { x: 28; y: 52; height: 20; text: dialog.people.length > 1 ? "已选 " + dialog.people.length + " 个人。都不勾就放回默认分组" : "都不勾就放回默认分组"; px: 12; color: Theme.text3 }
    Smooth {
        y: 80; width: parent.width; height: parent.height - 150
        contentHeight: list.height
        Column {
            id: list
            width: parent.width
            Repeater {
                model: dialog.groups
                Item {
                    id: row
                    required property var modelData
                    readonly property bool on: dialog.chosen[modelData.tagid] === true
                    objectName: "pickGroup-" + modelData.tagid
                    width: list.width; height: 40
                    Rectangle { anchors.fill: parent; color: "#1a9499a0"; visible: hot.hovered }
                    CheckMark { x: 28; anchors.verticalCenter: parent.verticalCenter; on: row.on }
                    Label { raw: true; x: 58; height: 40; width: parent.width - 120; elide: Text.ElideRight; text: row.modelData.name; px: 14; color: Theme.text1 }
                    Label { anchors { right: parent.right; rightMargin: 28 } height: 40; text: row.modelData.count; px: 12; color: Theme.text3 }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: dialog.chosen = Object.assign({}, dialog.chosen, { [row.modelData.tagid]: !row.on }) }
                }
            }
            Label { visible: !dialog.groups.length; x: 28; height: 40; text: "还没有分组，先在左边新建一个"; px: 13; color: Theme.text3 }
        }
    }
    Row {
        anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 20 }
        spacing: 12
        PillButton { height: 32; text: "取消"; onClicked: dialog.open = false }
        WebButton { objectName: "groupYes"; width: 100; height: 32; opacity: dialog.busy ? .5 : 1; text: "保存"; onClicked: dialog.fire() }
    }
}
