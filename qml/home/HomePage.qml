import QtQuick
import BiliSpace
import BiliSpace.Core

// 首页。每一行是一个列表项，只有看得见的几行会真的画出来
Item {
    id: home
    signal play(var card)
    signal space(var card)
    signal go(string route, var what)
    signal web(string url)
    property Item channels: null
    readonly property real pad: width >= 1560 ? 140 : width >= 1140 ? 60 : 0
    readonly property real margin: Prefs.feedMargin === "auto" ? Math.max(20, Math.min(48, width * .03)) + pad : Number(Prefs.feedMargin) === 64 ? 84 : Number(Prefs.feedMargin)
    readonly property int auto: width <= 800 ? 2 : width <= 1100 ? 3 : Math.max(4, Math.min(10, Math.floor(width / 280)))
    Steady { id: count_; fair: Prefs.feedFixedColumns >= 2 ? Prefs.feedFixedColumns : Math.max(home.auto, Prefs.feedColumns) }
    readonly property int columns: count_.value
    readonly property real cell: (width - margin * 2 - (columns - 1) * 20) / columns
    readonly property bool scrolled: list.contentY - list.originY > height * .6
    readonly property real offset: list.contentY - list.originY

    // 列表的起点会随着每行真实高度修正，滑到以后再对一次
    function toTop() { wheel.glide(list.originY, 420); settle.restart() }
    Timer { id: settle; interval: 440; onTriggered: list.positionViewAtBeginning() }
    function scrollBy(y) { list.contentY += y }
    function roll() { wheel.move.stop(); list.contentY = list.originY; Feed.roll() }
    // 最上面那张卡片是第几张。窗口变大变小、每行张数变了以后，还停在它那里
    property int anchor: 0
    property bool shifting: false
    function track() { if (!shifting) anchor = offset <= 1 ? 0 : Math.max(0, list.indexAt(margin + 1, list.contentY + 40)) * Feed.columns }
    function realign() {
        if (anchor > 0) list.positionViewAtIndex(Math.floor(anchor / Feed.columns), ListView.Beginning); else list.positionViewAtBeginning()
        shifting = false
    }
    function shift() { if (!shifting) { shifting = true; Qt.callLater(realign) } }
    onColumnsChanged: { shift(); Feed.columns = columns }
    onWidthChanged: shift()
    Component.onCompleted: { Feed.columns = columns; Feed.roll() }

    // 滚到离底不到一屏半，就先把下一页要来
    function hungry() { if (visible && !Feed.problem && list.contentHeight - offset - list.height < Math.max(600, height * 1.4)) Feed.more() }
    Connections { target: Feed; function onStateChanged() { Qt.callLater(home.hungry) } }
    onVisibleChanged: Qt.callLater(hungry)

    Rectangle { anchors.fill: parent; color: Theme.page }
    Loader {
        anchors.fill: parent
        active: !!App.wallpaper.toString()
        sourceComponent: Item {
            Image { anchors.fill: parent; source: App.wallpaper; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true; cache: false }
            Rectangle { anchors.fill: parent; color: Theme.page; opacity: Prefs.wallpaperDim / 100 }
        }
    }
    // 磨砂要透出来的壁纸，缩得很小，本身就糊了
    readonly property Image paper: small.item
    Loader { id: small; active: Theme.frost && !!App.wallpaper.toString(); visible: false; sourceComponent: Image { source: App.wallpaper; sourceSize.width: 160; asynchronous: true; smooth: true } }
    Label { anchors { right: parent.right; rightMargin: 14; bottom: parent.bottom; bottomMargin: 10 } z: 2; text: "Bili-Space " + App.version; bold: true; px: 12; color: Theme.text1; opacity: .15 }

    ListView {
        id: list
        objectName: "homeList"
        anchors.fill: parent
        clip: true
        model: Feed
        spacing: 28
        cacheBuffer: 900
        reuseItems: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: false
        onContentYChanged: { home.track(); home.hungry(); if (choices.open) choices.open = false; home.channels?.drop() }
        Wheel { id: wheel; view: list }

        header: Column {
            width: list.width
            bottomPadding: 20
            Banner { visible: Prefs.homeBanner; width: parent.width }
            ChannelBar { visible: Prefs.showChannels; width: parent.width; margin: home.margin; stage: home; onGo: (route, what) => home.go(route, what); onWeb: url => home.web(url); Component.onCompleted: home.channels = this }
        }
        delegate: Item {
            id: row
            required property var cells
            required property int index
            width: list.width
            height: { let h = 0; for (let i = 0; i < line.count; i++) h = Math.max(h, line.itemAt(i)?.height ?? 0); return Math.max(h, 1) }
            Repeater {
                id: line
                model: home.columns
                Item {
                    id: slot
                    required property int index
                    readonly property var card: row.cells[index] ?? null
                    readonly property bool floor: card?.kind === "floor"
                    x: home.margin + index * (home.cell + 20)
                    width: home.cell
                    height: (floor ? floorSide.item?.height : videoSide.item?.height) ?? 0
                    objectName: card ? "card-" + (row.index * home.columns + index) : ""
                    Loader {
                        id: videoSide
                        active: !!slot.card && !slot.floor
                        width: parent.width
                        sourceComponent: VideoCard {
                            page: home
                            card: slot.floor ? null : slot.card
                            big: home.width >= 2100
                            menuOpen: choices.open && choices.owner === this
                            onPlay: home.play(slot.card)
                            onOwner: home.space(slot.card)
                            onMenu: dots => choices.show(this, dots)
                        }
                    }
                    Loader { id: floorSide; active: slot.floor; width: parent.width; sourceComponent: FloorCard { big: home.width >= 2060; card: slot.floor ? slot.card : null; onPlay: home.play(slot.card) } }
                }
            }
        }
        footer: Item {
            width: list.width
            readonly property bool bones: Feed.count === 0 && !Feed.problem
            height: bones ? home.height : 90
            Repeater {
                model: parent.bones ? home.columns * 3 : 0
                Item {
                    id: bone
                    required property int index
                    x: home.margin + (index % home.columns) * (home.cell + 20)
                    y: Math.floor(index / home.columns) * (home.cell * 9 / 16 + 73 + 28)
                    width: home.cell
                    Plate { width: parent.width; height: width * 9 / 16; radius: 6; plain: true; color: Theme.bone }
                    Plate { y: parent.width * 9 / 16 + 8; width: parent.width * .94; height: 18; radius: 4; plain: true; color: Theme.bone }
                    Plate { y: parent.width * 9 / 16 + 34; width: parent.width * .5; height: 16; radius: 4; plain: true; color: Theme.bone }
                }
            }
            Column {
                visible: !!Feed.problem
                anchors.horizontalCenter: parent.horizontalCenter
                y: Feed.count ? 20 : home.height * .25
                spacing: 16
                Label { anchors.horizontalCenter: parent.horizontalCenter; text: Feed.problem; color: Theme.muted; px: 13 }
                PillButton { objectName: "homeRetry"; anchors.horizontalCenter: parent.horizontalCenter; primary: true; text: "再试一次"; onClicked: Feed.count ? Feed.more() : Feed.roll() }
            }
        }
    }
    CardMenu {
        id: choices
        z: 3
        function show(tile, dots) {
            card = tile.card; owner = tile
            const at = dots.mapToItem(home, dots.width, dots.height)
            x = Math.max(8, Math.min(home.width - width - 8, at.x - width + .8))
            above = at.y + 5.3 + height > home.height
            y = above ? at.y - dots.height - 5.3 - height : at.y + 5.3
            open = true
        }
        readonly property bool wanted: hovered || (owner?.over ?? false)
        onWantedChanged: if (wanted) fade.stop(); else fade.restart()
        onPicked: reason => Feed.dislike(card, reason)
        Timer { id: fade; interval: 200; onTriggered: choices.open = false }
    }
}
