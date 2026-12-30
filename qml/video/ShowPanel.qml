import QtQuick
import BiliSpace
import BiliSpace.Core

// 选集。正片一块（上面能换季），花絮预告一块（上面能换段）。集数多的分页，能换成方块或列表，能倒着排
Item {
    id: panel
    property var page
    property bool extra: false
    readonly property var show: page.show
    readonly property var sections: extra ? Array.from(show?.section ?? []).filter(s => s.episodes?.length) : []
    property int at: 0
    property int part: 0
    property bool back: false
    readonly property var section: extra ? sections[at] ?? null : null
    readonly property var list: Array.from((extra ? section?.episodes : show?.episodes) ?? [])
    readonly property string title: extra ? section?.title ?? "" : show?.positive?.title || "正片"
    readonly property var seasons: extra ? [] : Array.from(show?.seasons ?? [])
    readonly property int now: list.findIndex(e => String(e.id) === page.ep)
    // 每一集都是数字的才排成方块
    readonly property bool countable: !extra && list.length > 1 && list.every(e => /^\d+(\.\d+)?$/.test(e.title))
    property bool rows: false
    readonly property bool grid: countable && !rows
    // 一页从第几个到第几个。B站给了篇名就用，没给就五十个一页
    readonly property var parts: {
        const named = page.arcs[extra ? section?.id : show?.positive?.id] ?? [], got = []
        let next = 0
        for (const t of named) { const m = String(t).match(/^(\d+)(?:-(\d+))?/); if (!m) break; const from = next, to = Math.min(list.length, from + (Number(m[2] ?? m[1]) - Number(m[1]) + 1)); got.push({ title: t, from: from, to: to }); next = to }
        if (got.length > 1 && next >= list.length) return got
        if (list.length <= 50) return []
        const all = []
        for (let i = 0; i < list.length; i += 50) all.push({ title: (i + 1) + "-" + Math.min(list.length, i + 50), from: i, to: Math.min(list.length, i + 50) })
        return all
    }
    readonly property var shown: { const p = parts[part], some = p ? list.slice(p.from, p.to) : list; return back ? some.slice().reverse() : some }
    readonly property real top_: 44 + (chips.visible ? 44 : 0) + (pages.visible ? 34 : 0)
    readonly property real need: grid ? Math.ceil(shown.length / 5) * 65 + 8 : shown.length * 71 + 8
    height: top_ + Math.min(need, 480 - top_)
    // 换了一部、换了一集，翻到正在看的那一页
    function seek() {
        if (extra) { const s = sections.findIndex(x => Array.from(x.episodes).some(e => String(e.id) === page.ep)); if (s >= 0 && s !== at) at = s }
        const p = parts.findIndex(x => now >= x.from && now < x.to)
        if (p >= 0) part = p
        settle.restart()
    }
    onNowChanged: seek()
    onPartsChanged: { if (part >= parts.length) part = 0; seek() }
    onShowChanged: { at = 0; part = 0; back = false; rows = false }
    Timer { id: settle; interval: 0; onTriggered: { const i = panel.shown.findIndex(e => String(e.id) === panel.page.ep); if (i < 0) return; if (panel.grid) cells.positionViewAtIndex(i, GridView.Contain); else lines.positionViewAtIndex(i, ListView.Contain) } }
    Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#29292e" : "#f6f7f8" }
    Row {
        x: 16; height: 44; spacing: 8
        Label { height: 44; text: panel.title; px: 16; bold: true; color: Theme.text1 }
        Label { visible: !panel.extra && panel.list.length > 1 && panel.now >= 0; height: 44; text: "(" + (panel.now + 1) + "/" + panel.list.length + ")"; px: 12; color: Theme.text2 }
    }
    component Knob: Item {
        id: knob
        property string icon
        property string tip
        signal clicked
        width: 24; height: 24; y: 10
        Glyph { anchors.centerIn: parent; size: 20; name: knob.icon; color: over.hovered ? "#00aeec" : Theme.text2 }
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: knob.clicked() }
        Accessible.role: Accessible.Button
        Accessible.name: tip
    }
    Knob { objectName: "showGrid"; visible: panel.countable; x: parent.width - 80; icon: panel.grid ? "rows" : "tiles"; tip: "换成" + (panel.grid ? "列表" : "方块"); onClicked: { panel.rows = !panel.rows; settle.restart() } }
    Knob { objectName: panel.extra ? "bonusBack" : "showBack"; visible: panel.list.length > 1; x: parent.width - 40; icon: "lines"; tip: panel.back ? "正着排" : "倒着排"; onClicked: panel.back = !panel.back }
    // 一排能左右滚的标签
    component Strip: Flickable {
        id: strip
        clip: true; interactive: false; boundsBehavior: Flickable.StopAtBounds
        contentWidth: inside.width; contentHeight: height
        default property alias kids: inside.data
        property alias gap: inside.spacing
        function reveal(item) { if (!item) return; if (item.x < contentX) contentX = item.x; else if (item.x + item.width > contentX + width) contentX = item.x + item.width - width }
        Behavior on contentX { enabled: !Theme.still; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; enabled: strip.contentWidth > strip.width; onWheel: event => strip.contentX = Math.max(0, Math.min(strip.contentWidth - strip.width, strip.contentX - event.angleDelta.y)) }
        Row { id: inside }
    }
    Strip {
        id: chips
        visible: panel.extra ? panel.sections.length > 1 : panel.seasons.length > 1
        x: 16; y: 46; width: parent.width - 32; height: 34; gap: 2
        Repeater {
            model: panel.extra ? panel.sections : panel.seasons
            Item {
                id: chip
                required property var modelData
                required property int index
                readonly property bool on: panel.extra ? index === panel.at : String(modelData.season_id) === panel.page.ss
                objectName: (panel.extra ? "bonus-" : "season-") + index
                width: said.implicitWidth + 24; height: 34
                Plate { anchors.fill: parent; radius: 6; plain: true; color: chip.on ? "#1f00aeec" : lit.hovered ? Theme.dark ? "#36363b" : "#e3e5e7" : "transparent" }
                Label { id: said; x: 12; height: 34; text: panel.extra ? chip.modelData.title : chip.modelData.season_title; px: 14; bold: true; color: chip.on ? "#00aeec" : Theme.text2 }
                HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { if (panel.extra) { panel.at = chip.index; panel.part = 0 } else if (!chip.on) panel.page.go({ ss: String(chip.modelData.season_id), title: chip.modelData.season_title, cover: chip.modelData.cover }) } }
                onOnChanged: if (on) chips.reveal(chip)
            }
        }
    }
    Strip {
        id: pages
        visible: panel.parts.length > 1
        x: 16; y: chips.visible ? 88 : 44; width: parent.width - 32; height: 34; gap: 16
        Repeater {
            model: panel.parts
            Label {
                id: leaf
                required property var modelData
                required property int index
                objectName: (panel.extra ? "bonusPart-" : "showPart-") + index
                y: 2; height: 31; text: modelData.title; px: 12; bold: true
                color: index === panel.part || leafOn.hovered ? Theme.text1 : Theme.text3
                HoverHandler { id: leafOn; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { panel.part = leaf.index; cells.contentY = 0; lines.contentY = 0 } }
            }
        }
    }
    component Badge: Item {
        property var of
        readonly property string says: of?.badge ? of.badge_info?.text || of.badge : ""
        visible: !!says
        width: worn.implicitWidth + 8; height: 19
        Plate { anchors.fill: parent; radius: 6; plain: true; topLeft: 0; bottomRight: 0; bottomLeft: 4; color: (Theme.dark ? parent.of?.badge_info?.bg_color_night : "") || parent.of?.badge_info?.bg_color || "#fb7299" }
        Label { id: worn; anchors.centerIn: parent; text: parent.says; px: 12; color: "white" }
    }
    GridView {
        id: cells
        visible: panel.grid
        x: 16; y: panel.top_ + 6; width: 335; height: panel.height - panel.top_ - 6
        clip: true; interactive: false; boundsBehavior: Flickable.StopAtBounds
        cellWidth: 67; cellHeight: 65
        model: panel.grid ? panel.shown : []
        Wheel { view: cells }
        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool on: String(modelData.id) === panel.page.ep
            objectName: "ep-" + modelData.title
            width: 67; height: 65
            Plate { width: 56; height: 56; radius: 6; plain: true; color: cell.on ? "#00aeec" : over.hovered ? Theme.dark ? "#202023" : "#e3e5e7" : Theme.dark ? "#161618" : "#ffffff" }
            Label { y: 0; width: 56; height: 56; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; raw: true; text: cell.modelData.title; px: 16; bold: true; color: cell.on ? "white" : over.hovered ? "#00aeec" : Theme.text1 }
            Badge { x: 56 - width; of: cell.modelData }
            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: if (!cell.on) panel.page.turnTo({ ep: String(cell.modelData.id) }) }
        }
    }
    ListView {
        id: lines
        visible: !panel.grid
        x: 16; y: panel.top_ + 6; width: parent.width - 26; height: panel.height - panel.top_ - 6
        clip: true; interactive: false; boundsBehavior: Flickable.StopAtBounds
        model: panel.grid ? [] : panel.shown
        Wheel { view: lines }
        delegate: Item {
            id: line
            required property var modelData
            required property int index
            readonly property bool on: String(modelData.id) === panel.page.ep
            readonly property string head: /^\d+(\.\d+)?$/.test(modelData.title) ? "第" + modelData.title + "话" : modelData.title
            objectName: (panel.extra ? "bonusEp-" : "epLine-") + index
            width: lines.width; height: 71
            Picture { width: 106; height: 60; radius: 4; plain: true; address: line.modelData.cover ?? "" }
            Badge { x: 106 - width; of: line.modelData }
            Label { x: 116; y: line.modelData.long_title ? 9 : 21; width: parent.width - 124; height: 18; elide: Text.ElideRight; text: line.head; px: 14; bold: true; color: line.on || at_.hovered ? "#00aeec" : Theme.text1 }
            Label { visible: !!line.modelData.long_title; x: 116; y: 32; width: parent.width - 124; height: 18; elide: Text.ElideRight; text: line.modelData.long_title ?? ""; px: 14; bold: true; color: line.on || at_.hovered ? "#00aeec" : Theme.text1 }
            HoverHandler { id: at_; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: if (!line.on) panel.page.turnTo({ ep: String(line.modelData.id) }) }
        }
    }
}
