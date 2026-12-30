import QtQuick
import BiliSpace
import BiliSpace.Core

// 复制、移动到哪个收藏夹
Modal {
    id: dialog
    property string title
    property var folders: []
    property string at
    property var act: null
    signal say(string text)
    boxWidth: 392; boxHeight: 392
    function ask(heading, action) {
        title = heading; act = action; folders = []; at = ""; open = true
        Account.get("/x/v3/fav/folder/created/list-all", { up_mid: Account.me.mid }, (data, error) => { if (error) { open = false; return say(error) } folders = Array.from(data?.list ?? []) })
    }
    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 14; height: 24; text: dialog.title; px: 16; bold: true; color: Theme.text1 }
    Smooth {
        x: 32; y: 54; width: parent.width - 64; height: 256
        contentHeight: column.height
        Column {
            id: column
            Repeater {
                model: dialog.folders
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool on: dialog.at === String(modelData.id)
                    objectName: "into-" + index
                    width: 328; height: 43
                    Rectangle { y: 12; width: 20; height: 20; radius: 10; antialiasing: true; color: "transparent"; border { width: 1.4; color: row.on ? "#00aeec" : Theme.text3 } Rectangle { visible: row.on; anchors.centerIn: parent; width: 10; height: 10; radius: 5; antialiasing: true; color: "#00aeec" } }
                    Label { x: 32; width: 230; height: 43; elide: Text.ElideRight; text: row.modelData.title; px: 14; color: Theme.text1 }
                    Label { anchors.right: parent.right; height: 43; text: row.modelData.media_count; px: 13; color: Theme.text3 }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: dialog.at = String(row.modelData.id) }
                }
            }
        }
    }
    WebButton { objectName: "intoYes"; anchors.horizontalCenter: parent.horizontalCenter; y: 330; width: 160; height: 40; px: 14; text: "确定"; opacity: dialog.at ? 1 : .5; onClicked: if (dialog.at) { dialog.open = false; dialog.act?.(dialog.at) } }
}
