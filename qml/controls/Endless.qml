import QtQuick

// 一直往下加的格子墙：只画看得见的几行，同一批格子循环用，加多少都不会越来越重。
// cell 里的东西用 parent.at 知道自己是第几个
Item {
    id: wall
    property int count: 0
    property int columns: 4
    property real gap: 20
    property real rowH: 200
    property Component cell
    // 在哪个能滚的区域里
    property Flickable view
    readonly property real cellW: (width - gap * (columns - 1)) / columns
    readonly property int lines: rowH > 1 && columns > 0 ? Math.max(0, Math.ceil((view?.height ?? 0) / rowH)) + 3 : 0
    readonly property int pool: Math.min(count, lines * columns)
    property int first: 0
    function track() { if (view) first = Math.max(0, Math.floor((view.contentY - mapToItem(view.contentItem, 0, 0).y) / rowH) - 1) }
    Connections { target: wall.view; function onContentYChanged() { wall.track() } function onHeightChanged() { wall.track() } }
    onYChanged: track()
    onRowHChanged: track()
    onVisibleChanged: track()
    height: Math.ceil(count / columns) * rowH
    Repeater {
        model: wall.lines * wall.columns
        Loader {
            id: slot
            required property int index
            readonly property int size: wall.lines * wall.columns
            readonly property int at: { const start = wall.first * wall.columns; return start + ((index - start) % size + size) % size }
            active: at < wall.count
            visible: active
            x: at % wall.columns * (wall.cellW + wall.gap); y: Math.floor(at / wall.columns) * wall.rowH; width: wall.cellW
            sourceComponent: wall.cell
        }
    }
}
