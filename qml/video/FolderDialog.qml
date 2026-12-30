import QtQuick
import BiliSpace
import BiliSpace.Core

// 添加到收藏夹：先勾，点确定一起提交
Modal {
    id: dialog
    property string aid
    // 收的是什么：2 普通视频，24 番剧的一集
    property int kind: 2
    property var folders: []
    property bool making: false
    readonly property var added: folders.filter(f => f.on && !f.was).map(f => f.id)
    readonly property var dropped: folders.filter(f => !f.on && f.was).map(f => f.id)
    signal say(string text)
    signal changed(bool on)
    boxWidth: 392; boxHeight: 398
    function ask(id, what) {
        aid = id; kind = what ?? 2
        folders = []
        making = false
        open = true
        Account.get("/x/v3/fav/folder/created/list-all", { up_mid: Account.me.mid, type: kind, rid: id }, (data, error) => {
            if (id !== dialog.aid) return
            if (error) { dialog.open = false; dialog.say(error); return }
            dialog.folders = (data?.list ?? []).map(f => ({ id: f.id, title: f.title, count: f.media_count, first: !(f.attr & 2), was: f.fav_state === 1, on: f.fav_state === 1 }))
        })
    }
    function save() {
        const on = folders.some(f => f.on), more = added.length > 0
        Account.post("/x/v3/fav/resource/deal", { rid: aid, type: kind, add_media_ids: added.join(","), del_media_ids: dropped.join(",") }, (data, error) => {
            if (error) { dialog.say(error); return }
            dialog.open = false
            dialog.changed(on)
            if (more) dialog.say("已保存至收藏夹")
        })
    }
    function make() {
        const title = name.text.trim()
        if (!title) { say("请填写收藏夹名称"); return }
        Account.post("/x/v3/fav/folder/add", { title: title, intro: "", privacy: 0, cover: "" }, (data, error) => {
            if (error) { dialog.say(error); return }
            dialog.folders = dialog.folders.concat([{ id: data.id, title: title, count: 0, first: false, was: false, on: true }])
            dialog.making = false
            name.text = ""
        })
    }
    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 12; height: 22; text: "添加到收藏夹"; px: 16; bold: true; color: Theme.text1 }
    Smooth {
        x: 32; y: 54; width: parent.width - 64; height: 200
        contentHeight: column.height
        Column {
            id: column
            Repeater {
                model: dialog.folders
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    objectName: "keep-" + index
                    width: 328; height: 43
                    Rectangle { y: 12; width: 20; height: 20; radius: 4; antialiasing: true; color: row.modelData.on ? "#00aeec" : "transparent"; border { width: row.modelData.on ? 0 : 1.4; color: Theme.text3 } Icon { visible: row.modelData.on; anchors.centerIn: parent; size: 18; name: "check"; color: "white" } }
                    Label { x: 39; width: 200; height: 43; text: row.modelData.title; px: 14; bold: true; elide: Text.ElideRight; color: Theme.text1 }
                    Label { anchors.right: parent.right; height: 43; text: row.modelData.first ? row.modelData.count : row.modelData.count + "/1000"; px: 12; color: Theme.text2 }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: dialog.folders = dialog.folders.map((f, i) => i === row.index ? Object.assign({}, f, { on: !f.on }) : f) }
                }
            }
        }
        Label { visible: !dialog.folders.length; anchors.centerIn: parent; text: "加载中..."; px: 13; color: Theme.text3 }
    }
    Item {
        x: 32; y: 264; width: parent.width - 64; height: 34
        Rectangle { anchors.fill: parent; radius: 3; color: "transparent"; antialiasing: true; border { width: 1; color: dialog.making ? "#00aeec" : Theme.text3 } }
        Item {
            visible: !dialog.making
            objectName: "newFolder"
            anchors.fill: parent
            Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; size: 18; name: "plus"; color: Theme.text2 }
            Label { x: 33; height: parent.height; text: "新建收藏夹"; px: 12; bold: true; color: Theme.text2 }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: { dialog.making = true; name.forceActiveFocus() } }
        }
        TextLine { id: name; name: "folderName"; visible: dialog.making; x: 10; width: parent.width - 74; height: 30; anchors.verticalCenter: parent.verticalCenter; px: 12; maximumLength: 20; color: Theme.text1; hintColor: Theme.text3; hint: "最多可输入20个字"; onAccepted: dialog.make(); onEscaped: dialog.making = false }
        WebButton { visible: dialog.making; anchors.right: parent.right; width: 54; height: parent.height; round: 3; px: 12; text: "新建"; onClicked: dialog.make() }
    }
    Rectangle { x: 32; y: 325; width: parent.width - 64; height: .8; color: Theme.edge }
    WebButton { objectName: "folderSave"; anchors.horizontalCenter: parent.horizontalCenter; y: 343; width: 150; height: 37; text: "确定"; on: dialog.added.length + dialog.dropped.length > 0; onClicked: dialog.save() }
}
