import QtQuick
import BiliSpace
import BiliSpace.Core

// 插件市场：搜索、排序、一张张卡片
Column {
    id: view
    property real z1: 1
    property string sort: "new"
    signal guide
    signal upload
    spacing: 12 * z1
    function go() { Market.find(words.text, sort) }
    function mine() { words.text = ""; sort = "mine"; go() }
    onVisibleChanged: if (visible && !Market.loaded && !Market.loading) go()
    Component.onCompleted: if (visible && !Market.loaded && !Market.loading) go()
    Item {
        width: parent.width; height: 34 * view.z1
        Item {
            width: parent.width - 250 * view.z1; height: parent.height
            Plate { anchors.fill: parent; radius: 12 * view.z1; color: Theme.field }
            Icon { x: 11 * view.z1; anchors.verticalCenter: parent.verticalCenter; size: 15 * view.z1; name: "search"; color: Theme.muted }
            TextLine { id: words; name: "marketWords"; anchors { fill: parent; leftMargin: 34 * view.z1; rightMargin: 11 * view.z1 } px: 12.5 * view.z1; maximumLength: 60; hint: "搜索插件"; onAccepted: { typing.stop(); view.go() } onEdited: typing.restart() }
            Timer { id: typing; interval: 350; onTriggered: view.go() }
        }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 14 * view.z1
            Select { objectName: "marketSort"; anchors.verticalCenter: parent.verticalCenter; z1: view.z1; name: "排序"; options: [["new", "最近更新"], ["hot", "安装最多"], ["mine", "我上传的"]]; value: view.sort; onPicked: v => { view.sort = v; view.go() } }
            Link { objectName: "marketGuide"; anchors.verticalCenter: parent.verticalCenter; z1: view.z1; text: "怎么用？"; onClicked: view.guide() }
        }
    }
    Repeater { model: Market.items; MarketCard { required property var modelData; width: view.width; z1: view.z1; item: modelData } }
    Column {
        width: parent.width; spacing: 10 * view.z1
        visible: !!note.text
        Label {
            id: note
            width: parent.width; wrapMode: Text.Wrap; px: 12 * view.z1; line: 19 * view.z1; color: Theme.muted
            text: Market.loading ? "正在加载…" : Market.error || (Market.items.length ? "" : words.text.trim() ? "没有找到相关插件" : view.sort === "mine" ? "你还没有上传过插件" : "还没有给重制版写的插件。旧版市场里的那些改的是网页，这里装不了")
        }
        Row {
            spacing: 14 * view.z1
            Link { objectName: "marketAgain"; visible: !!Market.error && !Market.loading; z1: view.z1; text: "重试"; onClicked: view.go() }
            Link { visible: !Market.error && !Market.loading && !Market.items.length && !words.text.trim(); z1: view.z1; text: "来上传第一个"; onClicked: view.upload() }
        }
    }
    Link { objectName: "marketMore"; visible: Market.more && !Market.loading; z1: view.z1; text: "加载更多"; onClicked: Market.next() }
}
