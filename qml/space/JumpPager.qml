import QtQuick
import BiliSpace

// 带「共 18 页 / 689 个，跳至 _ 页」的翻页
Row {
    id: foot
    property int page: 1
    property int pages: 1
    property int total: 0
    signal turn(int page)
    spacing: 44
    height: 34
    Pager { page: foot.page; pages: foot.pages; bare: true; onTurn: n => foot.turn(n) }
    Row {
        spacing: 8
        Label { height: 34; text: "共 " + foot.pages + " 页 / " + foot.total + " 个，跳至"; px: 13; color: Theme.text1 }
        Item {
            width: 50; height: 34
            Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.page; borderWidth: 1; borderColor: line.editing ? "#00aeec" : Theme.dark ? "#38383f" : "#e3e5e7" }
            TextLine { id: line; name: "jumpPage"; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } px: 13; color: Theme.text1; onAccepted: { const n = parseInt(text); text = ""; if (n >= 1 && n <= foot.pages && n !== foot.page) foot.turn(n) } }
        }
        Label { height: 34; text: "页"; px: 13; color: Theme.text1 }
    }
}
