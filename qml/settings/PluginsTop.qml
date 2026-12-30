import QtQuick
import BiliSpace
import BiliSpace.Core

// 扩展页上半部分：「插件」标题、三个页签、导入按钮
Item {
    id: head
    property real z1: Theme.zoom
    property int at: 0
    signal action(string id)
    implicitHeight: at === 1 ? shop.y + shop.height + 10 * z1 : at === 2 ? sender.y + sender.height + 10 * z1 : Plugins.list.length ? cards.y + cards.height + 6 * z1 : hint.y + hint.height + 4 * z1
    // 装着的有没有新版本，打开这一页时看一次
    Component.onCompleted: Market.look()

    Label { text: "插件"; color: Theme.accent; px: 11 * head.z1; tracking: .5 * head.z1 }
    Item {
        id: tabs
        y: 24.4 * head.z1
        width: parent.width
        height: 38 * head.z1
        readonly property real one: (width - 6 * head.z1) / 3
        Plate { anchors.fill: parent; radius: 18 * head.z1; color: Theme.field }
        Item {
            x: 3 * head.z1 + head.at * tabs.one
            y: 3 * head.z1
            width: tabs.one
            height: 32 * head.z1
            Behavior on x { enabled: !Theme.still; NumberAnimation { duration: 380; easing: Curves.ease } }
            Shade { corner: 13.5 * head.z1; blur: 8; offset: Qt.vector2d(0, 2); color: "#22000000" }
            Plate { anchors.fill: parent; radius: 13.5 * head.z1; color: Theme.panel }
        }
        Repeater {
            model: ["已安装", "插件市场", "上传"]
            Item {
                id: tab
                required property string modelData
                required property int index
                objectName: "pluginTab-" + index
                x: 3 * head.z1 + index * tabs.one
                y: 3 * head.z1
                width: tabs.one
                height: 32 * head.z1
                activeFocusOnTab: true
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData
                Accessible.onPressAction: head.at = index
                Keys.onSpacePressed: head.at = index
                Label { anchors.centerIn: parent; text: tab.modelData; bold: true; px: 12 * head.z1; color: head.at === tab.index ? Theme.ink : Theme.muted }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: head.at = tab.index }
            }
        }
    }
    Row {
        visible: head.at === 0
        y: 76.4 * head.z1
        spacing: 14 * head.z1
        PillButton { z1: head.z1; primary: true; text: "导入插件…"; onClicked: head.action("plugin-import") }
        Link { anchors.verticalCenter: parent.verticalCenter; z1: head.z1; text: "打开插件目录"; onClicked: head.action("plugin-folder") }
        Link { anchors.verticalCenter: parent.verticalCenter; z1: head.z1; text: "重新加载插件"; onClicked: head.action("plugin-reload") }
    }
    Label {
        id: hint
        visible: !!text
        y: (head.at === 0 ? 118 : 76.4) * head.z1
        width: parent.width
        wrapMode: Text.Wrap
        text: head.at ? "" : Plugins.list.length ? "" : "还没有插件。选一个 .js 文件，或者插件文件夹里的 plugin.json。只安装你信任的插件"
        color: Theme.muted
        px: 11 * head.z1
        line: 18.7 * head.z1
    }
    Column {
        id: cards
        visible: head.at === 0
        y: 122 * head.z1
        width: parent.width
        spacing: 12 * head.z1
        Repeater { model: Plugins.list; PluginCard { required property var modelData; width: cards.width; z1: head.z1; plugin: modelData; onLog: head.action("plugin-log:" + plugin.id); onRemove: head.action("plugin-remove:" + plugin.id) } }
    }
    MarketView { id: shop; visible: head.at === 1; y: 76.4 * head.z1; width: parent.width; z1: head.z1; onGuide: head.action("plugin-guide"); onUpload: head.at = 2 }
    Loader { id: sender; active: head.at === 2; visible: active; y: 76.4 * head.z1; width: parent.width; sourceComponent: UploadView { z1: head.z1; onChoose: head.action("plugin-import"); onDone: { head.at = 1; shop.mine() } } }
}
