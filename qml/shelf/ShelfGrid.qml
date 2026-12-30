import QtQuick
import BiliSpace

// 一片卡片。每张一样高，只备屏幕附近那几行，滚动时轮流换内容
Item {
    id: grid
    property var cards: []
    property int columns: 4
    property bool listed: false
    property bool beside: false
    property bool managing: false
    property var chosen: ({})
    property color tone: "#00aeec"
    property real gapY: 48
    property Flickable view
    // 自己在滚动内容里的位置
    property real base: 0
    property string prefix: "card-"
    property var key: card => card.key
    signal open(var card)
    signal owner(var card)
    signal drop(var card)
    signal choose(var card)
    readonly property int across: listed ? 1 : columns
    readonly property real cell: listed ? width : (width - (columns - 1) * 16) / columns
    readonly property real tall: listed ? 100.1 : cell * 9 / 16 + 76
    readonly property real step: tall + gapY
    readonly property int rows: Math.ceil(cards.length / across)
    readonly property real from: view ? view.contentY - base : 0
    readonly property bool near: view ? from + view.height + 400 > 0 && from - 400 < height : true
    readonly property int first: Math.max(0, Math.min(Math.max(0, rows - deep), Math.floor((from - 300) / step))) * across
    readonly property int deep: Math.ceil(((view?.height ?? 800) + 600) / step) + 1
    height: rows ? rows * step - gapY : 0
    Repeater {
        model: grid.near ? Math.min(grid.deep, grid.rows) * grid.across : 0
        ShelfCard {
            id: one
            required property int index
            // 同一个位置滚动时只有滚出去的那几张换内容
            readonly property int pool: grid.deep * grid.across
            readonly property int at: grid.rows <= grid.deep ? index : grid.first + ((index - grid.first) % pool + pool) % pool
            card: grid.cards[at] ?? null
            visible: !!card
            objectName: grid.prefix + at
            x: at % grid.across * (grid.cell + 16); y: Math.floor(at / grid.across) * grid.step
            width: grid.cell; listed: grid.listed; beside: grid.beside; managing: grid.managing; tone: grid.tone
            chosen: !!card && grid.chosen[grid.key(card)] === true
            onOpen: grid.open(card)
            onOwner: grid.owner(card)
            onDrop: grid.drop(card)
            onChoose: grid.choose(card)
        }
    }
}
