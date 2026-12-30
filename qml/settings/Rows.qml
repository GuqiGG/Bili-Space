import QtQuick
import BiliSpace
import BiliSpace.Core

// 一页里的内容：有分组的画成卡片，没分组的直接一行行排
Column {
    id: body
    property var page: ({})
    property var values: ({})
    property real z1: Theme.zoom
    property bool wide: false
    property int skip: 0
    signal action(string id)
    width: parent ? parent.width : 0

    function find(key) {
        const walk = item => {
            if (item.row && (item.row.key === key || item.row.id === key) && item.flash) return item
            for (const child of item.children) { const hit = walk(child); if (hit) return hit }
            return null
        }
        return walk(body)
    }

    Repeater {
        model: body.page.groups || []
        Column {
            id: group
            required property var modelData
            width: body.width
            bottomPadding: 22 * body.z1
            spacing: 8 * body.z1
            Label { x: 4 * body.z1; text: group.modelData.title; color: Theme.muted; bold: true; px: 12 * body.z1; tracking: .2 * body.z1; height: 16 * body.z1 }
            Item {
                width: parent.width
                height: rows.height
                Shade { corner: 18 * body.z1; blur: 2; offset: Qt.vector2d(0, 1); color: Theme.dark ? "#33000000" : "#0f000000" }
                Shade { corner: 18 * body.z1; blur: Theme.dark ? 24 : 20; offset: Qt.vector2d(0, Theme.dark ? 8 : 6); color: Theme.dark ? "#38000000" : "#0f000000" }
                Plate { anchors.fill: parent; radius: 18 * body.z1; color: Theme.dark ? Theme.card : Theme.bg }
                Column {
                    id: rows
                    width: parent.width
                    Repeater {
                        model: group.modelData.rows
                        Loader {
                            required property var modelData
                            required property int index
                            width: rows.width
                            sourceComponent: body.piece(modelData)
                            onLoaded: body.fill(item, modelData, index > 0, true)
                        }
                    }
                }
            }
        }
    }
    Repeater {
        model: (body.page.rows || []).slice(body.skip)
        Loader {
            id: loose
            required property var modelData
            required property int index
            readonly property string before: index > 0 ? body.page.rows[index - 1 + body.skip].type : body.skip ? "custom" : ""
            width: body.width
            sourceComponent: Column {
                width: loose.width
                topPadding: body.above(loose.modelData.type, loose.before) * body.z1
                Loader { width: parent.width; sourceComponent: body.piece(loose.modelData); onLoaded: body.fill(item, loose.modelData, false, false) }
            }
        }
    }

    // 和前一项隔多远（量自网页版）
    function above(type, before) {
        if (wide) return before === "custom" ? 0 : type === "label" ? 16 : type === "note" ? 20 : type === "actions" ? 8 : before === "label" ? 2 : before === "actions" ? 4 : 0
        if (type === "subtitle") return -10
        if (type === "note") return before === "" ? 0 : 20
        if (type === "actions") return before === "subtitle" ? 18 : before === "text" ? 22 : 22
        if (type === "label") return before === "" ? 0 : 42
        if (type === "text") return 14
        if (type === "categories") return 16
        return before === "subtitle" ? 18 : before === "label" ? 11 : 0
    }
    function piece(row) {
        return ({ theme: theme, preview: preview, note: note, actions: actions, subtitle: subtitle, text: words, label: heading, categories: categories, nodes: nodes })[row.type] || plain
    }
    function fill(item, row, divided, card) {
        if ("row" in item) item.row = row
        if ("divided" in item) item.divided = divided
        if ("card" in item) item.card = card
    }

    Component { id: plain; SettingRow { inset: body.wide ? 0 : 16; tight: body.wide; z1: body.z1; values: body.values; onAction: id => body.action(id) } }
    Component { id: theme; ThemeCards { z1: body.z1; property var row; function flash() {} } }
    Component { id: nodes; NodesPart { z1: body.z1 } }
    Component { id: preview; ProgressPreview { z1: body.z1 } }
    Component { id: note; Note { property var row: ({}); z1: body.z1; title: row.title || ""; text: body.values[row.id] || row.text || "" } }
    Component { id: subtitle; Label { property var row: ({}); text: row.text && row.text.startsWith("已选") ? "已选 " + Prefs.categorySelection.length + " / 18" : row.text || ""; color: Theme.muted; px: 12.5 * body.z1; line: 21.25 * body.z1; wrapMode: Text.Wrap } }
    Component { id: words; Label { property var row: ({}); property bool card: false; property bool divided: false; text: body.values[row.id] || row.text || ""; px: 14 * body.z1; topPadding: divided ? .8 : 0
        leftPadding: 0
        Rectangle { visible: parent.divided; width: parent.width; height: .8; color: Theme.cardLine } } }
    Component { id: heading; Label { property var row: ({}); text: row.text || ""; color: Theme.accent; topPadding: 0; px: 11 * body.z1; tracking: .5 * body.z1 } }
    Component { id: actions; Item {
        id: acts
        property var row: ({})
        property bool card: false
        property bool divided: false
        implicitHeight: flow.height + (card ? 20 * body.z1 : 0)
        Rectangle { visible: acts.divided; width: parent.width; height: .8; color: Theme.cardLine }
        Flow {
            id: flow
            x: acts.card ? 16 * body.z1 : 0
            y: acts.card ? 10.8 * body.z1 : 0
            width: parent.width - 2 * x
            spacing: 20 * body.z1
            Repeater { model: acts.row.items || []; Link { required property var modelData; z1: body.z1; objectName: "act-" + modelData.id; text: body.values[modelData.id] || modelData.text; onClicked: body.action(modelData.id) } }
            Label { readonly property string said: body.values[acts.row.statusId] || acts.row.status || ""; visible: !!said; text: said; color: Theme.muted; px: 12 * body.z1; height: 16 * body.z1 }
        }
    } }
    Component { id: categories; Grid {
        id: grid
        columns: 3
        spacing: 10 * body.z1
        readonly property var names: ["番剧", "国创", "漫画", "直播", "动画", "游戏", "音乐", "舞蹈", "鬼畜", "知识", "科技", "美食", "生活", "影视", "电影", "电视剧", "纪录片", "专栏"]
        function flip(i) {
            const now = Prefs.categorySelection.slice(), at = now.indexOf(i)
            if (at < 0) now.push(i); else now.splice(at, 1)
            Prefs.categorySelection = now.sort((a, b) => a - b)
        }
        Repeater {
            model: grid.names
            Item {
                id: chip
                required property string modelData
                required property int index
                readonly property bool on: Prefs.categorySelection.indexOf(index) >= 0
                width: (body.width - 20 * body.z1) / 3
                height: 43.6 * body.z1
                Shade { corner: 15 * body.z1; blur: Theme.liftBlur; offset: Qt.vector2d(0, 3); color: Theme.lift }
                Plate { anchors.fill: parent; radius: 15 * body.z1; color: Theme.mix(Theme.accent, Theme.panel, chip.on ? .14 : 0) }
                Switch { id: sw; x: 12.8 * body.z1; anchors.verticalCenter: parent.verticalCenter; z1: body.z1; name: chip.modelData; checked: chip.on; onToggled: grid.flip(chip.index) }
                Label { x: 56.8 * body.z1; anchors.verticalCenter: parent.verticalCenter; text: chip.modelData; px: 13 * body.z1 }
                Tap { onTapped: event => { if (event.position.x > sw.x + sw.width) grid.flip(chip.index) } }
            }
        }
    } }
}
