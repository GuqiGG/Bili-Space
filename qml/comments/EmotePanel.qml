import QtQuick
import BiliSpace
import BiliSpace.Core

// 选表情。登录后是账号自己的那几套，没拿到就用两套通用的
Item {
    id: panel
    property bool open: false
    property var packs: []
    property int at: 0
    property var pick: null
    readonly property var pack: packs[at] ?? null
    readonly property bool plain: pack?.type === 4
    property bool asked: false
    width: 363; height: 270.6
    visible: opacity > 0
    enabled: open
    opacity: open ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 120 } }
    function load() {
        if (asked) return
        asked = true
        const keep = data => { panel.packs = (data?.packages ?? []).filter(p => p.emote?.length).map(p => ({ id: p.id, text: p.text, url: p.url, type: p.type, emote: p.emote.filter(e => !e.flags?.no_access).map(e => ({ text: e.text, url: e.url, big: e.meta?.size === 2 })) })) }
        const common = () => Account.get("/x/emote/package", { business: "reply", ids: "1,4" }, (data, error) => { if (error) panel.asked = false; else keep(data) })
        Account.get("/x/emote/user/panel/web", { business: "reply" }, (data, error) => { if (!error && data?.packages?.length) keep(data); else common() })
    }
    Connections { target: Account; function onSignedInChanged() { panel.asked = false; panel.packs = []; panel.at = 0 } }
    Shade { corner: 8; blur: 24; offset: Qt.vector2d(0, 6); color: "#40000000" }
    Plate { anchors.fill: parent; radius: 8; plain: true; color: Theme.page; borderWidth: 1; borderColor: Theme.dark ? "#333338" : "#e3e5e7" }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: wheel => wheel.accepted = true }
    Label { x: 15.8; y: 13.8; height: 18; text: panel.pack?.text ?? "加载中..."; px: 12; bold: true; color: Theme.text2 }
    GridView {
        id: grid
        x: 11.8; y: 37.8; width: 340; height: 196
        clip: true; interactive: false
        boundsBehavior: Flickable.StopAtBounds
        readonly property bool big: panel.pack?.emote[0]?.big ?? false
        cellWidth: panel.plain ? 85 : big ? 66 : 32
        cellHeight: panel.plain ? 32 : big ? 66 : 34
        model: panel.pack?.emote ?? []
        Wheel { view: grid }
        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            objectName: "emote-" + index
            width: grid.cellWidth; height: grid.cellHeight
            Rectangle { width: parent.width; height: parent.height - 2; radius: 4; color: Theme.bone; visible: on.hovered }
            Image { visible: !panel.plain; x: 4; y: 4; width: parent.width - 8; height: width; source: panel.plain ? "" : Account.thumb(cell.modelData.url, grid.big ? 128 : 48, grid.big ? 128 : 48); asynchronous: true; mipmap: true }
            Label { visible: panel.plain; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 4); elide: Text.ElideRight; text: cell.modelData.text; px: 12; color: Theme.text1 }
            HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: panel.pick?.(cell.modelData.text) }
        }
    }
    Item {
        x: .8; y: 233.8; width: 361.4; height: 36
        Plate { anchors.fill: parent; radius: 7; topLeft: 0; topRight: 0; plain: true; color: Theme.bone }
        ListView {
            id: tabs
            width: 288.4; height: 36
            clip: true; interactive: false
            orientation: ListView.Horizontal
            model: panel.packs
            delegate: Item {
                id: tab
                required property var modelData
                required property int index
                objectName: "emoteTab-" + index
                width: 58; height: 36
                Rectangle { anchors.fill: parent; visible: tab.index === panel.at; color: Theme.page }
                Image { anchors.centerIn: parent; width: 22; height: 22; source: Account.thumb(tab.modelData.url, 48, 48); asynchronous: true; mipmap: true }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { panel.at = tab.index; grid.contentY = 0 } }
            }
            Behavior on contentX { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        }
        component Turn: Item {
            id: turn
            property int way
            readonly property bool can: way < 0 ? tabs.contentX > 1 : tabs.contentX < tabs.contentWidth - tabs.width - 1
            width: 36; height: 36
            Icon { anchors.centerIn: parent; size: 16; name: "right"; rotation: turn.way < 0 ? 180 : 0; color: Theme.text2; opacity: turn.can ? 1 : .4 }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { enabled: turn.can; onTapped: tabs.contentX = Math.max(0, Math.min(tabs.contentWidth - tabs.width, tabs.contentX + turn.way * 290)) }
        }
        Turn { x: 289; way: -1 }
        Turn { x: 325; way: 1 }
    }
}
