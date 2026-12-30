import QtQuick
import QtQuick.Window
import BiliSpace
import BiliSpace.Core

// 视频坞放在哪儿、什么时候出来。规则照旧版：
// 平时在窗口右边外面竖着一条；右边放不下就贴在窗口里的右边；最大化时横在窗口底边。
// 平时藏着，鼠标到它附近（最大化时是窗口最下边）才出来，刚加了新视频露一秒半；全屏、网页全屏时不出来
Item {
    id: dock
    required property var main
    property var list: []
    property bool filming: false
    property bool off: false
    signal home
    signal pick(int no)
    signal drop(int no)

    // 测试用：指定放哪儿、鼠标算在哪儿
    property string force
    property var pointer: null

    readonly property rect area: { const watch = [main.x, main.y, main.width, main.height, Shell.zoom]; return Shell.area() }
    readonly property real s: Math.max(.85, Math.min(1.3, main.height * Shell.zoom / 860)) / Shell.zoom
    readonly property bool island: force ? force === "island" : main.maximized
    readonly property bool outside: force ? force === "outside" : !island && main.x + main.width + (12 + 60 + 26) * s <= area.x + area.width
    // 坞的中心，按主窗口里的坐标
    readonly property real middle: force ? height / 2 : (Math.max(main.y, area.y) + Math.min(main.y + main.height, area.y + area.height)) / 2 - main.y
    readonly property rect spot: island ? Qt.rect((width - bar.width) / 2, height - 14 * s - bar.height, bar.width, bar.height)
        : Qt.rect(outside ? width + 12 * s : width - 12 * s - bar.width, middle - bar.height / 2, bar.width, bar.height)
    // 别的测试里不要它冒出来，挡着要点的东西
    readonly property bool idle: off || App.testing && !force || !list.length && !bar.count

    property double until: 0
    onListChanged: { if (bar.sync(list) && !off) { until = Date.now() + 1500; near.look() } }
    onOffChanged: if (off) { until = 0; bar.wanted = false; bar.vanish() } else near.look()

    Timer {
        id: near
        interval: 120; repeat: true; triggeredOnStart: true
        running: !dock.idle
        onTriggered: look()
        function look() {
            if (dock.idle) { bar.wanted = false; return }
            if (bar.inside || bar.holding || Date.now() < dock.until) { bar.wanted = dock.list.length > 0; return }
            const at = dock.pointer ?? dock.mapFromGlobal(Shell.cursor()), r = dock.spot, m = 56 / Shell.zoom
            const by = at.x >= r.x - m && at.x < r.x + r.width + m && at.y >= r.y - m && at.y < r.y + r.height + m
            const low = dock.island && at.x >= 0 && at.x < dock.width && at.y >= dock.height - m && at.y <= dock.height + m / 4
            bar.wanted = dock.list.length > 0 && (by || low)
        }
    }

    DockBar {
        id: bar
        parent: dock.outside ? shelf : dock
        x: dock.outside ? 12 * s : dock.spot.x
        y: dock.outside ? (shelf.height - height) / 2 : dock.spot.y
        s: dock.s
        island: dock.island
        filming: dock.filming
        onHome: dock.home()
        onPick: no => dock.pick(no)
        onDrop: no => dock.drop(no)
    }
    DockTitle {
        s: dock.s
        text: bar.tipText
        visible: !dock.outside && opacity > .01 && bar.shown > .5
        opacity: bar.fold < .5 ? bar.tip : 0
        readonly property real slide: (1 - bar.tip) * 6 * s
        x: dock.island ? Math.max(2, Math.min(dock.width - width - 2, bar.x + bar.tipAt - width / 2)) : bar.x - 12 * s - width + slide
        y: dock.island ? bar.y - height - 10 * s + slide : bar.y + bar.tipAt - height / 2
    }

    readonly property int kind: Qt.FramelessWindowHint | Qt.NoDropShadowWindowHint | Qt.WindowDoesNotAcceptFocus | (App.testing ? Qt.WindowStaysOnBottomHint : 0)
    // 窗口外面的那条。左边只留到主窗口的边，不挡着拖窗口
    Window {
        id: out
        objectName: "dock"
        transientParent: dock.main
        flags: Qt.Tool | dock.kind
        color: "transparent"
        // 只在藏着的时候变短，露着时变大小会晃
        property int slots: 2
        readonly property int need: bar.count + 1
        onNeedChanged: if (need > slots) slots = need
        onVisibleChanged: if (!visible) slots = Math.max(2, need)
        visible: dock.outside && !dock.idle && bar.shown > .01
        width: Math.ceil((12 + 60 + 26) * dock.s)
        height: Math.ceil((8 + 52 * slots + 60) * dock.s)
        x: dock.main.x + dock.main.width
        y: Math.round(dock.main.y + dock.middle - height / 2)
        Item { id: shelf; anchors.fill: parent }
    }
    Window {
        transientParent: dock.main
        flags: Qt.ToolTip | Qt.WindowTransparentForInput | dock.kind
        color: "transparent"
        visible: out.visible && bar.tip > .01 && !!bar.tipText
        width: Math.ceil(name.width + 40 * dock.s); height: Math.ceil(74 * dock.s)
        x: Math.round(out.x + (12 + 60 + 12) * dock.s - 20 * dock.s)
        y: Math.round(out.y + bar.y + bar.tipAt - height / 2)
        DockTitle { id: name; s: dock.s; text: bar.tipText; opacity: bar.tip; x: 20 * s - (1 - bar.tip) * 6 * s; y: 20 * s }
    }
    // 测试用：把窗口外面那条存成图
    function photo(file) { shelf.grabToImage(got => got.saveToFile(file)); return true }
    function state() { return Object.assign(bar.state(), { dock: true, off: off, wanted: bar.wanted, outside: outside, island: island, x: bar.x, y: bar.y, window: out.visible, windowWidth: out.width, windowHeight: out.height }) }
}
