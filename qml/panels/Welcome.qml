import QtQuick
import BiliSpace
import BiliSpace.Core

// 第一次打开的引导：一页问一件事，选了马上生效。随时能跳过
FocusScope {
    id: tour
    property bool open: false
    property int step: 0
    property int way: 1
    signal more
    signal closed
    // kind：pick 几个里选一个，many 能开好几个，tint 颜色，size 拖动条
    readonly property var pages: [
        { brow: "欢迎", title: "欢迎使用 Bili-Space", text: "一个更安静、更顺手的 B 站桌面客户端。花半分钟，把它调成你喜欢的样子。", kind: "hello" },
        { brow: "主题", title: "选一个主题", text: "深色看久了不累眼，浅色更清爽。跟随系统会随系统的设置自动切换。", kind: "pick", key: "theme", list: [["light", "浅色", "sketch"], ["dark", "深色", "sketch"], ["system", "跟随系统", "sketch"]] },
        { brow: "强调色", title: "挑一个强调色", text: "按钮、进度条、选中的标签和开关都会用它。", kind: "tint", list: [["#fb7299", "B站粉"], ["#00aeec", "天蓝"], ["#20b486", "青绿"], ["#8b6cf5", "藕紫"], ["#ff8a3d", "橘橙"], ["#e5484d", "朱红"]] },
        { brow: "字体", title: "选一种字体", text: "抖音美好体更圆润耐看，系统字体更紧凑。", kind: "pick", key: "font", list: [[true, "抖音美好体", "font"], [false, "系统字体", "font"]] },
        { brow: "动效", title: "按钮要不要弹一下", text: "弹性按钮会在鼠标移上去时轻轻弹一下。把鼠标放到左边的按钮上试试。", kind: "pick", key: "experimentalBounce", list: [[true, "弹性", "bounce"], [false, "安静", "bounce"]] },
        { brow: "顶栏", title: "顶栏放哪些按钮", text: "点一下切换显示或隐藏，以后在「设置 → 顶栏」里还能调。", kind: "many", list: [["headerHome", "首页"], ["headerSwipe", "精选"], ["headerDynamic", "动态"], ["headerHistory", "历史"], ["headerBrand", "显示 Logo"], ["headerSearch", "搜索栏"], ["headerFavorites", "收藏夹按钮"], ["headerWatchlater", "稍后再看按钮"], ["headerMessages", "消息按钮"], ["headerUpload", "投稿按钮"], ["headerAccount", "头像 / 登录入口"], ["headerBack", "分区展开入口"]] },
        { brow: "首页", title: "首页每行放几个视频", text: "自动会随窗口宽度变化；固定数量时，窗口变宽也至少放这么多。", kind: "pick", key: "feedColumns", list: [[0, "自动", "grid"], [4, "4 个", "grid"], [5, "5 个", "grid"], [6, "6 个", "grid"]] },
        { brow: "页面缩放", title: "界面大一点还是小一点", text: "整个界面放大或缩小。最大化和全屏时还会自动放大，这里调的是基础大小。", kind: "size", key: "zoom", from: 75, to: 150 },
        { brow: "字号", title: "设置界面的字号", text: "觉得设置里的字太小就拉大一点，只影响设置窗口。", kind: "size", key: "settingsZoom", from: 80, to: 160 },
        { brow: "声音", title: "让每个视频音量差不多", text: "声音平衡会把特别响和特别小声的视频拉到接近的音量，切换视频不用再调音量。", kind: "pick", key: "soundBalance", list: [[true, "开启平衡", "wave"], [false, "保持原声", "wave"]] },
        { brow: "视频坞", title: "点开的视频放在哪", text: "放进视频坞，可以边看边逛，在几个视频之间切换；也可以像网页版一样，直接在当前页面播放。", kind: "pick", key: "videoDock", list: [[true, "放进视频坞", "tiles"], [false, "在当前页面播放", "playFull"]] },
        { brow: "评论树", title: "回复要不要排成树", text: "评论树把每条回复放到它回复的那条下面，往里缩一级，用线连起来，能看出谁在回复谁。", kind: "pick", key: "commentTree", list: [[true, "评论树", "topic"], [false, "平铺一列", "lines"]] },
        { brow: "推荐", title: "首页推荐筛一遍", text: "点一下打开或关掉。更多条件，比如最低播放量和屏蔽词，在首页左下角的过滤按钮里。", kind: "many", list: [["feedOnlyFollow", "只看关注"], ["feedHideWatched", "不推荐看过的"], ["watchedBadge", "标记看过的视频"]] },
        { brow: "首页预加载", title: "鼠标停一下就先打开", text: "鼠标停在首页的视频上时，后台先把它打开，点进去马上就能播。会多用一点流量。", kind: "pick", key: "homePreload", list: [[true, "先打开", "bolt"], [false, "点了再打开", "clock"]] },
        { brow: "跳过恰饭", title: "自动跳过广告片段", text: "播到 UP 主的恰饭片段时自动跳过，跳过后可以点「撤销」看回去。只发送视频编号哈希的前 4 位。", kind: "pick", key: "sponsorCommunityLookup", list: [[true, "自动跳过", "skip"], [false, "照常播放", "playFull"]] },
        { brow: "省内存", title: "内存紧的话省着用", text: "不提前准备视频页，最多同时留下 3 个视频，所以打开视频会慢一点。", kind: "pick", key: "memorySaver", list: [[true, "省内存", "circuit"], [false, "打开更快", "bolt"]] },
        { brow: "关闭窗口", title: "点关闭按钮时", text: "最小化到托盘可以继续在后台收到消息和更新；直接退出会完全关掉客户端。", kind: "pick", key: "closeAction", list: [["tray", "最小化到托盘", "chevron"], ["exit", "直接退出", "winClose"]] },
        { brow: "完成", title: "一切就绪", text: "更多选项都在设置里，按外观、首页、播放、视频页分好了组，慢慢调。", kind: "done" }
    ].filter(p => !p.key || Prefs[p.key] !== undefined)
    readonly property int last: pages.length - 1
    readonly property real wide: Math.min(940, width - 48)
    readonly property real tall: Math.min(600, height - 48)
    anchors.fill: parent
    visible: dim.opacity > 0
    enabled: open
    onOpenChanged: if (open) { step = 0; forceActiveFocus() } else { Prefs.onboardingSeen = true; closed() }
    function go(n) { if (n < 0 || n > last || n === step) return; way = n > step ? 1 : -1; step = n }
    function on(key, value) { return Prefs[key] === value }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) open = false
        else if (event.key === Qt.Key_Right || event.key === Qt.Key_Return) { if (step < last) go(step + 1); else open = false }
        else if (event.key === Qt.Key_Left) go(step - 1)
        event.accepted = true
    }
    Rectangle { id: dim; anchors.fill: parent; color: "#b30a0a0e"; opacity: tour.open ? 1 : 0; Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: tour.open ? 260 : 700; easing: Curves.ease } } }
    MouseArea { anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }

    component Key: Item {
        id: key
        property string text
        property bool strong: false
        signal picked
        width: word.implicitWidth + 40; height: 40
        scale: press.pressed ? .97 : 1
        Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 160; easing: Curves.quick } }
        Plate { anchors.fill: parent; radius: 10; color: key.strong ? hot.hovered ? Theme.mix("#ffffff", Theme.accent, .12) : Theme.accent : hot.hovered ? Theme.field : Qt.alpha(Theme.field, .7); Behavior on color { ColorAnimation { duration: 200 } } }
        Label { id: word; anchors.centerIn: parent; text: key.text; px: 14; bold: true; color: key.strong ? "white" : Theme.ink }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { id: press; onTapped: key.picked() }
    }
    // 选项卡片上面那幅小画
    component Art: Item {
        id: art
        property string kind
        property var value
        property bool lit: false
        property bool hot: false
        Plate { anchors.fill: parent; radius: 10; color: art.kind === "sketch" ? art.value === "light" ? "#f6f7f8" : "#17181a" : Theme.field; clip: true }
        // 主题
        Item {
            visible: art.kind === "sketch"; anchors.fill: parent; clip: true
            Rectangle { visible: art.value === "system"; x: parent.width / 2; width: parent.width / 2 - 1; height: parent.height; radius: 10; color: "#f6f7f8" }
            Repeater { model: 2; Rectangle { required property int index; readonly property bool pale: art.value === "light" || art.value === "system" && index === 1; x: art.width * (index ? .54 : .08); y: art.height * .3; width: art.width * .38; height: art.height * .3; radius: 4; color: pale ? "#dfe2e6" : "#33353a" } }
            Rectangle { x: art.width * .08; y: art.height * .11; width: art.width * .3; height: art.height * .08; radius: 3; color: Theme.accent }
        }
        Text { visible: art.kind === "font"; anchors.centerIn: parent; textFormat: Text.PlainText; text: "看视频\n更舒服"; horizontalAlignment: Text.AlignHCenter; font.family: art.value ? App.displayFont : "Microsoft YaHei UI"; font.pixelSize: Math.max(14, art.width * .15); font.bold: true; lineHeight: 1.2; color: Theme.ink }
        Item {
            id: toy; visible: art.kind === "bounce"; anchors.centerIn: parent; width: hint.implicitWidth + 44; height: 36
            property real kick: 1
            scale: kick
            SequentialAnimation { id: jump; NumberAnimation { target: toy; property: "kick"; to: 1.12; duration: 150; easing.type: Easing.OutQuad } NumberAnimation { target: toy; property: "kick"; to: 1; duration: 520; easing: Curves.spring } }
            Connections { target: art; function onHotChanged() { if (art.hot && art.value && !Theme.still) jump.restart() } }
            Plate { anchors.fill: parent; radius: 10; color: Theme.accent }
            Label { id: hint; anchors.centerIn: parent; text: "移上来"; px: 14; bold: true; color: "white" }
        }
        Grid {
            readonly property int n: art.kind === "grid" && art.value ? art.value : 4
            visible: art.kind === "grid"; anchors.centerIn: parent; columns: n; spacing: 4
            Repeater { model: art.kind === "grid" ? parent.n * 2 : 0; Rectangle { width: (art.width - 20 - 4 * (parent.n - 1)) / parent.n; height: width * .7; radius: 3; color: art.lit ? Qt.alpha(Theme.accent, .55) : Theme.line } }
        }
        Row {
            visible: art.kind === "wave"; anchors.centerIn: parent; spacing: 7
            Repeater { model: [.35, .9, .5, 1, .28]; Rectangle { required property real modelData; anchors.verticalCenter: parent.verticalCenter; width: 9; height: art.height * .6 * (art.value ? .6 : modelData); radius: 4.5; color: art.lit ? Theme.accent : Theme.muted } }
        }
        Icon { visible: !["sketch", "font", "bounce", "grid", "wave"].includes(art.kind); anchors.centerIn: parent; size: Math.min(48, art.height * .42); name: visible ? art.kind : ""; color: art.lit ? Theme.accent : Theme.muted }
    }

    Item {
        id: card
        anchors.centerIn: parent
        width: tour.wide; height: tour.tall
        opacity: tour.open ? 1 : 0
        scale: tour.open || Theme.still ? 1 : .96
        Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 260 } }
        Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 440; easing: Curves.ease } }
        Shade { corner: 20; blur: 80; offset: Qt.vector2d(0, 26); color: "#8c000000" }
        Plate { anchors.fill: parent; radius: 20; color: Theme.bg }
        Row {
            x: 32; y: 28; spacing: 6
            Repeater { model: tour.pages.length; Rectangle { required property int index; width: index <= tour.step ? 30 : 20; height: 4; radius: 2; color: index <= tour.step ? Theme.accent : Theme.line; Behavior on width { enabled: !Theme.still; NumberAnimation { duration: 420; easing: Curves.ease } } Behavior on color { ColorAnimation { duration: 360 } } } }
        }
        Item {
            id: hall
            x: 32; y: 52; width: parent.width - 64; height: parent.height - 52 - 84; clip: true
            Repeater {
                model: tour.pages
                Item {
                    id: leaf
                    required property var modelData
                    required property int index
                    readonly property bool here: index === tour.step
                    readonly property bool ends: modelData.kind === "done"
                    readonly property bool stacked: hall.width < 640
                    readonly property real left_: ends ? 0 : stacked ? 0 : hall.width * .4 + 20
                    readonly property real room: hall.width - left_
                    width: hall.width; height: hall.height
                    x: here ? 0 : (index < tour.step ? -1 : 1) * 46
                    opacity: here ? 1 : 0
                    visible: opacity > 0; enabled: here
                    Behavior on x { enabled: !Theme.still; NumberAnimation { duration: 420; easing: Curves.ease } }
                    Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: leaf.here ? 300 : 160 } }
                    Column {
                        id: talk
                        width: leaf.ends ? Math.min(420, parent.width) : leaf.stacked ? parent.width : hall.width * .4 - 20
                        x: leaf.ends ? (parent.width - width) / 2 : 0
                        y: leaf.stacked && !leaf.ends ? 8 : (parent.height - height) / 2
                        spacing: 10
                        Item { visible: leaf.ends; width: parent.width; height: 86; Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 68; height: 68; radius: 34; antialiasing: true; color: Theme.accent; scale: leaf.here || Theme.still ? 1 : .6; Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 700; easing: Curves.spring } } Icon { anchors.centerIn: parent; size: 34; name: "check"; color: "white" } } }
                        Label { width: parent.width; horizontalAlignment: leaf.ends ? Text.AlignHCenter : Text.AlignLeft; text: leaf.modelData.brow; px: 12; bold: true; color: Theme.accent }
                        Label { width: parent.width; horizontalAlignment: leaf.ends ? Text.AlignHCenter : Text.AlignLeft; wrapMode: Text.Wrap; text: leaf.modelData.title; px: 28; line: 36; bold: true }
                        Label { width: parent.width; horizontalAlignment: leaf.ends ? Text.AlignHCenter : Text.AlignLeft; wrapMode: Text.Wrap; text: leaf.modelData.text; px: 15; line: 26; color: Theme.muted }
                    }
                    // 右边
                    Item {
                        visible: !leaf.ends
                        x: leaf.left_; y: leaf.stacked ? talk.height + 28 : 0
                        width: leaf.room; height: parent.height - y
                        Image { visible: leaf.modelData.kind === "hello"; anchors.centerIn: parent; width: Math.min(180, parent.width * .5); height: width; source: visible ? "qrc:/qt/qml/BiliSpace/assets/branding/bili-space-512.png" : ""; sourceSize: Qt.size(360, 360); mipmap: true }
                        Row {
                            id: options
                            visible: leaf.modelData.kind === "pick"
                            readonly property int n: leaf.modelData.kind === "pick" ? leaf.modelData.list.length : 1
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 14
                            Repeater {
                                model: options.visible ? leaf.modelData.list : []
                                Item {
                                    id: option
                                    required property var modelData
                                    readonly property bool on: tour.on(leaf.modelData.key, modelData[0])
                                    objectName: "tour-" + leaf.modelData.key + "-" + modelData[0]
                                    width: (leaf.room - 14 * (options.n - 1) - 4) / options.n; height: art_.height + 62
                                    scale: poke.pressed ? .98 : 1
                                    Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 240; easing: Curves.ease } }
                                    Shade { corner: 16; blur: 20; offset: Qt.vector2d(0, 6); color: "#1a000000" }
                                    Plate { anchors.fill: parent; radius: 16; color: option.on ? Theme.mix(Theme.accent, Theme.bg, .16) : Theme.mix(Theme.field, Theme.bg, over.hovered ? 1 : .55); Behavior on color { ColorAnimation { duration: 240 } } }
                                    Art { id: art_; x: 14; y: 14; width: parent.width - 28; height: Math.min(width * .75, 170); kind: option.modelData[2]; value: option.modelData[0]; lit: option.on; hot: over.hovered }
                                    Label { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 } width: Math.min(implicitWidth, parent.width - 12); elide: Text.ElideRight; text: option.modelData[1]; px: 14; bold: true; color: option.on ? Theme.accent : Theme.ink }
                                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                                    Tap { id: poke; onTapped: Prefs[leaf.modelData.key] = option.modelData[0] }
                                }
                            }
                        }
                        Flow {
                            visible: leaf.modelData.kind === "many"
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width; spacing: 10
                            Repeater {
                                model: leaf.modelData.kind === "many" ? leaf.modelData.list : []
                                Item {
                                    id: chip
                                    required property var modelData
                                    readonly property bool on: Prefs[modelData[0]] === true
                                    objectName: "tour-" + modelData[0]
                                    width: said.implicitWidth + 32; height: 40
                                    Plate { anchors.fill: parent; radius: 20; color: chip.on ? Theme.mix(Theme.accent, Theme.bg, .18) : Theme.mix(Theme.field, Theme.bg, tip.hovered ? 1 : .55); Behavior on color { ColorAnimation { duration: 240 } } }
                                    Label { id: said; anchors.centerIn: parent; text: chip.modelData[1]; px: 14; color: chip.on ? Theme.accent : Theme.muted }
                                    HoverHandler { id: tip; cursorShape: Qt.PointingHandCursor }
                                    Tap { onTapped: Prefs[chip.modelData[0]] = !chip.on }
                                }
                            }
                        }
                        Row {
                            visible: leaf.modelData.kind === "tint"
                            anchors.centerIn: parent; spacing: 18
                            Repeater {
                                model: leaf.modelData.kind === "tint" ? leaf.modelData.list : []
                                Item {
                                    id: drop
                                    required property var modelData
                                    readonly property bool on: String(Prefs.accent).toLowerCase() === modelData[0]
                                    objectName: "tour-tint-" + modelData[0].slice(1)
                                    width: 44; height: 66
                                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: -5; width: 46; height: 46; radius: 23; antialiasing: true; color: drop.modelData[0]; opacity: drop.on ? .35 : 0; Behavior on opacity { NumberAnimation { duration: 240 } } }
                                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 36; height: 36; radius: 18; antialiasing: true; color: drop.modelData[0]; scale: wet.hovered && !Theme.still ? 1.08 : 1; Behavior on scale { NumberAnimation { duration: 240; easing: Curves.ease } } }
                                    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 48; text: drop.modelData[1]; px: 12; color: drop.on ? Theme.ink : Theme.muted }
                                    HoverHandler { id: wet; cursorShape: Qt.PointingHandCursor }
                                    Tap { onTapped: { Prefs.accent = drop.modelData[0]; Prefs.progressColor = drop.modelData[0] } }
                                }
                            }
                        }
                        Item {
                            visible: leaf.modelData.kind === "size"
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width; height: 150
                            Item {
                                id: sample
                                readonly property real k: dial.value / 100
                                width: parent.width; height: 100; clip: true
                                Plate { anchors.fill: parent; radius: 16; color: Theme.mix(Theme.field, Theme.bg, .55) }
                                Label { x: 24; y: 50 - height; text: leaf.modelData.key === "zoom" ? "【4K】城市夜景延时摄影" : "弹性按钮"; px: Math.round(120 * sample.k) / 8; line: Math.round(176 * sample.k) / 8; bold: true }
                                Label { x: 24; y: 54; text: leaf.modelData.key === "zoom" ? "UP 主 · 3.2 万播放 · 2 小时前" : "鼠标移到客户端按钮上时轻轻弹一下"; px: Math.round(96 * sample.k) / 8; line: Math.round(144 * sample.k) / 8; color: Theme.muted }
                            }
                            Label { y: 120; height: 20; text: "小"; px: 13; color: Theme.muted }
                            // 松手才换，不然拖的时候整个界面跟着变，手底下的滑块会跑
                            Slider {
                                id: dial
                                property real held: -1
                                x: 26; y: 122; width: parent.width - 116
                                from: leaf.modelData.from ?? 0; to: leaf.modelData.to ?? 1; step: 5
                                value: held >= 0 ? held : leaf.modelData.kind === "size" ? Number(Prefs[leaf.modelData.key]) : 100; name: leaf.modelData.brow
                                onMoved: v => { held = v; settle.restart() }
                                Timer { id: settle; interval: 350; onTriggered: { Prefs[leaf.modelData.key] = dial.held; dial.held = -1 } }
                            }
                            Label { x: parent.width - 82; y: 120; height: 20; text: "大"; px: 13; color: Theme.muted }
                            Label { x: parent.width - 52; y: 120; height: 20; raw: true; text: Math.round(dial.value) + "%"; px: 13; bold: true }
                        }
                    }
                }
            }
        }
        Key { objectName: "tourSkip"; visible: tour.step < tour.last; x: 32; anchors { bottom: parent.bottom; bottomMargin: 24 } text: "跳过"; onPicked: tour.open = false }
        Row {
            anchors { right: parent.right; rightMargin: 32; bottom: parent.bottom; bottomMargin: 24 }
            spacing: 10
            Key { objectName: "tourBack"; visible: tour.step > 0; text: "上一步"; onPicked: tour.go(tour.step - 1) }
            Key { objectName: "tourDone"; visible: tour.step === tour.last; text: "开始使用"; onPicked: tour.open = false }
            Key { objectName: "tourNext"; strong: true; text: tour.step === 0 ? "开始设置" : tour.step === tour.last ? "打开设置" : "下一步"; onPicked: if (tour.step < tour.last) tour.go(tour.step + 1); else { tour.open = false; tour.more() } }
        }
    }
}
