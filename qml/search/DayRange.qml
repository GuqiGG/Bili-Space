import QtQuick
import BiliSpace

// 开始日期 至 结束日期，点开是月历：先点开始那天，再点结束那天，点确认才算
Item {
    id: range
    property real from: 0
    property real to: 0
    signal picked(real from, real to)
    width: 310; height: 34
    readonly property date first: new Date(2009, 5, 26)
    readonly property date today: { const d = new Date(); return new Date(d.getFullYear(), d.getMonth(), d.getDate()) }
    property var begin: null
    property var end: null
    property date month: today
    // month、year：换成选月份、选年份的格子
    property string choosing: ""
    readonly property alias open: box.open
    function write(s) { const d = new Date(s * 1000); return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0") }
    function show() { begin = from ? new Date(from * 1000) : null; end = to ? new Date(new Date(to * 1000).setHours(0, 0, 0, 0)) : null; month = end ?? today; choosing = ""; box.open = true }
    function shut() { box.open = false }
    function tap(day) { if (!begin || end) { begin = day; end = null } else if (day < begin) { end = begin; begin = day } else end = day }
    function step(by) { month = choosing === "month" ? new Date(month.getFullYear() + by, month.getMonth(), 1) : new Date(month.getFullYear(), month.getMonth() + by, 1) }
    function allowed(by) { const to = choosing === "month" ? new Date(month.getFullYear() + by, by > 0 ? 0 : 11, 28) : new Date(month.getFullYear(), month.getMonth() + by, by > 0 ? 1 : 28); return choosing !== "year" && to >= first && to <= today }

    component Slot: Item {
        id: slot
        property string text
        property bool set: false
        width: 140; height: 34
        Plate { anchors.fill: parent; radius: 8; plain: true; color: slot.set ? (Theme.dark ? "#35303a" : "#dff6fd") : Theme.dark ? "#202023" : "#ffffff"; borderWidth: 1; borderColor: hot.hovered || box.open ? "#00aeec" : slot.set ? "transparent" : Theme.dark ? "#36363b" : "#e3e5e7" }
        Label { anchors.centerIn: parent; text: slot.text; px: 14; color: slot.set ? (Theme.dark ? "#ff9fbb" : "#00aeec") : Theme.dark ? "#6b6b74" : "#9499a0" }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: box.open ? range.shut() : range.show() }
    }
    Slot { objectName: "dayFrom"; set: range.from > 0; text: set ? range.write(range.from) : "开始日期" }
    Label { x: 140; width: 30; height: 34; horizontalAlignment: Text.AlignHCenter; text: "至"; px: 14; color: Theme.text2 }
    Slot { objectName: "dayTo"; x: 170; set: range.to > 0; text: set ? range.write(range.to) : "结束日期" }

    PopCard {
        id: box
        y: 42; width: 322; height: 46 + (range.choosing ? 180 : 30 + 6 * 38 + 38)
        corner: 12; plain: true; rise: -4
        color: Theme.dark ? "#202023" : "#ffffff"; outline: Theme.dark ? "#36363b" : "#e3e5e7"; shadeBlur: 30; shadeY: 0; shadeColor: "#1a000000"
        component Word: Label { property bool can: true; signal hit; height: 30; px: 14; color: !can ? Theme.text3 : lit.hovered ? "#00aeec" : Theme.text1; HoverHandler { id: lit; enabled: parent.can; cursorShape: Qt.PointingHandCursor } Tap { enabled: parent.can; onTapped: parent.hit() } }
        Row {
            x: 16; y: 8; spacing: 8
            Word { px: 16; bold: true; text: range.month.getFullYear() + "年"; onHit: range.choosing = range.choosing === "year" ? "" : "year" }
            Word { visible: range.choosing !== "month"; px: 16; bold: true; text: range.month.getMonth() + 1 + "月"; onHit: range.choosing = range.choosing === "month" ? "" : "month" }
        }
        component Arrow: Item {
            id: arrow
            property bool back: false
            readonly property bool can: range.allowed(back ? -1 : 1)
            y: 8; width: 30; height: 30
            Plate { anchors.fill: parent; radius: 8; plain: true; color: over.hovered && arrow.can ? Theme.bone : "transparent" }
            Nib { anchors.centerIn: parent;  rotation: arrow.back ? 180 : 0; color: arrow.can ? Theme.text1 : Theme.text3 }
            HoverHandler { id: over; cursorShape: arrow.can ? Qt.PointingHandCursor : Qt.ArrowCursor }
            Tap { enabled: arrow.can; onTapped: range.step(arrow.back ? -1 : 1) }
        }
        Arrow { objectName: "monthPrev"; x: 322 - 12 - 60 - 16 - 28; back: true }
        Word { x: 322 - 12 - 30 - 8 - 28; y: 8; text: range.choosing === "month" ? "当月" : range.choosing === "year" ? "今年" : "今日"; onHit: { range.month = range.today; range.choosing = "" } }
        Arrow { x: 322 - 12 - 30 }
        Rectangle { y: 45; width: parent.width; height: 1; color: Theme.dark ? "#36363b" : "#e3e5e7" }
        Item {
            visible: !range.choosing
            y: 46; width: parent.width; height: parent.height - 46
            Repeater { model: ["一", "二", "三", "四", "五", "六", "日"]; Label { required property string modelData; required property int index; x: 16 + index * 43.3; y: 10; width: 30; height: 30; horizontalAlignment: Text.AlignHCenter; text: modelData; px: 14; color: Theme.text3 } }
            Repeater {
                model: box.visible ? 42 : 0
                Item {
                    id: cell
                    required property int index
                    // 周一是第一列
                    readonly property int lead: (new Date(range.month.getFullYear(), range.month.getMonth(), 1).getDay() + 6) % 7
                    readonly property date day: new Date(range.month.getFullYear(), range.month.getMonth(), index - lead + 1)
                    readonly property bool mine: day.getMonth() === range.month.getMonth()
                    readonly property bool can: mine && day >= range.first && day <= range.today
                    readonly property bool edge: mine && (range.begin?.getTime() === day.getTime() || range.end?.getTime() === day.getTime())
                    readonly property bool inside: mine && !!range.begin && !!range.end && day > range.begin && day < range.end
                    visible: mine
                    objectName: mine ? "pick-" + day.getDate() : ""
                    x: 16 + index % 7 * 43.3; y: 40 + Math.floor(index / 7) * 37; width: 30; height: 30
                    Rectangle { visible: cell.inside; x: -6.7; width: 43.4; height: 30; color: Theme.dark ? "#15323f" : "#dff6fd" }
                    Plate { anchors.fill: parent; radius: 8; plain: true; color: cell.edge ? "#00aeec" : hot.hovered && cell.can && !cell.inside ? Theme.bone : "transparent"; borderWidth: cell.day.getTime() === range.today.getTime() ? 1 : 0; borderColor: "#00aeec" }
                    Label { anchors.centerIn: parent; text: cell.day.getDate(); px: 14; color: cell.edge ? "white" : !cell.can ? (Theme.dark ? "#55555d" : "#c9ccd0") : cell.inside ? "#00aeec" : Theme.text1 }
                    HoverHandler { id: hot; enabled: cell.can; cursorShape: Qt.PointingHandCursor }
                    Tap { enabled: cell.can; onTapped: range.tap(cell.day) }
                }
            }
            Word { anchors { right: sure.left; rightMargin: 10 } y: parent.height - 35; text: "取消"; onHit: range.shut() }
            Word { id: sure; objectName: "daySure"; anchors { right: parent.right; rightMargin: 16 } y: parent.height - 35; text: "确认"; can: !!range.begin; onHit: { const last = range.end ?? range.begin; range.shut(); range.picked(range.begin.getTime() / 1000, last.getTime() / 1000 + 86399) } }
        }
        Smooth {
            visible: !!range.choosing
            y: 46; width: parent.width; height: parent.height - 46
            contentHeight: grid.height + 32
            Grid {
                id: grid
                x: 16; y: 16; columns: 3; rowSpacing: 8; columnSpacing: 34
                Repeater {
                    model: range.choosing === "month" ? 12 : range.choosing === "year" ? range.today.getFullYear() - 2008 : 0
                    Item {
                        id: option
                        required property int index
                        readonly property bool months: range.choosing === "month"
                        readonly property int value: months ? index : range.today.getFullYear() - index
                        readonly property bool on: months ? value === range.month.getMonth() : value === range.month.getFullYear()
                        readonly property bool can: !months || (new Date(range.month.getFullYear(), value, 1) <= range.today && new Date(range.month.getFullYear(), value + 1, 0) >= range.first)
                        width: 74; height: 30
                        Plate { anchors.fill: parent; radius: 8; plain: true; color: option.on ? "#00aeec" : hot2.hovered && option.can ? (Theme.dark ? "#15323f" : "#dff6fd") : "transparent" }
                        Label { anchors.centerIn: parent; text: option.months ? option.value + 1 + "月" : option.value + "年"; px: 14; color: option.on ? "white" : !option.can ? Theme.text3 : hot2.hovered ? "#00aeec" : Theme.text1 }
                        HoverHandler { id: hot2; cursorShape: option.can ? Qt.PointingHandCursor : Qt.ArrowCursor }
                        Tap { enabled: option.can; onTapped: { range.month = option.months ? new Date(range.month.getFullYear(), option.value, 1) : new Date(option.value, option.value === range.today.getFullYear() ? Math.min(range.month.getMonth(), range.today.getMonth()) : range.month.getMonth(), 1); range.choosing = "" } }
                    }
                }
            }
        }
    }
}
