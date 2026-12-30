import QtQuick
import BiliSpace
import BiliSpace.Core

// 悬浮设置面板：每一页设置一块能拖的小窗。左键开关或换下一个，右键展开，拖标题移动，右键标题折叠，Esc 关掉。
// 位置和折叠记在本机。内容直接来自设置那张表，不会和设置里对不上
FocusScope {
    id: float
    property bool open: false
    signal classic
    signal closed
    property var spots: ({})
    readonly property var pages: App.pages.filter(p => p.id !== "developer" || Prefs.devMode).map(p => ({ id: p.id, title: p.title, rows: [].concat(p.rows ?? [], ...(p.groups ?? []).map(g => g.rows ?? [])).filter(r => r.key && ["toggle", "select", "range"].includes(r.type) && !r.disabled) })).filter(p => p.rows.length)
    anchors.fill: parent
    visible: opacity > 0
    enabled: open
    opacity: open ? 1 : 0
    Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: float.open ? 200 : 240; easing.type: Easing.OutQuad } }
    function show() { try { spots = JSON.parse(Prefs.panelSpots || "{}") } catch (e) { spots = {} } open = true; forceActiveFocus() }
    function hide() { open = false; closed() }
    function keep(id, what) { spots = Object.assign({}, spots, { [id]: Object.assign({}, spots[id], what) }); Prefs.panelSpots = JSON.stringify(spots) }
    Keys.onEscapePressed: hide()
    readonly property string mono: "Consolas"

    Rectangle { anchors.fill: parent; color: "#2e06060a" }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onClicked: float.hide(); onWheel: wheel => wheel.accepted = true }
    Repeater {
        model: float.visible ? float.pages : []
        Item {
            id: panel
            required property var modelData
            required property int index
            readonly property var saved: float.spots[modelData.id] ?? {}
            property bool folded: saved.folded ?? false
            objectName: "float-" + modelData.id
            x: saved.x ?? 18 + index % 6 * 206
            y: saved.y ?? 76 + Math.floor(index / 6) * 330
            width: 190; height: 26 + (folded ? 0 : body.height)
            property real come: Theme.still ? 1 : 0
            NumberAnimation on come { running: !Theme.still; from: 0; to: 1; duration: 340 + panel.index * 35; easing { type: Easing.BezierSpline; bezierCurve: [.32, 1.3, .5, 1, 1, 1] } }
            scale: .94 + .06 * come
            transform: Translate { y: (1 - panel.come) * -14 }
            Shade { corner: 6; blur: 30; offset: Qt.vector2d(0, 10); color: "#73000000" }
            Rectangle { anchors.fill: parent; radius: 6; color: "#f0101016" }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
            Rectangle {
                width: parent.width; height: 26; color: Theme.accent; topLeftRadius: 6; topRightRadius: 6; bottomLeftRadius: panel.folded ? 6 : 0; bottomRightRadius: bottomLeftRadius
                Label { x: 10; height: 26; text: panel.modelData.title; px: 12; bold: true; color: "white" }
                Label { anchors { right: parent.right; rightMargin: 10 } height: 26; text: panel.modelData.rows.length; px: 11; color: "#bfffffff" }
                MouseArea {
                    objectName: "floatTitle-" + panel.modelData.id
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property point from
                    onPressed: m => { from = Qt.point(m.x, m.y); panel.z = ++float.upmost }
                    onPositionChanged: m => { if (pressedButtons & Qt.LeftButton) { panel.x = Math.max(0, Math.min(float.width - 60, panel.x + m.x - from.x)); panel.y = Math.max(0, Math.min(float.height - 28, panel.y + m.y - from.y)) } }
                    onReleased: m => { if (m.button === Qt.RightButton) { panel.folded = !panel.folded; float.keep(panel.modelData.id, { folded: panel.folded }) } else float.keep(panel.modelData.id, { x: Math.round(panel.x), y: Math.round(panel.y) }) }
                }
            }
            Flickable {
                id: body
                y: 26; width: parent.width; height: Math.min(contentHeight, float.height * .6, 520)
                visible: !panel.folded
                contentHeight: list.height; clip: true; boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: list
                    width: parent.width
                    Repeater {
                        model: panel.modelData.rows
                        Column {
                            id: mod
                            required property var modelData
                            readonly property var value: Prefs[modelData.key]
                            readonly property bool on: modelData.type === "toggle" && value === true
                            property bool wide: false
                            readonly property string word: modelData.type === "select" ? modelData.options.find(o => String(o[0]) === String(value))?.[1] ?? "" : modelData.type === "range" ? Math.round(value) + (modelData.unit ?? "") : ""
                            width: list.width
                            function press() {
                                if (modelData.type === "toggle") float.set(modelData, !value)
                                else if (modelData.type === "select") { const all = modelData.options, i = all.findIndex(o => String(o[0]) === String(value)); float.set(modelData, all[(i + 1) % all.length][0]) }
                                else wide = !wide
                            }
                            Rectangle {
                                objectName: "mod-" + mod.modelData.key
                                width: parent.width; height: 24
                                color: hot.hovered ? "#0fffffff" : "transparent"
                                Rectangle { visible: mod.on; y: 4; width: 2; height: 16; color: Theme.accent }
                                Label { x: 10; height: 24; width: parent.width - 26 - state.width; elide: Text.ElideRight; text: mod.modelData.label; px: 12; color: mod.on ? Theme.accent : "#e8e8ee" }
                                Label { id: state; anchors { right: parent.right; rightMargin: 10 } height: 24; width: Math.min(84, implicitWidth); elide: Text.ElideRight; text: mod.word; px: 11; color: "#9a9aa6" }
                                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                                MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; onClicked: m => { if (m.button === Qt.RightButton) mod.wide = !mod.wide; else mod.press() } }
                            }
                            Rectangle {
                                visible: mod.wide
                                width: parent.width; height: detail.height + 12
                                color: "#08ffffff"
                                Rectangle { width: 2; height: parent.height; color: "#14ffffff" }
                                Column {
                                    id: detail
                                    x: 14; y: 4; width: parent.width - 24; spacing: 6
                                    Label { width: parent.width; wrapMode: Text.Wrap; line: 15; text: mod.modelData.hint || (mod.modelData.type === "toggle" ? "左键切换开关" : ""); visible: !!text; px: 11; color: "#a6a6b2" }
                                    Flow {
                                        width: parent.width; spacing: 4
                                        visible: mod.modelData.type === "select"
                                        Repeater {
                                            model: mod.modelData.type === "select" ? mod.modelData.options : []
                                            Rectangle {
                                                id: option
                                                required property var modelData
                                                readonly property bool on: String(modelData[0]) === String(mod.value)
                                                width: Math.min(parent.width, said.implicitWidth + 14); height: 20; radius: 4
                                                color: on ? Qt.alpha(Theme.accent, .28) : "#14ffffff"
                                                Label { id: said; x: 7; width: parent.width - 14; height: 20; elide: Text.ElideRight; text: option.modelData[1]; px: 11; color: option.on ? Theme.accent : "#d6d6de" }
                                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                                                Tap { onTapped: float.set(mod.modelData, option.modelData[0]) }
                                            }
                                        }
                                    }
                                    Row { visible: mod.modelData.type === "range"; spacing: 6; Slider { z1: .8; name: mod.modelData.label; from: mod.modelData.min ?? 0; to: mod.modelData.max ?? 100; step: mod.modelData.step ?? 1; value: mod.modelData.type === "range" ? mod.value : 0; onMoved: v => float.set(mod.modelData, v) } Label { height: 20; text: mod.word; px: 11; color: "#d6d6de" } }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    property int upmost: 1
    signal changing(var row, var value)
    function set(row, value) { changing(row, value) }
    Rectangle { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 } z: 1e6; width: tips.implicitWidth + 20; height: 24; radius: 4; color: "#d9101016"; Label { id: tips; anchors.centerIn: parent; text: "左键开关 · 右键展开 · 拖动标题移动 · 右键标题折叠 · Esc 关闭"; px: 11; color: "#9a9aa6" } }
    Rectangle { objectName: "floatClassic"; anchors { right: parent.right; rightMargin: 16; bottom: parent.bottom; bottomMargin: 12 } z: 1e6; width: old.implicitWidth + 20; height: 26; radius: 4; color: "#d9101016"; Label { id: old; anchors.centerIn: parent; text: "经典设置"; px: 12; color: over.hovered ? Theme.accent : "#d6d6de" } HoverHandler { id: over; cursorShape: Qt.PointingHandCursor } Tap { onTapped: { float.hide(); float.classic() } } }
}
