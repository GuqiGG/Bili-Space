import QtQuick
import BiliSpace
import BiliSpace.Core

// 把自己写的插件传到市场。先导入本机、试好了才能传；传过的填更大的版本号就是更新
Column {
    id: view
    property real z1: 1
    signal choose
    // 传好了，去看「我上传的」
    signal done
    spacing: 12 * z1
    readonly property var own: Array.from(Plugins.list).filter(p => !p.market && !p.problem)
    property string picked
    readonly property var plugin: own.find(p => p.id === picked) ?? own[0] ?? null
    readonly property var listed: plugin ? Market.mine[plugin.id] ?? null : null
    property string trouble
    // 每份文件一份草稿，换了文件或者市场上的版本变了就重新填
    readonly property string stamp: plugin ? plugin.id + ":" + plugin.version + ":" + (listed?.version ?? "") : ""
    onStampChanged: fill()
    Component.onCompleted: { fill(); Market.look() }
    function fill() {
        if (!plugin) return
        name.text = (listed?.name || plugin.name).slice(0, 26)
        about.text = (plugin.description || listed?.description || "").slice(0, 100)
        version.text = plugin.version || "1.0.0"
        author.text = (listed?.author || plugin.author || "").slice(0, 20)
    }
    readonly property bool bigger: !listed || Market.newer(version.text, listed.version)
    function send() {
        trouble = ""
        if (name.text.trim().length < 2) { trouble = "名字至少两个字"; return name.forceActiveFocus() }
        if (about.text.trim().length < 5) { trouble = "简介至少五个字，写写它能做什么"; return about.forceActiveFocus() }
        if (!/^\d{1,6}(\.\d{1,6}){0,3}([-+][A-Za-z0-9.]+)?$/.test(version.text.trim())) { trouble = "版本号要写成 1.0.0 这样"; return version.forceActiveFocus() }
        late.restart()
        Market.upload(plugin.id, { name: name.text, description: about.text, version: version.text, author: author.text })
    }
    // 不管怎样都要有个说法，不能一直停在「正在上传」
    Timer { id: late; interval: 45000; onTriggered: view.trouble = "等了太久没有结果。到「插件市场」选「我上传的」看看有没有，没有再传一次" }
    Connections { target: Market; function onUploaded(id, why) { late.stop(); view.trouble = why; if (!why) view.done() } }

    Label { width: parent.width; wrapMode: Text.Wrap; text: view.own.length ? "上传后所有人都能搜到和安装。会自动检查恶意代码，没问题就立刻上架。" : "先导入你写的插件，在自己这里试好了再上传。写法见「接口说明」。"; px: 12 * view.z1; line: 19 * view.z1; color: Theme.muted }
    Label { visible: Market.loaded && !Market.ready; width: parent.width; wrapMode: Text.Wrap; text: "市场的服务器还没更新，暂时传不了重制版的插件"; px: 12 * view.z1; line: 19 * view.z1; color: "#e8963c" }
    PillButton { objectName: "uploadChoose"; z1: view.z1; primary: !view.own.length; text: view.own.length ? "选择新文件…" : "导入插件…"; onClicked: view.choose() }
    Item {
        visible: !!view.plugin
        width: parent.width; height: form.height + 32 * view.z1
        Shade { corner: 18 * view.z1; blur: Theme.liftBlur; offset: Qt.vector2d(0, 3); color: Theme.lift }
        Plate { anchors.fill: parent; radius: 18 * view.z1; color: Theme.card }
        component Field: Item {
            id: field
            property string label
            property alias text: line.text
            property alias name: line.name
            property alias hint: line.hint
            property alias most: line.maximumLength
            function forceActiveFocus() { line.forceActiveFocus() }
            width: form.width; height: 34 * view.z1
            Label { height: parent.height; text: field.label; px: 12.5 * view.z1; color: Theme.ink }
            Plate { x: 110 * view.z1; width: parent.width - x; height: parent.height; radius: 12 * view.z1; color: Theme.field }
            TextLine { id: line; x: 122 * view.z1; width: parent.width - x - 12 * view.z1; height: parent.height; px: 12.5 * view.z1 }
        }
        Column {
            id: form
            x: 16 * view.z1; y: 16 * view.z1; width: parent.width - 2 * x; spacing: 10 * view.z1
            Item {
                width: parent.width; height: 32 * view.z1
                Label { height: parent.height; text: "插件"; px: 12.5 * view.z1 }
                Select { objectName: "uploadPick"; x: 110 * view.z1; z1: view.z1; name: "插件"; maxWidth: 320; options: view.own.map(p => [p.id, p.name + "（" + p.id + "）"]); value: view.plugin?.id ?? ""; onPicked: v => { view.picked = v; view.trouble = "" } }
            }
            Field { id: name; name: "uploadName"; label: "名字"; most: 26 }
            Field { id: about; name: "uploadAbout"; label: "简介"; most: 100; hint: "它能做什么，至少五个字" }
            Field { id: version; name: "uploadVersion"; label: "版本号"; most: 32 }
            Field { id: author; name: "uploadAuthor"; label: "作者名（选填）"; most: 20 }
            Label { visible: (view.plugin?.grants?.length ?? 0) > 0; width: parent.width; wrapMode: Text.Wrap; text: "这个插件要权限，别人安装时会先看到说明，点了允许才会运行"; px: 11.5 * view.z1; line: 17 * view.z1; color: Theme.muted }
            Label { visible: !!view.listed; width: parent.width; wrapMode: Text.Wrap; text: view.bigger ? "市场上现在是 " + view.listed?.version + "，上传后会更新" : "市场上已经是 " + view.listed?.version + " 了，版本号要更大才能更新"; px: 11.5 * view.z1; line: 17 * view.z1; color: Theme.muted }
            Label { visible: !!text; width: parent.width; wrapMode: Text.Wrap; text: view.trouble; px: 12 * view.z1; line: 18 * view.z1; color: "#f0525a" }
            PillButton { objectName: "uploadSend"; z1: view.z1; primary: true; enabled: !Market.sending && view.bigger && !(Market.loaded && !Market.ready); text: Market.sending ? "正在上传…" : view.listed ? "更新市场上的版本" : "上传到市场"; onClicked: view.send() }
        }
    }
}
