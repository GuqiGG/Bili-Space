import QtQuick
import BiliSpace
import BiliSpace.Core

// 客户端设置。页面、分组、文字和选项都来自 assets/settings.json
Item {
    id: dialog
    property bool open: false
    property string page: "appearance"
    property real z1: Theme.zoom
    property var values: ({})
    signal action(string id)
    readonly property real offset: scroll.contentY
    signal login
    readonly property var pages: App.pages.filter(p => p.id !== "developer" || Prefs.devMode)
    readonly property var current: pages.find(p => p.id === dialog.page) || pages[0]
    // 扩展页排得更紧
    readonly property bool wide: page === "plugins"
    readonly property bool compact: box.width < 640 * z1

    visible: open
    onOpenChanged: if (open) { query.text = ""; Qt.callLater(() => { pill.jump(); shut.forceActiveFocus() }) }
    Keys.onEscapePressed: { if (query.text) query.text = ""; else dialog.open = false }

    function show(id) {
        if (id && pages.some(p => p.id === id)) dialog.page = id
        dialog.open = true
    }
    function shop() { if (wares.item) wares.item.at = 1 }
    function reveal(id, key) {
        dialog.page = id
        query.text = ""
        Qt.callLater(() => {
            const hit = rows.find(key)
            if (!hit) return
            const y = hit.mapToItem(content, 0, 0).y
            scroll.glide(y - (scroll.height - hit.height) / 2, 420)
            hit.flash()
        })
    }

    Rectangle { anchors.fill: parent; color: "#8008080c" }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: dialog.open = false; onWheel: wheel => wheel.accepted = true }

    Item {
        id: box
        objectName: "settingsBox"
        property real wide: 0
        property real tall: 0
        anchors.centerIn: parent
        width: Math.min(wide || 940, parent.width - 80)
        height: Math.min(tall || 660, parent.height - 80)

        Shade { corner: 27; blur: 90; offset: Qt.vector2d(0, 30); color: Theme.dark ? "#8c000000" : "#2e000000" }
        Shade { corner: 27; blur: 24; offset: Qt.vector2d(0, 8); color: Theme.dark ? "#40000000" : "#1a000000" }
        Plate { anchors.fill: parent; radius: 27; color: Theme.sheen(Theme.bg) }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

        // ---- 侧栏
        Item {
            id: aside
            width: 232 * dialog.z1
            height: parent.height
            clip: true
            Plate { anchors.fill: parent; radius: 27; topRight: 0; bottomRight: 0; color: Theme.mix(Theme.panel, Theme.bg, .92) }
            Rectangle {
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: 10
                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "#10000000" } }
            }
            Label { x: 20 * dialog.z1; y: 22 * dialog.z1; text: "客户端设置"; bold: true; px: 18 * dialog.z1; tracking: -.2 * dialog.z1 }

            Item {
                id: field
                x: 16 * dialog.z1; y: 59.2 * dialog.z1
                width: 200 * dialog.z1; height: 22.3 * dialog.z1
                Shade { corner: 13.5 * dialog.z1; blur: Theme.liftBlur; offset: Qt.vector2d(0, 3); color: Theme.lift }
                Plate { anchors.fill: parent; radius: 13.5 * dialog.z1; color: Theme.sheen(Theme.field); borderColor: Theme.accent; borderWidth: query.editing ? 2 : 0 }
                TextLine {
                    id: query
                    objectName: "settingsQuery"
                    name: "settingsQueryInput"
                    anchors { fill: parent; leftMargin: 12.8 * dialog.z1; rightMargin: 12 * dialog.z1 }
                    px: 13 * dialog.z1
                    hint: "搜索设置"
                    onEscaped: { if (text) text = ""; else dialog.open = false }
                }
            }

            Smooth {
                id: side
                x: 12 * dialog.z1; y: 87.5 * dialog.z1
                width: 208 * dialog.z1
                height: parent.height - 166.3 * dialog.z1
                visible: !query.text
                contentHeight: tabs.height + 8 * dialog.z1
                Plate {
                    id: pill
                    x: 2 * dialog.z1
                    width: 204 * dialog.z1
                    height: 34 * dialog.z1
                    radius: 12 * dialog.z1
                    color: Qt.alpha(Theme.accent, .16)
                    property bool still: true
                    function jump() { still = true; settle.restart() }
                    y: { let top = 0; for (let i = 0; i < dialog.pages.length; i++) { const p = dialog.pages[i]; if (!i || dialog.pages[i - 1].section !== p.section) top += i ? 32.6 : 33.6; if (p.id === dialog.page) return top * dialog.z1; top += 35 } return 0 }
                    Behavior on y { enabled: !pill.still && !Theme.still; NumberAnimation { duration: 380; easing: Curves.ease } }
                    Timer { id: settle; interval: 30; onTriggered: pill.still = false }
                }
                Column {
                    id: tabs
                    x: 2 * dialog.z1
                    Repeater {
                        model: dialog.pages
                        Column {
                            id: slot
                            required property var modelData
                            required property int index
                            readonly property bool first: index === 0 || dialog.pages[index - 1].section !== modelData.section
                            readonly property bool on: dialog.page === modelData.id
                            Label { visible: slot.first; text: slot.modelData.section; leftPadding: 10 * dialog.z1; topPadding: (slot.index ? 15 : 16) * dialog.z1; bottomPadding: 4 * dialog.z1; opacity: .85; color: Theme.muted; bold: true; px: 11 * dialog.z1; tracking: .3 * dialog.z1; height: (slot.index ? 32.6 : 33.6) * dialog.z1 }
                            Item {
                                id: tab
                                objectName: "tab-" + slot.modelData.id
                                width: 204 * dialog.z1
                                height: 35 * dialog.z1
                                activeFocusOnTab: slot.on
                                Accessible.role: Accessible.PageTab
                                Accessible.name: slot.modelData.title
                                Accessible.onPressAction: dialog.page = slot.modelData.id
                                Keys.onDownPressed: dialog.page = dialog.pages[Math.min(dialog.pages.length - 1, slot.index + 1)].id
                                Keys.onUpPressed: dialog.page = dialog.pages[Math.max(0, slot.index - 1)].id
                                Plate { width: parent.width; height: 34 * dialog.z1; radius: 12 * dialog.z1; color: over.hovered && !slot.on ? Qt.alpha(Theme.ink, .06) : "transparent" }
                                Icon { x: 10 * dialog.z1; y: 8 * dialog.z1; size: 18 * dialog.z1; name: slot.modelData.id; color: slot.on ? Theme.accent : Theme.muted; Behavior on color { ColorAnimation { duration: 200; easing: Curves.ease } } }
                                Label { x: 38 * dialog.z1; height: 34 * dialog.z1; text: slot.modelData.title; bold: slot.on; px: 13.5 * dialog.z1; color: slot.on ? Theme.accent : Theme.ink; Behavior on color { ColorAnimation { duration: 200; easing: Curves.ease } } }
                                HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                                Tap { onTapped: dialog.page = slot.modelData.id }
                            }
                        }
                    }
                }
            }

            // ---- 搜索结果
            Label { id: found; visible: !!query.text; x: 16 * dialog.z1; y: 92 * dialog.z1; color: Theme.muted; px: 11 * dialog.z1; line: 16.5 * dialog.z1; text: { const n = aside.hits.length; return n ? "找到 " + n + (loose ? " 项相近设置" : " 项设置") : "没有找到匹配设置" } property bool loose: false }
            readonly property var hits: dialog.look(query.text)
            onHitsChanged: found.loose = hits.length > 0 && hits.every(h => h.score < h.need)
            Smooth {
                visible: !!query.text
                x: 12 * dialog.z1; y: 116 * dialog.z1
                width: 208 * dialog.z1
                height: foot.y - y
                contentHeight: list.height
                Column {
                    id: list
                    width: parent.width
                    spacing: 4 * dialog.z1
                    Repeater {
                        model: aside.hits
                        Item {
                            id: hit
                            required property var modelData
                            width: list.width
                            height: names.height + 20 * dialog.z1
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.label
                            Keys.onReturnPressed: dialog.reveal(modelData.page, modelData.key)
                            Plate { anchors.fill: parent; radius: 15 * dialog.z1; color: over2.hovered || hit.activeFocus ? Theme.field : Qt.alpha(Theme.field, 0); borderColor: Theme.accent; borderWidth: over2.hovered || hit.activeFocus ? 2 : 0 }
                            Column {
                                id: names
                                x: 10 * dialog.z1; y: 10 * dialog.z1
                                width: parent.width - 20 * dialog.z1
                                spacing: 4 * dialog.z1
                                Label { width: parent.width; text: hit.modelData.label; px: 12 * dialog.z1; wrapMode: Text.Wrap }
                                Label { text: hit.modelData.title; color: Theme.muted; px: 10 * dialog.z1 }
                            }
                            HoverHandler { id: over2; cursorShape: Qt.PointingHandCursor }
                            Tap { onTapped: dialog.reveal(hit.modelData.page, hit.modelData.key) }
                        }
                    }
                }
            }

            Column {
                id: foot
                x: 32 * dialog.z1
                y: parent.height - 60.8 * dialog.z1
                Label { text: "Bili-Space"; bold: true; px: 12 * dialog.z1; line: 19.2 * dialog.z1 }
                Label { text: App.version; color: Theme.muted; px: 11 * dialog.z1; line: 17.6 * dialog.z1 }
            }
        }

        // ---- 内容
        Smooth {
            id: scroll
            objectName: "settingsScroll"
            anchors { left: aside.right; right: parent.right; top: parent.top; bottom: parent.bottom; bottomMargin: 1 }
            contentHeight: content.height
            Item {
                id: content
                width: scroll.width
                height: sheet.y + sheet.height + 22 * dialog.z1 + reset.height + 22 * dialog.z1
                Column {
                    id: sheet
                    x: 34 * dialog.z1
                    y: 28 * dialog.z1 + shift
                    property real shift: 0
                    width: Math.min(720 * dialog.z1, scroll.width - 68 * dialog.z1)
                    spacing: (dialog.wide ? 16 : 18) * dialog.z1
                    Label { text: dialog.current.heading; bold: true; px: (dialog.wide ? 24 : 22) * dialog.z1; tracking: -.4 * dialog.z1; height: (dialog.wide ? 31.2 : 28.8) * dialog.z1 }
                    Loader { active: dialog.current.custom === true && dialog.page !== "downloads" && !dialog.wide; visible: active; width: parent.width; sourceComponent: hand }
                    Loader { id: wares; active: dialog.wide; visible: active; width: parent.width; sourceComponent: PluginsTop { z1: dialog.z1; onAction: id => dialog.action(id) } }
                    Column {
                        width: parent.width
                        visible: rows.height > 0 || dialog.page === "downloads"
                        Rows { id: rows; page: dialog.current; z1: dialog.z1; wide: dialog.wide; skip: dialog.wide ? 1 : 0; values: dialog.values; onAction: id => dialog.action(id) }
                        Loader { active: dialog.page === "downloads"; visible: active; width: parent.width; sourceComponent: hand }
                    }
                    Component { id: hand; PageHand { page: dialog.current.id; z1: dialog.z1; onAction: id => dialog.action(id); onLogin: dialog.login() } }
                }
                Link { id: reset; visible: dialog.page !== "feedback"; x: sheet.x; y: sheet.y + sheet.height + (dialog.current.groups ? 0 : 6 * dialog.z1); z1: dialog.z1; text: "恢复默认设置"; onClicked: dialog.action("reset") }
            }
        }
        Item {
            id: shut
            objectName: "settingsClose"
            anchors { right: parent.right; rightMargin: 20 * dialog.z1; top: parent.top; topMargin: 20 * dialog.z1 }
            width: 28 * dialog.z1; height: width
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: "关闭设置"
            Accessible.onPressAction: dialog.open = false
            Keys.onReturnPressed: dialog.open = false
            Keys.onSpacePressed: dialog.open = false
            scale: closeTap.pressed ? .97 : 1
            Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.field; antialiasing: true }
            Icon { anchors.centerIn: parent; size: 16 * dialog.z1; name: "close"; color: closeOver.hovered ? Theme.accent : Theme.muted }
            HoverHandler { id: closeOver; cursorShape: Qt.PointingHandCursor }
            Tap { id: closeTap; onTapped: dialog.open = false }
        }
        // 右下角拖着改大小
        MouseArea {
            anchors { right: parent.right; bottom: parent.bottom }
            width: 18; height: 18
            cursorShape: Qt.SizeFDiagCursor
            property point from
            property size start
            onPressed: mouse => { from = mapToGlobal(mouse.x, mouse.y); start = Qt.size(box.width, box.height) }
            onPositionChanged: mouse => { const p = mapToGlobal(mouse.x, mouse.y); box.wide = Math.max(560, start.width + (p.x - from.x) * 2); box.tall = Math.max(260, start.height + (p.y - from.y) * 2) }
        }
    }

    // 换页：内容淡入并往上移一点
    onPageChanged: {
        scroll.contentY = 0; scroll.goal = 0
        if (!open || Theme.still) return
        turn.restart()
    }
    ParallelAnimation {
        id: turn
        NumberAnimation { target: sheet; property: "opacity"; from: 0; to: 1; duration: 340; easing: Curves.ease }
        NumberAnimation { target: sheet; property: "shift"; from: 10; to: 0; duration: 340; easing: Curves.ease }
    }

    // ---- 搜索：同义词和按顺序出现的字也算
    readonly property var synonyms: [["主题", "外观", "深色", "浅色", "暗色", "黑色", "夜间", "白天", "亮色", "皮肤", "配色"], ["强调色", "颜色", "主色", "粉色", "色彩"], ["磨砂", "毛玻璃", "玻璃", "透明", "模糊", "亚克力"], ["字体", "字", "文字", "抖音美好体"], ["缩放", "放大", "缩小", "大小", "尺寸", "zoom", "比例"], ["音量", "声音", "响度", "静音", "200%"], ["下载", "保存", "离线", "导出"], ["进度条", "进度", "拖动条", "滑块"], ["弹幕", "评论", "字幕"], ["画中画", "小窗", "浮窗", "pip", "置顶"], ["视频坞", "视频栏", "悬浮视频", "视频切换", "悬浮"], ["顶部栏", "顶栏", "导航", "标题栏", "菜单栏", "头部"], ["每行", "列数", "几个", "视频数", "卡片", "网格"], ["代理", "网络", "节点", "加速", "vpn", "梯子"], ["更新", "版本", "升级", "新版"], ["关闭", "退出", "托盘"]]
    readonly property var entries: {
        const out = []
        for (const p of pages) for (const g of (p.groups || [{ title: "", rows: p.rows || [] }])) for (const r of g.rows) {
            const add = (label, key, more) => out.push({ page: p.id, title: p.title, label: label, key: key, low: App.fold(label), text: App.fold(p.title + " " + label + " " + (more || "")) })
            if (r.type === "theme") for (const t of ["浅色", "深色", "跟随系统"]) add(t, "theme")
            else if (r.type === "actions") for (const a of r.items) add(a.text, a.id)
            else if (r.type === "categories") for (const c of ["番剧", "国创", "漫画", "直播", "动画", "游戏", "音乐", "舞蹈", "鬼畜", "知识", "科技", "美食", "生活", "影视", "电影", "电视剧", "纪录片", "专栏"]) add(c, "categories")
            else if (r.label) add(r.label, r.key || r.id, (r.hint || "") + " " + (r.options || []).map(o => o[1]).join(" "))
        }
        return out
    }
    function look(raw) {
        const words = App.fold(raw).trim().split(/\s+/).filter(Boolean), out = []
        if (!words.length) return out
        for (const item of entries) {
            let total = 0
            for (const w of words) {
                if (item.low.includes(w)) { total += 3; continue }
                if (item.text.includes(w)) { total += 2; continue }
                const near = [].concat(...synonyms.filter(g => g.some(t => t.includes(w) || w.includes(t))))
                if (near.some(t => item.low.includes(t))) { total += 1.5; continue }
                if (near.some(t => item.text.includes(t))) { total += 1; continue }
                let at = 0
                for (const ch of item.text) { if (ch === w[at]) at++; if (at === w.length) break }
                if (w.length >= 2 && at === w.length) { total += .5; continue }
                total = 0
                break
            }
            if (total > 0) out.push(Object.assign({ score: total, need: words.length * 2 }, item))
        }
        return out.sort((a, b) => b.score - a.score)
    }
}
