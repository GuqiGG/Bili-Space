import QtQuick
import BiliSpace
import BiliSpace.Core

// 第一次发动态，网页会先给看《哔哩哔哩动态使用规范》，同意了才发
Modal {
    id: dialog
    property var act: null
    property var drop: null
    property bool agreed: false
    signal web(string url)
    function ask(yes, no) { act = yes; drop = no; agreed = false; open = true }
    onClosed: if (!agreed && drop) { const f = drop; drop = null; f() }
    boxWidth: 420; boxHeight: 190
    crossed: false
    Label { x: 28; y: 26; height: 24; text: "哔哩哔哩动态使用规范"; px: 16; bold: true; color: Theme.text1 }
    Label { x: 28; y: 58; width: parent.width - 56; wrapMode: Text.Wrap; text: "发动态前要先同意 B站的动态使用规范。同意一次以后不再问。"; px: 14; line: 22; color: Theme.text2 }
    Label { objectName: "rulesRead"; x: 28; y: 106; height: 20; text: "在浏览器里看全文"; px: 13; color: "#00aeec"; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: dialog.web("https://t.bilibili.com/h5/dynamic/specification") } }
    Row {
        anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 20 }
        spacing: 12
        PillButton { objectName: "rulesNo"; height: 32; text: "取消"; onClicked: dialog.open = false }
        WebButton { objectName: "rulesYes"; width: 110; height: 32; text: "确认并发送"; onClicked: { dialog.agreed = true; dialog.open = false; dialog.act?.() } }
    }
}
