import QtQuick
import BiliSpace
import BiliSpace.Core

// 顶栏。所有尺寸先按 1 倍写，再乘 u
Item {
    id: header
    property string route: "home"
    property bool maximized: false
    property bool categories: false
    property bool favoritesOpen: false
    readonly property real u: Theme.ui
    readonly property alias search: searchBox
    readonly property alias messagesButton: messages
    readonly property alias favoritesButton: favorites
    readonly property alias accountButton: account
    signal go(string route)
    signal refresh
    signal minimize
    signal toggleMaximize
    signal close
    signal startMove
    signal watchLater
    signal inbox
    // 正在看视频：Logo 换成「首页」，多出前进后退
    readonly property bool watching: route === "video"
    property bool canBack: false
    property bool canForth: false
    signal back_
    signal forth
    signal login
    signal profile
    signal openCategory(string name)
    // 正在看的视频的地址，空的就不显示「复制链接」
    property string link
    signal copyLink(bool timed)
    property string copied
    function linkCopied(timed) { copied = timed ? "已复制时间点" : "已复制"; copyRest.restart() }
    onLinkChanged: copied = ""
    Timer { id: copyRest; interval: 1400; onTriggered: header.copied = "" }
    signal openSettings(string page)
    signal toast(string text)

    implicitHeight: Math.round(58 * u)

    // ---- 标签：头部动过之后 1.5 秒内不给刷新图标，免得刚点完就变
    property bool settling: false
    function settle() { settling = true; rest.restart() }
    Timer { id: rest; interval: 1500; onTriggered: loosen.armed = true }
    HoverHandler { id: loosen; property bool armed: false; onPointChanged: if (armed) { armed = false; header.settling = false } }
    onRouteChanged: settle()

    readonly property var routes: [
        { id: "home", text: "首页", key: "headerHome" }, { id: "swipe", text: "精选", key: "headerSwipe" },
        { id: "dynamic", text: "动态", key: "headerDynamic" }, { id: "history", text: "历史", key: "headerHistory" }]
    readonly property var shownRoutes: routes.filter(r => Prefs[r.key] && !(watching && r.id === "home"))

    function setCategories(on) {
        if (on === categories) return
        categories = on
        settle()
        navBack.stop()
        if (on) { strip.show(); navOut.restart(); navIn.stop() }
        else { navBack.interval = Math.max(1, strip.hide()); navBack.restart() }
    }

    Shade { corner: 0; radius: 0; blur: 16; offset: Qt.vector2d(0, 5); color: "#10000000" }
    Rectangle { anchors.fill: parent; color: Theme.frost ? Theme.mix(Theme.accent, Theme.bg, .06) : Theme.bg }

    // 空白处拖窗口，双击最大化
    Item {
        anchors.fill: parent
        DragHandler { target: null; grabPermissions: PointerHandler.TakeOverForbidden; onActiveChanged: if (active) header.startMove() }
        Tap { onDoubleTapped: header.toggleMaximize() }
    }

    // ---- 左边
    readonly property real column: (width - 48 * u - 32 * u) / 2
    readonly property real fixedRight: right.implicitWidth
    readonly property real wanted: (searchBox.live || Prefs.searchWidth) * u
    // 窗口很窄时先保住左边的导航，搜索框最多让到 96
    readonly property real spare: Math.max(96 * u, width - 80 * u - fixedRight - lane.x - (categories ? 0 : nav.width))
    readonly property real searchW: !Prefs.headerSearch ? 0 : wanted > 0 ? Math.min(wanted, width * .4, spare) : Math.max(60 * u, Math.min(380 * u, column - fixedRight))
    readonly property real leftWidth: width - 48 * u - 32 * u - Math.max(column, fixedRight + searchW)

    Item {
        id: left
        x: 24 * header.u
        width: header.leftWidth
        height: parent.height - 1

        // 红绿灯样式的窗口按钮
        Lights {
            id: lights
            visible: Prefs.trafficLights
            anchors.verticalCenter: parent.verticalCenter
            onMinimize: header.minimize()
            onToggle: header.toggleMaximize()
            onClose: header.close()
        }
        // 离开首页就有后退、前进；看视频时前面还有一个首页
        Item {
            id: trail
            x: lights.visible ? lights.width + 18 * header.u : 0
            readonly property real full: (header.watching ? 154.5 : 70) * header.u
            // 后退按钮从哪里开始
            property real lead: header.watching ? 84 : 0
            Behavior on lead { enabled: !Theme.still && header.ready; NumberAnimation { duration: 260; easing: Curves.soft } }
            width: header.route === "home" ? 0 : full
            height: parent.height
            opacity: header.route === "home" ? 0 : 1
            visible: opacity > 0
            clip: width < full
            Behavior on width { enabled: !Theme.still && header.ready; NumberAnimation { duration: 260; easing: Curves.soft } }
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Bounce {
                objectName: "headerHome"
                opacity: header.watching ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
                anchors.verticalCenter: parent.verticalCenter
                width: 58 * header.u; height: 32 * header.u
                grow: 1.06
                tip: "首页"
                onClicked: header.go("home")
                Icon { anchors.verticalCenter: parent.verticalCenter; size: 20 * header.u; name: "spaceTv"; color: Theme.accent }
                Icon { anchors.verticalCenter: parent.verticalCenter; size: 20 * header.u; name: "spaceEyes"; color: "white" }
                Label { x: 28 * header.u; anchors.verticalCenter: parent.verticalCenter; text: "首页"; bold: true; px: 14 * header.u; color: Theme.ink }
            }
            Rectangle { visible: header.watching; x: 68.8 * header.u; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 32 * header.u; color: Theme.line }
            component Step: Bounce {
                property string icon
                anchors.verticalCenter: parent.verticalCenter
                width: 32 * header.u; height: 32 * header.u
                Plate { anchors.fill: parent; radius: 13.5 * header.u; color: parent.hovered ? Theme.field : "transparent" }
                Icon { anchors.centerIn: parent; size: 20 * header.u; name: parent.icon; color: !parent.enabled ? Qt.alpha(Theme.muted, .4) : parent.hovered ? Theme.ink : Theme.muted }
            }
            Step { objectName: "goBack"; x: trail.lead * header.u; icon: "left"; tip: "后退"; enabled: header.canBack; onClicked: header.back_() }
            Step { objectName: "goForth"; x: (trail.lead + 32) * header.u; icon: "forth"; tip: "前进"; enabled: header.canForth; onClicked: header.forth() }
        }
        Bounce {
            id: back
            objectName: "back"
            x: trail.x + trail.width
            visible: Prefs.headerBack
            width: visible ? 26 * header.u : 0
            height: 32 * header.u
            anchors.verticalCenter: parent.verticalCenter
            shrink: .92 * .97
            tip: header.categories ? "返回主导航" : "展开分区"
            onClicked: header.setCategories(!header.categories)
            Icon {
                anchors.centerIn: parent
                size: 20 * header.u
                name: "back"
                color: header.categories ? Theme.accent : Theme.muted
                rotation: header.categories ? 180 : 0
                Behavior on rotation { enabled: !Theme.still; NumberAnimation { duration: 491; easing: Curves.flip } }
            }
        }
        // 时间，在 Logo 左边。放不下就让开，不挤导航
        Label {
            id: clock
            objectName: "headerClock"
            property var now: new Date()
            x: trail.x + trail.width + (back.visible ? back.width + 16 * header.u : 0)
            visible: Prefs.showClock && header.leftWidth - x - brand.width - nav.width > implicitWidth + 40 * header.u
            height: parent.height
            text: String(now.getHours()).padStart(2, "0") + ":" + String(now.getMinutes()).padStart(2, "0")
            px: 14 * header.u; bold: true; color: Theme.muted
            // 只在整分的时候醒一次
            Timer { running: Prefs.showClock; repeat: true; triggeredOnStart: true; interval: 60000; onTriggered: { clock.now = new Date(); interval = 60030 - clock.now.getSeconds() * 1000 - clock.now.getMilliseconds() } }
        }
        Item {
            id: brand
            objectName: "brand"
            readonly property bool shown: Prefs.headerBrand && (!Prefs.logoAutoHide || header.route === "home")
            x: clock.x + (clock.visible ? clock.width + 12 * header.u : 0)
            width: shown ? words.implicitWidth : 0
            height: parent.height
            opacity: shown ? 1 : 0
            clip: true
            Behavior on width { enabled: !Theme.still && header.ready; NumberAnimation { duration: 240; easing: Curves.soft } }
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Row {
                id: words
                anchors.verticalCenter: parent.verticalCenter
                Label { text: "Bili-"; family: App.displayFont; px: 16 * header.u }
                Label { text: "Space"; color: Theme.accent; family: App.displayFont; px: 16 * header.u }
            }
        }
        Item {
            id: lane
            x: brand.x + brand.width + (brand.width > 0 ? 16 * header.u : 0) * Math.min(1, brand.width / Math.max(1, words.implicitWidth))
            width: left.width - x
            height: parent.height
            clip: true

            CategoryStrip {
                id: strip
                anchors.fill: parent
                target: back
                onPicked: name => header.openCategory(name)
                onChooseSettings: header.openSettings("categories")
            }
            Row {
                id: nav
                height: parent.height
                spacing: 4 * header.u
                property real slide: 0
                visible: opacity > 0
                transform: Translate { x: nav.slide * header.u }
                Repeater {
                    id: tabs
                    model: header.shownRoutes
                    NavItem {
                        required property var modelData
                        required property int index
                        objectName: "nav-" + modelData.id
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.text
                        current: header.route === modelData.id
                        settling: header.settling
                        nearHover: (tabs.itemAt(index - 1)?.hovered || tabs.itemAt(index + 1)?.hovered) ?? false
                        onClicked: current ? header.refresh() : header.go(modelData.id)
                    }
                }
            }
            // 当前页的下划线：从上一项滑过来；上一页不在导航里时，从中间长出来
            Rectangle {
                id: line
                readonly property int at: header.shownRoutes.findIndex(r => r.id === header.route)
                readonly property Item link: at >= 0 && tabs.count > at ? tabs.itemAt(at) : null
                property real middle: 0
                property real span: 0
                property int before: -1
                x: middle - span / 2 + nav.slide * header.u
                y: parent.height / 2 + 24 * header.u
                width: span
                height: 2 * header.u
                radius: 1 * header.u
                color: Theme.accent
                antialiasing: true
                opacity: link ? nav.opacity : 0
                function place(animate) {
                    glide.stop()
                    if (!link) { before = -1; return }
                    const to = link.x + link.width / 2, wide = link.width / 2
                    if (!animate || Theme.still) { middle = to; span = wide }
                    else if (before < 0) { middle = to; grow.from = 0; grow.to = wide; slide.from = to; slide.to = to; glide.restart() }
                    else { slide.from = middle; slide.to = to; grow.from = span; grow.to = wide; glide.restart() }
                    before = at
                }
                onLinkChanged: Qt.callLater(place, header.ready)
                // 从视频页出来时「首页」会重新出现，整排要重新排一次，排好以前量的位置是错的
                Connections {
                    target: line.link
                    function onXChanged() {
                        if (line.before !== line.at) return
                        const growing = glide.running
                        if (growing) line.before = -1
                        line.place(growing)
                    }
                }
                ParallelAnimation {
                    id: glide
                    NumberAnimation { id: slide; target: line; property: "middle"; duration: 420; easing: Curves.ease }
                    NumberAnimation { id: grow; target: line; property: "span"; duration: 420; easing: Curves.ease }
                }
            }
        }
    }
    // 视频链接：点一下复制，按住 Shift 点带上现在的时间
    Bounce {
        id: linker
        objectName: "videoLink"
        readonly property real room: left.x + left.width - (left.x + lane.x + nav.width) - 24 * header.u
        readonly property bool mini: Prefs.videoLinkCompact || room < 110 * header.u
        visible: Prefs.videoLinkButton && header.watching && !!header.link && !header.categories && room > 36 * header.u
        x: left.x + left.width - width - 6 * header.u
        y: (parent.height - 1 - height) / 2
        width: (mini ? 32 : Math.min(210, room / header.u, linkText.implicitWidth / header.u + 40)) * header.u; height: 32 * header.u
        tip: "点击复制链接 · Shift+点击复制当前时间点"
        readonly property color tone: hovered || header.copied ? Theme.accent : Theme.muted
        Plate { anchors.fill: parent; radius: 10 * header.u; color: linker.mini && !linker.hovered ? "transparent" : Theme.field }
        Icon { x: 8.5 * header.u; anchors.verticalCenter: parent.verticalCenter; size: 15 * header.u; name: header.copied ? "check" : "chain"; color: linker.tone }
        Label { id: linkText; visible: !linker.mini; x: 30 * header.u; width: parent.width - 38 * header.u; height: parent.height; elide: Text.ElideRight; text: header.copied || header.link.replace("https://www.", ""); family: header.copied ? Theme.font : "Consolas"; px: 12 * header.u; color: linker.tone }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: m => header.copyLink(!!(m.modifiers & Qt.ShiftModifier)) }
    }
    // 测试用：粉线的中点离当前那一项的中点多远
    function stripState() { return { strip: true, open: strip.open, busy: strip.busy, wide: Math.round(strip.width), nav: Math.round(nav.opacity * 100) / 100, words: strip.open || strip.busy ? strip.words() : [] } }
    readonly property string clockText: clock.visible ? clock.text : ""
    function lineOff() { return line.link && line.opacity > 0 ? Math.abs(line.middle - line.link.x - line.link.width / 2) : -1 }
    property bool ready: false
    Component.onCompleted: Qt.callLater(() => { line.place(false); ready = true })
    onUChanged: Qt.callLater(line.place, false)

    ParallelAnimation {
        id: navOut
        NumberAnimation { target: nav; property: "opacity"; to: 0; duration: Theme.still ? 1 : 180 / 1.14; easing: Curves.leave }
        NumberAnimation { target: nav; property: "slide"; to: Theme.still ? 0 : 12; duration: Theme.still ? 1 : 180 / 1.14; easing: Curves.leave }
    }
    Timer { id: navBack; onTriggered: { navOut.stop(); navIn.restart() } }
    ParallelAnimation {
        id: navIn
        NumberAnimation { target: nav; property: "opacity"; to: 1; duration: Theme.still ? 1 : 320 / 1.14; easing: Curves.ease }
        NumberAnimation { target: nav; property: "slide"; to: 0; duration: Theme.still ? 1 : 320 / 1.14; easing: Curves.ease }
    }

    // ---- 右边
    SearchBox {
        id: searchBox
        objectName: "search"
        visible: Prefs.headerSearch
        width: header.searchW
        x: right.x - width
        y: (parent.height - 1 - height) / 2
        room: Math.max(140, Math.min(640, (header.width - 48 * header.u - header.fixedRight - lane.x - nav.width - 64 * header.u) / header.u))
    }
    Row {
        id: right
        anchors { right: parent.right; rightMargin: 24 * header.u }
        height: parent.height - 1
        component Gap: Item { width: wide * header.u; height: 1; property real wide: 10 }

        // 插件放的按钮
        Repeater {
            model: Plugins.buttons
            Bounce {
                id: extra
                required property var modelData
                objectName: "plugin-" + modelData.plugin
                width: Math.max(30, extraText.implicitWidth / header.u + 16) * header.u; height: 30 * header.u
                anchors.verticalCenter: parent.verticalCenter
                grow: 1.08
                tip: modelData.title || modelData.text || ""
                onClicked: Plugins.press(modelData.plugin, modelData.call)
                Label { id: extraText; anchors.centerIn: parent; text: String(extra.modelData.text ?? "").slice(0, 12); px: 13 * header.u; color: extra.hovered ? Theme.accent : Theme.ink }
            }
        }
        Gap { visible: watch.visible }
        WatchLater { id: watch; objectName: "watchlater"; visible: Prefs.headerWatchlater; anchors.verticalCenter: parent.verticalCenter; onClicked: header.watchLater() }
        Gap { visible: favorites.visible; wide: watch.visible ? 5 : 10 }
        Favorites { id: favorites; objectName: "favorites"; visible: Prefs.headerFavorites; anchors.verticalCenter: parent.verticalCenter; open: header.favoritesOpen; onClicked: header.favoritesOpen = !header.favoritesOpen }
        Gap { visible: messages.visible; wide: watch.visible || favorites.visible ? 5 : 10 }
        Messages { id: messages; objectName: "messages"; visible: Prefs.headerMessages; anchors.verticalCenter: parent.verticalCenter; unread: Account.unread; dot: Account.unreadDot; onClicked: header.inbox() }
        Gap { visible: account.visible; wide: 14 }
        Bounce {
            id: account
            objectName: "account"
            visible: Prefs.headerAccount
            width: Account.signedIn ? 36 * header.u : who.implicitWidth + 22 * header.u
            height: (Account.signedIn ? 36 : 28) * header.u
            anchors.verticalCenter: parent.verticalCenter
            tip: Account.signedIn ? Account.me.name || "我的主页" : "登录"
            onClicked: Account.signedIn ? header.profile() : header.login()
            Spinner { id: spinner; hovered: account.hovered && Account.signedIn }
            Loader { anchors.fill: parent; active: Account.signedIn; sourceComponent: Avatar { u: header.u; turn: spinner.turn; speed: spinner.speed } }
            Shade { visible: !Account.signedIn; corner: 21 * header.u; blur: 8; offset: Qt.vector2d(0, 2); color: "#14000000" }
            Plate { visible: !Account.signedIn; anchors.fill: parent; radius: 21 * header.u; color: Theme.field }
            Label { id: who; visible: !Account.signedIn; anchors.centerIn: parent; text: "登录"; px: 12 * header.u; bold: true; color: account.hovered ? Theme.accent : Theme.ink; Behavior on color { ColorAnimation { duration: 160 } } }
        }
        Gap { visible: !lights.visible; wide: 34.7 }
        WindowButtons {
            visible: !lights.visible
            anchors.verticalCenter: parent.verticalCenter
            maximized: header.maximized
            onMinimize: header.minimize()
            onToggle: header.toggleMaximize()
            onClose: header.close()
        }
    }
}
