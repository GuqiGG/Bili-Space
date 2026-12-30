import QtQuick
import BiliSpace
import BiliSpace.Core

// 首页横幅下面那一排分区：动态、热门，两行分区加「更多」，右边专栏、直播这些。
// 每一档窗口宽度的列数、高度、字号都照网页；没有放下的收进「更多」
Item {
    id: bar
    property real margin: 60
    // 弹出来的小菜单放在这里，不会被下面的卡片盖住
    required property Item stage
    signal go(string route, var what)
    signal web(string url)

    readonly property int step: width < 1100 ? 0 : width < 1367 ? 1 : width < 1701 ? 2 : width < 2200 ? 3 : 4
    readonly property int tall: step < 3 ? 28 : 32
    readonly property int px: step < 2 ? 13 : step < 4 ? 14 : 15
    readonly property int disc: step < 2 ? 40 : 46
    readonly property int apart: [10, 16, 24, 24, 32][step]
    readonly property int side: (Tongue.foreign ? 110 : 0) + [168, 230, 240, 258, 258][step]
    readonly property int away: step < 2 ? 20 : 30
    readonly property real middle: width - margin * 2 - (disc + apart) * 2 - away - side
    // 网页最窄只管到一千一，再窄就少放几列，不把字挤没
    readonly property int columns: Math.max(3, Math.min([9, 9, 11, 12, 14][step], Math.floor((middle + 10) / (Tongue.foreign ? 108 : 70))))
    readonly property int room: columns * 2 - 1
    height: [100, 100, 110, 120, 130][step]

    readonly property var parts: name => [{ text: "新番时间表", route: "channel", what: { name: name, part: "week" } }, { text: name === "anime" ? "番剧索引" : "国产动画索引", route: "channel", what: { name: name, part: "index" } }]
    readonly property var all: [["番剧", "anime"], ["电影", "movie"], ["国创", "guochuang"], ["电视剧", "tv"], ["综艺", "variety"], ["纪录片", "documentary"]].map(c => ({ text: c[0], route: "channel", what: { name: c[1] }, sub: c[1] === "anime" || c[1] === "guochuang" ? parts(c[1]) : [] }))
        .concat([["动画", 1005], ["游戏", 1008], ["鬼畜", 1007], ["音乐", 1003], ["舞蹈", 1004], ["影视", 1001], ["娱乐", 1002], ["知识", 1010], ["科技数码", 1012], ["资讯", 1009], ["美食", 1020], ["小剧场", 1021], ["汽车", 1013], ["时尚美妆", 1014], ["体育运动", 1018], ["动物", 1024], ["vlog", 1029], ["绘画", 1006], ["人工智能", 1011], ["家装房产", 1015], ["户外", 1016], ["健身", 1017], ["手工", 1019], ["旅游出行", 1022], ["三农", 1023], ["亲子", 1025], ["健康", 1026], ["情感", 1027], ["生活兴趣", 1030], ["生活经验", 1031]].map(z => ({ text: z[0], route: "zone", what: { id: z[1] }, sub: [] })))
        .concat([{ text: "Toy", url: "https://www.bilibili.com/btoy/square/", sub: [] }, { text: "公益", url: "https://love.bilibili.com", sub: [] }, { text: "超高清", url: "https://www.bilibili.com/blackboard/era/Vp41b8bsU9Wkog3X.html", sub: [] }])
    readonly property var lives: [["全部", 0], ["网游", 2], ["手游", 3], ["单机", 6], ["娱乐", 1], ["电台", 5], ["虚拟", 9], ["生活", 10], ["知识", 11], ["赛事", 13], ["聊天室", 14], ["互动玩法", 15]].map(a => ({ text: a[0], route: "live", what: a[1] ? { area: a[1] } : {} }))
    readonly property var lessons: [["通识科普", 95], ["兴趣生活", 94], ["语言学习", 93], ["考研", 88], ["考试考证", 87], ["影视·创作", 164], ["IT互联网", 89], ["职业职场", 92], ["个人成长", 181]].map(c => ({ text: c[0], url: "https://www.bilibili.com/cheese/category?first=" + c[1] })).concat([{ text: "我的课程", url: "https://www.bilibili.com/cheese/mine/list" }])
    readonly property var others: [{ text: "专栏", icon: "sideRead", url: "https://www.bilibili.com/read/home/", sub: [] }, { text: "直播", icon: "sideLive", route: "live", what: {}, sub: lives },
        { text: "活动", icon: "sideFlag", url: "https://www.bilibili.com/blackboard/activity-list.html", sub: [] }, { text: "课堂", icon: "sideClass", url: "https://www.bilibili.com/cheese/", sub: lessons },
        { text: "社区中心", icon: "sideTalk", url: "https://www.bilibili.com/blackboard/activity-5zJxM3spoS.html", sub: [] }, { text: "新歌热榜", icon: "sideMusic", url: "https://music.bilibili.com/pc/music-center/", sub: [] }]
    function open(one) { menu.open = false; if (one.route) bar.go(one.route, one.what); else bar.web(one.url) }
    // 两三个字的名字拉开一点，和网页一样
    function gap(text) { return !Tongue.foreign && /^[一-龥]{2,3}$/.test(text) ? 2 : 0 }
    component Tint: ColorAnimation { duration: Theme.still ? 0 : 300 }

    Row {
        id: discs
        x: bar.margin; anchors.verticalCenter: parent.verticalCenter
        spacing: bar.apart
        Repeater {
            model: [{ text: "动态", icon: "windmill", color: "#ff9212", over: "#ff9e2c", route: "dynamic", what: {} }, { text: "热门", icon: "flame", color: "#f07775", over: "#f38e8c", route: "zone", what: { id: "hot" } }]
            Item {
                id: round
                required property var modelData
                objectName: "bar-" + modelData.text
                width: bar.disc; height: bar.disc + 6 + (bar.step < 2 ? 18 : 20)
                Rectangle {
                    width: bar.disc; height: bar.disc; radius: width / 2
                    color: onRound.hovered ? round.modelData.over : round.modelData.color
                    Behavior on color { Tint {} }
                    Icon { anchors.centerIn: parent; size: 25; name: round.modelData.icon; color: "white" }
                }
                Label { anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter } height: bar.step < 2 ? 18 : 20; text: round.modelData.text; px: bar.px; color: Theme.text1 }
                HoverHandler { id: onRound; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: bar.open(round.modelData) }
            }
        }
    }
    Item {
        id: cells
        readonly property real cell: (bar.middle - (bar.columns - 1) * 10) / bar.columns
        x: bar.margin + (bar.disc + bar.apart) * 2
        width: bar.middle; height: bar.tall * 2 + 10
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            // 最后一格是「更多」
            model: bar.all.slice(0, bar.room).concat([{ text: "更多", more: true, sub: bar.all.slice(bar.room) }])
            Rectangle {
                id: cell
                required property var modelData
                required property int index
                readonly property bool more: !!modelData.more
                readonly property bool lit: over.hovered || menu.open && menu.owner === cell
                objectName: "bar-" + modelData.text
                x: Math.floor(index / 2) * (cells.cell + 10); y: index % 2 * (bar.tall + 10)
                width: cells.cell; height: bar.tall; radius: 6
                border { width: 1; color: Theme.dark ? "#232527" : "#f1f2f3" }
                color: lit ? (Theme.dark ? "#2f3134" : "#e3e5e7") : (Theme.dark ? "#1e2022" : "#f6f7f8")
                Behavior on color { Tint {} }
                Row {
                    anchors.centerIn: parent
                    spacing: 5
                    Label { height: bar.tall; width: Math.min(implicitWidth, cells.cell - (cell.more ? 26 : 8)); elide: Text.ElideRight; text: cell.modelData.text; px: bar.px; tracking: cell.more ? 0 : bar.gap(text); color: cell.lit ? Theme.text1 : Theme.text2; Behavior on color { Tint {} } }
                    Icon { visible: cell.more; anchors.verticalCenter: parent.verticalCenter; size: 12; name: "chevron"; color: cell.lit ? Theme.text1 : Theme.text2; rotation: menu.open && menu.owner === cell ? 180 : 0; Behavior on rotation { NumberAnimation { duration: Theme.still ? 0 : 300 } } }
                }
                HoverHandler { id: over; cursorShape: cell.more ? Qt.ArrowCursor : Qt.PointingHandCursor; onHoveredChanged: menu.over(cell, hovered, cell.modelData.sub, cell.more ? [4, 4, 4, 3, 2][bar.step] : 1) }
                Tap { onTapped: if (!cell.more) bar.open(cell.modelData) }
            }
        }
    }
    Item {
        id: rest
        x: bar.width - bar.margin - bar.side
        width: bar.side; height: cells.height
        anchors.verticalCenter: parent.verticalCenter
        Rectangle { width: 1; height: parent.height; color: Theme.edge }
        // 三列按字数分，剩下的宽度平分
        readonly property real icon: bar.step ? 24 : 0
        readonly property real extra: (bar.side - 22 - 8 - icon * 3 - 28 * 2 - 52) / 3
        readonly property real third: (bar.side - 22) / 3
        readonly property var from: Tongue.foreign ? [22, 22 + third, 22 + third * 2] : [22, 22 + icon + 28 + extra + 4, 22 + (icon + 28 + extra + 4) * 2]
        Repeater {
            model: bar.others
            Item {
                id: link
                required property var modelData
                required property int index
                readonly property bool lit: onLink.hovered || menu.open && menu.owner === link
                objectName: "bar-" + modelData.text
                x: rest.from[Math.floor(index / 2)]; y: index % 2 * (bar.tall + 10)
                width: Tongue.foreign ? rest.third - 6 : rest.icon + (index < 4 ? 28 : 52) + rest.extra; height: bar.tall
                Icon { visible: bar.step > 0; anchors.verticalCenter: parent.verticalCenter; size: 20; name: link.modelData.icon; color: Theme.dark ? "#61666d" : "#9499a0" }
                Label { x: rest.icon; width: parent.width - rest.icon; elide: Text.ElideRight; height: parent.height; text: link.modelData.text; px: 13; tracking: bar.gap(text); color: link.lit ? Theme.blue : Theme.text2; Behavior on color { Tint {} } }
                HoverHandler { id: onLink; cursorShape: Qt.PointingHandCursor; onHoveredChanged: menu.over(link, hovered, link.modelData.sub, 1) }
                Tap { onTapped: bar.open(link.modelData) }
            }
        }
    }

    // 悬停弹出来的小菜单：一行，「更多」是几行竖着排
    Item {
        id: menu
        parent: bar.stage
        z: 6
        property bool open: false
        property Item owner: null
        property var items: []
        property int lines: 1
        property point at
        // 鼠标还在按钮上
        property bool held: false
        function over(item, on, sub, rows) {
            if (!sub.length) { if (on) { open = false; owner = null } return }
            if (!on) { if (owner === item) { held = false; leave.restart() } return }
            held = true
            // 一行放不下就分两行
            owner = item; items = sub; lines = rows === 1 && sub.length * 90 > bar.stage.width ? 2 : rows
            const p = item.mapToItem(bar.stage, item.width / 2, item.height)
            at = Qt.point(p.x, p.y)
            open = true
        }
        function drop() { open = false }
        Timer { id: leave; interval: 200; onTriggered: if (!menu.held && !within.hovered) menu.open = false }
        width: table.width + 32; height: table.height + 16
        x: Math.max(8, Math.min(bar.stage.width - width - 8, at.x - width / 2)); y: at.y + 6 - (1 - opacity) * 5
        opacity: open ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 300; easing: Curves.ease } }
        // 菜单和按钮之间的缝也算在里面，鼠标走过去不会断
        HoverHandler { id: within; margin: 7; enabled: menu.open; onHoveredChanged: if (!hovered) leave.restart() }
        Shade { corner: 8; blur: 30; color: Theme.dark ? "#80000000" : "#2e000000" }
        Plate { anchors.fill: parent; radius: 8; plain: true; color: Theme.dark ? "#242628" : "#ffffff" }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }
        Grid {
            id: table
            x: 16; y: 8
            rows: menu.lines
            flow: menu.lines > 1 ? Grid.TopToBottom : Grid.LeftToRight
            columnSpacing: menu.lines > 1 ? 0 : 8
            Repeater {
                model: menu.items
                Item {
                    id: choice
                    required property var modelData
                    objectName: "sub-" + modelData.text
                    width: Math.max(64, word.implicitWidth + 12); height: 32
                    Rectangle { anchors.fill: parent; radius: 4; color: Theme.dark ? "#2f3134" : "#e3e5e7"; opacity: onChoice.hovered ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 300 } } }
                    Label { id: word; x: 6; height: 32; text: choice.modelData.text; px: 13; color: Theme.text1 }
                    HoverHandler { id: onChoice; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: bar.open(choice.modelData) }
                }
            }
        }
    }
    function drop() { menu.drop() }
    onVisibleChanged: if (!visible) drop()
    function state() { return { bar: true, shown: visible, height: height, columns: columns, cell: cells.cell, cells: bar.all.slice(0, room).map(c => c.text), open: menu.open, items: menu.open ? menu.items.map(i => i.text) : [], lines: menu.lines, menu: [menu.x, menu.y, menu.width, menu.height] } }
}
