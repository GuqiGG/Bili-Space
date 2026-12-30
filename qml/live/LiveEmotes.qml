import QtQuick
import BiliSpace
import BiliSpace.Core

// 直播间的表情：小表情写进输入框，大表情点了直接发
Item {
    id: panel
    property var room
    property var packs: []
    property int at: 0
    property bool open: false
    signal write(string text)
    signal shoot(string unique)
    readonly property var pack: packs[at] ?? null
    visible: open
    width: 320; height: 300
    function flip() { if (!Account.signedIn) return room.desk.login(); open = !open; if (open && !packs.length) load() }
    function load() {
        const now = room.turn
        Account.get("/xlive/web-ucenter/v2/emoticon/GetEmoticons", { platform: "pc", room_id: room.real_ }, (data, error) => {
            if (now !== room.turn) return
            if (error) return room.desk.say(error)
            packs = Array.from(data?.data ?? []).map(p => ({ name: p.pkg_name ?? "", type: p.pkg_type, cover: p.current_cover || p.emoticons?.[0]?.url || "", list: Array.from(p.emoticons ?? []).map(e => ({ text: e.emoji ?? "", url: e.url, id: e.emoticon_unique, open: e.perm === 1, why: e.unlock_show_text || "" })) })).filter(p => p.list.length)
            // 弹幕里夹着的小表情，按文字找图
            const words = {}
            for (const p of packs) if (p.type === 3) for (const e of p.list) words[e.text] = e.url
            room.emoteWords = Object.assign({}, room.emoteWords, words)
        })
    }
    function clear() { packs = []; at = 0; open = false }
    Shade { corner: 10; blur: 30; offset: Qt.vector2d(0, 8); color: "#60000000" }
    Plate { anchors.fill: parent; radius: 10; plain: true; color: Theme.panel }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }
    Label { x: 12; height: 34; text: panel.pack?.name ?? "正在取表情…"; raw: !!panel.pack; px: 12; color: Theme.text3 }
    Smooth {
        x: 8; y: 34; width: parent.width - 16; height: parent.height - 34 - 46
        contentHeight: grid.height
        Grid {
            id: grid
            readonly property bool small: panel.pack?.type === 3
            columns: small ? 8 : 4
            Repeater {
                model: panel.open ? panel.pack?.list ?? [] : []
                Item {
                    id: one
                    required property var modelData
                    required property int index
                    objectName: "emote-" + index
                    width: grid.small ? 38 : 76; height: grid.small ? 38 : 78
                    opacity: modelData.open ? 1 : .4
                    Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 6; color: hot.hovered ? Theme.field : "transparent" }
                    Picture { anchors.horizontalCenter: parent.horizontalCenter; y: grid.small ? 6 : 6; width: grid.small ? 26 : 54; height: width; plain: true; full: true; fade: 0; address: one.modelData.url }
                    Label { visible: !grid.small; y: 61; width: parent.width; height: 14; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; raw: true; text: one.modelData.text; px: 10; color: Theme.text3 }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: { if (!one.modelData.open) return panel.room.desk.say(one.modelData.why || "这个表情还没解锁"); if (grid.small) panel.write(one.modelData.text); else { panel.shoot(one.modelData.id); panel.open = false } } }
                }
            }
        }
    }
    Rectangle { y: parent.height - 45; width: parent.width; height: 1; color: Theme.edge }
    Row { x: 8; y: parent.height - 40; spacing: 4; Repeater { model: panel.packs; Item { required property var modelData; required property int index; objectName: "emotePack-" + index; width: 36; height: 34; Rectangle { anchors.fill: parent; radius: 6; color: panel.at === parent.index ? Theme.field : "transparent" } Picture { anchors.centerIn: parent; width: 24; height: 24; plain: true; full: true; fade: 0; address: parent.modelData.cover } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: panel.at = parent.index } } } }
}
