import QtQuick
import BiliSpace

// 上一页 1 2 3 … 34 下一页
Row {
    id: pager
    property int page: 1
    property int pages: 1
    // 第一页不放「上一页」，最后一页不放「下一页」
    property bool bare: false
    signal turn(int page)
    spacing: 8
    // 最多九格：两头各一格，中间连着的五格，断开的地方是省略号
    readonly property var slots: {
        const all = n => Array.from({ length: n }, (_, i) => i + 1)
        if (pages <= 9) return all(pages)
        if (page <= 5) return all(7).concat([0, pages])
        if (page >= pages - 4) return [1, 0].concat(all(7).map(i => pages - 7 + i))
        return [1, 0, page - 2, page - 1, page, page + 1, page + 2, 0, pages]
    }
    SortChip { objectName: "pagePrev"; visible: !pager.bare || pager.page > 1; width: 100; height: 34; kind: "frame"; text: "上一页"; dim: pager.page <= 1; onClicked: pager.turn(pager.page - 1) }
    Repeater {
        model: pager.slots
        Item {
            id: slot
            required property int modelData
            width: Math.max(34, number.text.length * 9 + 16); height: 34
            Label { visible: !slot.modelData; anchors.centerIn: parent; text: "..."; px: 14 }
            SortChip { id: number; objectName: "page-" + slot.modelData; visible: !!slot.modelData; anchors.fill: parent; implicitWidth: 34; kind: "frame"; on: slot.modelData === pager.page; text: slot.modelData || ""; onClicked: if (!on) pager.turn(slot.modelData) }
        }
    }
    SortChip { objectName: "pageNext"; visible: !pager.bare || pager.page < pager.pages; width: 100; height: 34; kind: "frame"; text: "下一页"; dim: pager.page >= pager.pages; onClicked: pager.turn(pager.page + 1) }
}
