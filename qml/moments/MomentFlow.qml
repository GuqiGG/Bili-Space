import QtQuick
import BiliSpace
import BiliSpace.Core

// 一串动态的排版。tiled 时一行几张、同一行一样高；不然一条接一条。只有看得见的几条真的画出来，滚走的拆掉、留着高度
Item {
    id: flow
    property var booth
    property bool tiled: false
    property bool bare: false
    property real gap: tiled ? 14 : 12
    property Flickable view
    // 自己在滚动内容里的位置
    property real base: 0
    property var all: []
    property var memos: ({})
    property var bonds: ({})
    readonly property int columns: tiled ? Math.max(1, Math.floor((width + gap) / (300 + gap))) : 1
    readonly property real cell: (width - (columns - 1) * gap) / columns
    readonly property int count: rows.count
    signal settled
    height: 0
    function reset() { rows.clear(); all = []; memos = ({}); height = 0 }
    function add(list) { const have = new Set(all.map(i => i.id_str)), fresh = list.filter(i => i?.id_str && !have.has(i.id_str)), from = all.length; all = all.concat(fresh); for (let i = 0; i < fresh.length; i++) rows.append({ n: from + i }); tidy.restart() }
    function drop(id) { const at = all.findIndex(i => i.id_str === id); if (at < 0) return; for (let i = 0; i < rows.count; i++) if (rows.get(i).n === at) { rows.remove(i); break } tidy.restart() }
    function item(i) { return slots.itemAt(i)?.body ?? null }
    // 第几条在哪
    function spotOf(i) { return slots.itemAt(i)?.y ?? 0 }
    function memo(id) { return memos[id] ?? (memos[id] = {}) }
    // 一行一行往下排
    function arrange() {
        let y = 0
        for (let i = 0; i < slots.count; i += columns) {
            let most = 0
            for (let k = i; k < Math.min(slots.count, i + columns); k++) most = Math.max(most, slots.itemAt(k)?.need ?? 0)
            for (let k = i; k < Math.min(slots.count, i + columns); k++) { const s = slots.itemAt(k); if (s) { s.x = (k - i) * (cell + gap); s.y = y; s.height = most } }
            y += most + gap
        }
        height = Math.max(0, y - gap)
        sweep()
        settled()
    }
    function sweep() {
        if (!view) return
        const from = view.contentY - base - 900, to = view.contentY - base + view.height + 900
        for (let i = 0; i < slots.count; i++) { const s = slots.itemAt(i); if (s) s.near = s.y < to && s.y + s.height > from }
    }
    onColumnsChanged: tidy.restart()
    onCellChanged: tidy.restart()
    onTiledChanged: tidy.restart()
    onBaseChanged: look.restart()
    Connections { target: flow.view; function onContentYChanged() { look.restart() } function onHeightChanged() { look.restart() } }
    // 用计时器攒到一起算：换页时跟着一起没，不会在没了以后还来叫
    Timer { id: tidy; interval: 0; onTriggered: flow.arrange() }
    Timer { id: look; interval: 0; onTriggered: flow.sweep() }
    ListModel { id: rows }
    Repeater {
        id: slots
        model: rows
        Item {
            id: slot
            required property int n
            required property int index
            readonly property var raw: flow.all[n] ?? null
            readonly property Item body: load.item
            property bool near: false
            // 正在写转发、看评论的不拆
            property bool held: false
            property real need: 420
            objectName: "moment-" + index
            width: flow.cell; height: 420
            z: body?.busy ? 1 : 0
            // 卡片：鼠标放上去浮起来一点
            Item {
                anchors.fill: parent
                visible: flow.tiled && load.active
                transform: Translate { y: slot.lift }
                Shade { opacity: slot.raised; corner: 21; blur: 28; offset: Qt.vector2d(0, 10); color: "#24000000" }
                Plate { anchors.fill: parent; radius: 21; color: Theme.dark ? "#202023" : "#fafafa" }
            }
            readonly property bool up: flow.tiled && over.hovered && !body?.busy
            property real raised: up ? 1 : 0
            property real lift: up ? -2 : 0
            Behavior on raised { enabled: !Theme.still; NumberAnimation { duration: 200 } }
            Behavior on lift { enabled: !Theme.still; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            HoverHandler { id: over; enabled: flow.tiled }
            Loader {
                id: load
                width: parent.width
                active: !!slot.raw && (slot.near || slot.held)
                transform: Translate { y: slot.lift }
                sourceComponent: Moment { width: slot.width; raw: slot.raw; desk: flow.booth; tiled: flow.tiled; bare: flow.bare; memo: flow.memo(slot.raw.id_str); bonds: flow.bonds; view: flow.view; deep: flow.base + slot.y; onBusyChanged: slot.held = busy; onNaturalChanged: { slot.need = natural; tidy.restart() } Component.onCompleted: { slot.need = natural; tidy.restart() } }
            }
        }
    }
}
