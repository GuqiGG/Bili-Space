import QtQuick
import BiliSpace
import BiliSpace.Core

// 收藏夹：左边是文件夹，右边是里面的视频。打开时才去读
PopCard {
    id: panel
    readonly property real u: Theme.ui
    property var folders: []
    property var videos: []
    property var selected: 0
    property int page: 1
    property bool more: false
    // loading 骨架；note 提示文字；more 正在翻页；空 正常
    property string busy: ""
    property string note: ""
    property bool retry: false
    // 换了文件夹或重新打开，之前的请求回来就不要了
    property int turn: 0
    signal login
    signal play(string bvid)
    signal all

    width: Math.min(540 * u, parent.width - 24)
    height: Math.min(420 * u, parent.height - y - 24)
    corner: 27 * u
    color: Theme.bg
    enterMs: 420
    fadeAt: .4
    leaveMs: 160
    small: .96
    rise: -8

    onOpenChanged: if (open) load(); else turn++
    Keys.onEscapePressed: open = false
    Connections { target: Account; function onSwitched() { panel.reset(); if (panel.open) panel.load() } }

    function reset() { turn++; folders = []; videos = []; selected = 0; page = 1; more = false; busy = ""; note = ""; retry = false }
    function fail(text, again) { busy = ""; videos = []; more = false; note = text; retry = again }
    function load() {
        if (!Account.signedIn) { reset(); note = "登录后，你的收藏会出现在这里"; return }
        const mine = ++turn
        note = ""; busy = "loading"
        Account.get("/x/v3/fav/folder/created/list-all", { up_mid: Account.me.mid }, (data, error) => {
            if (mine !== panel.turn) return
            if (error) return panel.fail(error, true)
            panel.folders = (data?.list ?? []).filter(f => f.id > 0).map(f => ({ id: f.id, title: String(f.title), count: f.media_count || 0 }))
            if (!panel.folders.length) return panel.fail("还没有收藏夹，去发现喜欢的视频吧", false)
            panel.pick(panel.folders.some(f => f.id === panel.selected) ? panel.selected : panel.folders[0].id)
        })
    }
    function pick(id) { selected = id; videos = []; body.contentY = 0; body.goal = 0; fetch(1) }
    function fetch(number) {
        const mine = ++turn
        note = ""; busy = number > 1 ? "more" : "loading"
        Account.get("/x/v3/fav/resource/list", { media_id: selected, pn: number, ps: 20, platform: "web" }, (data, error) => {
            if (mine !== panel.turn) return
            if (error) { if (number > 1) { panel.busy = "stuck"; return } return panel.fail(error, true) }
            const fresh = (data?.medias ?? []).map(v => ({ bvid: String(v.bvid || ""), title: v.title || "已失效的视频", cover: v.cover || "", author: v.upper?.name || "已收藏", alive: /^BV[a-z0-9]{10}$/i.test(v.bvid) && !(v.attr & 1) }))
            panel.page = number
            panel.busy = ""
            panel.more = data?.has_more === true
            panel.videos = number > 1 ? panel.videos.concat(fresh) : fresh
            if (!panel.videos.length) panel.note = "这个收藏夹还没有视频"
        })
    }

    component Breathe: SequentialAnimation {
        id: breathe
        property Item on_
        property int lag: 0
        running: !!on_ && on_.visible && panel.visible && !Theme.still
        loops: Animation.Infinite
        NumberAnimation { target: breathe.on_; property: "opacity"; from: .5; to: 1; duration: 700; easing.type: Easing.InOutSine }
        NumberAnimation { target: breathe.on_; property: "opacity"; from: 1; to: .5; duration: 700; easing.type: Easing.InOutSine }
    }

    // ---- 标题
    Label { x: 18.6 * panel.u; y: 17.9 * panel.u; text: "YOUR COLLECTION"; color: Theme.accent; family: "Microsoft YaHei UI"; px: 10 * panel.u; tracking: 1.8 * panel.u; bold: true; line: 14 * panel.u }
    Label { x: 18.6 * panel.u; y: 39 * panel.u; text: "我的收藏夹"; px: 18 * panel.u; tracking: -.5 * panel.u; line: 24 * panel.u }
    Bounce {
        objectName: "favoritesAll"
        visible: Account.signedIn
        anchors { right: parent.right; rightMargin: 64.8 * panel.u }
        y: 29.3 * panel.u
        width: 85.5 * panel.u; height: 21 * panel.u
        grow: 1.03
        tip: "全部收藏"
        onClicked: panel.all()
        Label { anchors.centerIn: parent; text: "全部收藏 ↗"; px: 14 * panel.u; color: parent.hovered ? Theme.accent : Theme.muted }
    }
    Bounce {
        objectName: "favoritesClose"
        anchors { right: parent.right; rightMargin: 18 * panel.u }
        y: 24.9 * panel.u
        width: 30 * panel.u; height: 30 * panel.u
        grow: 1.03
        tip: "关闭"
        onClicked: panel.open = false
        Plate { anchors.fill: parent; radius: width / 2; color: parent.hovered ? Theme.field : Qt.alpha(Theme.field, 0); Behavior on color { ColorAnimation { duration: 160 } } }
        Label { anchors.centerIn: parent; text: "×"; px: 24 * panel.u; line: 24 * panel.u; color: parent.hovered ? Theme.accent : Theme.muted }
    }

    // ---- 左边的文件夹
    Item {
        id: side
        visible: Account.signedIn && (panel.folders.length > 0 || panel.busy === "loading")
        y: 79.6 * panel.u
        width: 125 * panel.u
        height: parent.height - y
        Plate { anchors.fill: parent; bottomLeft: panel.corner; color: Theme.panel }
        Column {
            visible: !panel.folders.length
            x: 10.6 * panel.u; y: 14 * panel.u
            spacing: 4 * panel.u
            Repeater { model: 3; Plate { id: ghost; width: 104.3 * panel.u; height: 37.7 * panel.u; radius: 12 * panel.u; color: Theme.field; Breathe { on_: ghost } } }
        }
        Smooth {
            id: names
            anchors { fill: parent; topMargin: 14 * panel.u; bottomMargin: 14 * panel.u }
            contentHeight: panel.folders.length * 41.7 * panel.u
            Plate {
                readonly property int at: Math.max(0, panel.folders.findIndex(f => f.id === panel.selected))
                visible: panel.folders.length > 0
                x: 10.6 * panel.u
                y: at * 41.7 * panel.u
                width: 104.3 * panel.u; height: 37.7 * panel.u
                radius: 12 * panel.u
                color: Theme.mix(Theme.accent, Theme.bg, .12)
                Behavior on y { enabled: panel.shown === 1 && !Theme.still; NumberAnimation { duration: 340; easing: Curves.ease } }
            }
            Repeater {
                model: panel.folders
                Item {
                    id: folder
                    required property var modelData
                    required property int index
                    readonly property bool current: modelData.id === panel.selected
                    objectName: "folder-" + index
                    x: 10.6 * panel.u
                    y: index * 41.7 * panel.u
                    width: 104.3 * panel.u; height: 37.7 * panel.u
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.title + "，" + modelData.count + " 个"
                    Keys.onReturnPressed: if (!current) panel.pick(modelData.id)
                    scale: press.pressed ? .97 : Theme.bounce && over.hovered ? 1.03 : 1
                    Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 650; easing: Curves.spring } }
                    Plate { anchors.fill: parent; radius: 12 * panel.u; visible: !folder.current; color: Qt.alpha(Theme.ink, over.hovered || folder.activeFocus ? .05 : 0); Behavior on color { ColorAnimation { duration: 160 } } }
                    Label { x: 10 * panel.u; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 28 * panel.u - number.implicitWidth; raw: true; text: folder.modelData.title; elide: Text.ElideRight; px: 12 * panel.u; color: folder.current ? Theme.accent : over.hovered ? Theme.ink : Theme.muted; Behavior on color { ColorAnimation { duration: 160 } } }
                    Label { id: number; anchors { right: parent.right; rightMargin: 10 * panel.u; verticalCenter: parent.verticalCenter } text: folder.modelData.count; px: 10 * panel.u; color: folder.current ? Theme.accent : over.hovered ? Theme.ink : Theme.muted }
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    Tap { id: press; onTapped: if (!folder.current) panel.pick(folder.modelData.id) }
                }
            }
        }
    }

    // ---- 右边的视频
    Smooth {
        id: body
        objectName: "favoritesBody"
        visible: !panel.note
        x: 125.6 * panel.u
        y: 79.6 * panel.u
        width: parent.width - x
        height: parent.height - y - 1
        readonly property real cell: (width - 40 * panel.u) / 2
        readonly property real pitch: cell * 9 / 16 + 79.7 * panel.u
        readonly property int lines: Math.ceil((panel.busy === "loading" ? 4 : panel.videos.length) / 2)
        contentHeight: 28 * panel.u + lines * pitch - 16 * panel.u + (panel.more && panel.busy !== "loading" ? 57 * panel.u : 0)

        Repeater {
            model: panel.busy === "loading" ? 4 : 0
            Item {
                id: bone
                required property int index
                x: 14 * panel.u + (index % 2) * (body.cell + 12 * panel.u)
                y: 14 * panel.u + Math.floor(index / 2) * body.pitch
                width: body.cell; height: body.pitch - 16 * panel.u
                Plate { width: parent.width; height: width * 9 / 16; radius: 13.5 * panel.u; color: Theme.field }
                Plate { y: parent.width * 9 / 16 + 7 * panel.u; width: parent.width * .88; height: 12 * panel.u; radius: 7.5 * panel.u; color: Theme.field }
                Plate { y: parent.width * 9 / 16 + 26 * panel.u; width: parent.width * .46; height: 10 * panel.u; radius: 7.5 * panel.u; color: Theme.field }
                Breathe { on_: bone }
            }
        }
        Repeater {
            model: panel.videos
            Item {
                id: card
                required property var modelData
                required property int index
                objectName: "favorite-" + index
                x: 14 * panel.u + (index % 2) * (body.cell + 12 * panel.u)
                y: 14 * panel.u + Math.floor(index / 2) * body.pitch
                width: body.cell; height: body.pitch - 16 * panel.u
                opacity: modelData.alive ? 1 : .5
                activeFocusOnTab: modelData.alive
                Accessible.role: Accessible.Link
                Accessible.name: modelData.title
                Keys.onReturnPressed: if (modelData.alive) panel.play(modelData.bvid)
                // 一张接一张浮上来
                property real come: Theme.still ? 1 : 0
                transform: Translate { y: 8 * panel.u * (1 - card.come) }
                layer.enabled: come < 1
                SequentialAnimation {
                    running: card.come < 1
                    PauseAnimation { duration: Math.min(card.index % 20, 9) * 28 }
                    NumberAnimation { target: card; property: "come"; from: 0; to: 1; duration: 420; easing: Curves.ease }
                }
                Item {
                    anchors.fill: parent
                    opacity: card.come
                    Item {
                        width: parent.width; height: width * 9 / 16
                        scale: press.pressed ? .98 : 1
                        Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 160; easing: Curves.ease } }
                        Plate { anchors.fill: parent; radius: 13.5 * panel.u; color: Theme.field }
                        Picture { id: cover; anchors.fill: parent; radius: 13.5 * panel.u; address: card.modelData.cover; zoom: over.hovered && card.modelData.alive ? 1.035 : 1 }
                        Label { anchors.centerIn: parent; visible: cover.broken; text: card.modelData.cover ? "封面暂不可用" : "暂无封面"; color: Theme.muted; px: 11 * panel.u }
                    }
                    Label { id: title; y: parent.width * 9 / 16 + 7 * panel.u; width: parent.width; raw: true; text: card.modelData.title; bold: true; px: 12 * panel.u; line: 18 * panel.u; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; color: over.hovered && card.modelData.alive ? Theme.accent : Theme.ink; Behavior on color { ColorAnimation { duration: 160 } } }
                    Label { y: title.y + title.height + 7 * panel.u; width: parent.width; raw: true; text: card.modelData.author; color: Theme.muted; px: 10 * panel.u; elide: Text.ElideRight }
                }
                HoverHandler { id: over; cursorShape: card.modelData.alive ? Qt.PointingHandCursor : Qt.ArrowCursor }
                Tap { id: press; enabled: card.modelData.alive; onTapped: panel.play(card.modelData.bvid) }
            }
        }
        PillButton {
            objectName: "favoritesMore"
            visible: panel.more && panel.busy !== "loading"
            x: (body.width - width) / 2
            y: body.contentHeight - height - 14 * panel.u
            z1: panel.u
            enabled: panel.busy !== "more"
            text: panel.busy === "more" ? "正在加载…" : panel.busy === "stuck" ? "加载失败，点击重试" : "加载更多"
            onClicked: panel.fetch(panel.page + 1)
        }
    }
    Column {
        visible: !!panel.note
        anchors { horizontalCenter: parent.horizontalCenter; horizontalCenterOffset: side.visible ? side.width / 2 : 0; verticalCenter: parent.verticalCenter; verticalCenterOffset: 30 * panel.u }
        spacing: 20 * panel.u
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: panel.note; color: Theme.muted; px: 13 * panel.u }
        PillButton { anchors.horizontalCenter: parent.horizontalCenter; visible: !Account.signedIn || panel.retry; primary: !Account.signedIn; z1: panel.u; text: Account.signedIn ? "重新加载" : "登录"; onClicked: Account.signedIn ? panel.load() : panel.login() }
    }
}
