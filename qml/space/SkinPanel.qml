import QtQuick
import BiliSpace
import BiliSpace.Core

// 换头图：从下面升起来的一块，420 高。三类现成的，大会员还能自己传一张
Item {
    id: panel
    property var desk
    property bool open: false
    property var all: []
    property int kind: 1
    property bool busy: false
    // 点了一张先在头上看看，按「使用」才真换
    property var trying: null
    property url own
    property size ownSize
    // 自己的图上下拖到哪了，0 到 1
    property real at: .5
    readonly property string preview: open && kind >= 0 && trying ? link(trying) : ""
    readonly property string using: String(desk.info?.top_photo_v2?.sid ?? "")
    signal pick
    function link(p) { const u = String(p.l_200h_img || p.l_img || ""); return !u ? "" : /^(https?:)?\/\//.test(u) ? u : "https://i0.hdslb.com/" + u.replace(/^\//, "") }
    function show() {
        open = true; trying = null; own = ""
        Account.get("/x/space/topphoto/mall", { mid: desk.mid, web_location: "333.1387" }, (data, error) => { if (error) return desk.say(error); all = Array.from(data ?? []) })
    }
    function shut() { open = false; trying = null; own = "" }
    function use(p) {
        if (busy) return
        busy = true
        Account.post("/x/space/topphoto/set", { id: p.id }, (data, error) => { busy = false; if (error) return desk.say("修改失败，" + error); desk.say("头图换好了"); desk.askInfo(); shut() })
    }
    function take(file) { at = .5; own = file }
    function save() {
        if (busy || !String(own)) return
        busy = true
        Account.banner(own, at, (data, error, code) => { busy = false; if (error) return desk.say("上传头图失败：" + error); desk.say("头图换好了"); desk.askInfo(); shut() })
    }
    function state() { return { skin: true, open: open, names: shelf.list.map(p => p.product_name), kind: kind, preview: preview, own: String(own), at: Math.round(at * 100) / 100, busy: busy } }

    height: 420
    y: (parent?.height ?? 0) - (open ? height : -40)
    visible: y < (parent?.height ?? 0)
    Behavior on y { enabled: !Theme.still; NumberAnimation { duration: 320; easing: Curves.ease } }
    z: 8
    Shade { corner: 8; blur: 80; offset: Qt.vector2d(0, 16); color: "#3d000000" }
    Plate { anchors.fill: parent; topLeft: 8; topRight: 8; plain: true; color: Theme.dark ? "#202023" : "#ffffff" }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: wheel => wheel.accepted = true }
    Row {
        x: 56; height: 64; spacing: 30
        Repeater {
            model: [["经典", 1], ["季节", 2], ["其他", 0], ["自定义", -1]]
            Item {
                id: tab
                required property var modelData
                readonly property bool on: panel.kind === modelData[1]
                objectName: "skinTab-" + modelData[1]
                width: named.implicitWidth + (modelData[1] === -1 ? 50 : 0); height: 64
                Label { id: named; height: 64; text: tab.modelData[0]; px: 16; bold: tab.on; color: tab.on || hot.hovered ? "#00aeec" : Theme.text1; Behavior on color { ColorAnimation { duration: 200 } } }
                Rectangle { visible: tab.modelData[1] === -1; x: named.implicitWidth + 6; y: 22; width: 44; height: 19; radius: 4; color: "#ff6699"; Label { anchors.centerIn: parent; text: "大会员"; px: 12; color: "white" } }
                Rectangle { visible: tab.on; anchors.bottom: parent.bottom; x: (named.implicitWidth - 32) / 2; width: 32; height: 3; radius: 1.5; color: "#00aeec" }
                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { panel.kind = tab.modelData[1]; panel.trying = null; shelf.contentY = 0 } }
            }
        }
    }
    Item { objectName: "skinClose"; x: parent.width - 80; y: 20; width: 24; height: 24; Icon { anchors.centerIn: parent; size: 16; name: "close"; color: shutHot.hovered ? "#00aeec" : Theme.text1 } HoverHandler { id: shutHot; cursorShape: Qt.PointingHandCursor } Tap { onTapped: panel.shut() } }
    Rectangle { y: 64; width: parent.width; height: 1; color: Theme.edge }
    // ---- 现成的
    Smooth {
        id: shelf
        visible: panel.kind >= 0
        readonly property var list: panel.all.filter(p => Number(p.category) === panel.kind)
        readonly property int across: width >= 1300 ? 3 : 2
        readonly property real cell: (width - (across - 1) * 10) / across
        x: 56; y: 65; width: parent.width - 112; height: parent.height - 65
        contentHeight: grid.height + 60
        Grid {
            id: grid
            y: 24; columns: shelf.across; columnSpacing: 10; rowSpacing: 24
            Repeater {
                model: shelf.list
                Item {
                    id: one
                    required property var modelData
                    readonly property bool now: String(modelData.id) === panel.using
                    readonly property bool on: panel.trying ? panel.trying.id === modelData.id : now
                    objectName: "skin-" + modelData.id
                    width: shelf.cell; height: 105 + 48
                    Picture { width: parent.width; height: 105; radius: 6; plain: true; address: panel.link(one.modelData); zoom: hot.hovered && !Theme.still ? 1.03 : 1 }
                    Rectangle { width: parent.width; height: 105; radius: 6; color: "transparent"; antialiasing: true; border { width: one.on ? 4 : 1; color: one.on ? "#00aeec" : Theme.edge } }
                    Label { x: 2; y: 105; height: 48; width: parent.width - 110; elide: Text.ElideRight; raw: true; text: one.modelData.product_name ?? ""; px: 14; bold: true; color: Theme.text1 }
                    Item {
                        objectName: "skinUse-" + one.modelData.id
                        anchors.right: parent.right; y: 113; width: 100; height: 32
                        opacity: one.now || hot.hovered || one.on ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 200 } }
                        Plate { anchors.fill: parent; radius: 6; plain: true; color: one.now ? Theme.bone : go.hovered ? "#40c5f1" : "#00aeec" }
                        Label { anchors.centerIn: parent; text: one.now ? "已使用" : "使用"; px: 14; color: one.now ? Theme.text3 : "white" }
                        HoverHandler { id: go; cursorShape: one.now ? Qt.ArrowCursor : Qt.PointingHandCursor }
                        MouseArea { anchors.fill: parent; cursorShape: one.now ? Qt.ArrowCursor : Qt.PointingHandCursor; enabled: !one.now; onClicked: panel.use(one.modelData) }
                    }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: panel.trying = one.now ? null : one.modelData }
                }
            }
        }
    }
    // ---- 自己传：图和头图一样宽，上下拖，选露出哪一条
    Item {
        visible: panel.kind === -1
        x: 56; y: 89; width: parent.width - 112; height: parent.height - 89
        Item {
            id: frame
            width: parent.width; height: Math.min(200, width * 200 / 1920 + 60); clip: true
            Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.bone }
            Image {
                id: photo
                width: parent.width; height: implicitWidth > 0 ? width * implicitHeight / implicitWidth : 0
                y: (frame.strip - height) * panel.at + (frame.height - frame.strip) / 2
                source: panel.own; asynchronous: true; mipmap: true; cache: false
                onStatusChanged: if (status === Image.Ready) panel.ownSize = Qt.size(implicitWidth, implicitHeight)
            }
            readonly property real strip: width * 200 / 1920
            Rectangle { width: parent.width; height: (parent.height - frame.strip) / 2; color: "#99000000"; visible: photo.status === Image.Ready }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: (parent.height - frame.strip) / 2; color: "#99000000"; visible: photo.status === Image.Ready }
            Column {
                visible: photo.status !== Image.Ready
                anchors.centerIn: parent; spacing: 6
                Icon { anchors.horizontalCenter: parent.horizontalCenter; size: 30; name: "plus"; color: Theme.text3 }
                Label { text: "选一张图，至少 1920 × 200"; px: 13; color: Theme.text3 }
            }
            MouseArea {
                objectName: "skinPick"
                property real from: 0
                property real base: 0
                anchors.fill: parent
                cursorShape: photo.status === Image.Ready ? Qt.SizeVerCursor : Qt.PointingHandCursor
                onPressed: mouse => { from = mouse.y; base = panel.at }
                onPositionChanged: mouse => { const room = frame.strip - photo.height; if (pressed && photo.status === Image.Ready && room < -1) panel.at = Math.max(0, Math.min(1, base + (mouse.y - from) / room)) }
                onClicked: if (photo.status !== Image.Ready) panel.pick()
            }
        }
        Row {
            y: frame.height + 20; spacing: 12
            PillButton { objectName: "skinSave"; height: 34; primary: true; enabled: photo.status === Image.Ready && !panel.busy; text: panel.busy ? "正在上传…" : "保存"; onClicked: panel.save() }
            PillButton { height: 34; text: "换一张"; visible: photo.status === Image.Ready; onClicked: panel.pick() }
            Label { height: 34; text: "上下拖动，选要露出来的那一条"; visible: photo.status === Image.Ready; px: 13; color: Theme.text3 }
        }
    }
}
