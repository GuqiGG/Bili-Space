import QtQuick
import BiliSpace
import BiliSpace.Core

// 市场里的一个插件。名字、简介都是别人写的，只当普通文字显示
Item {
    id: card
    required property var item
    property real z1: 1
    // 装着的那个，没装是空的
    readonly property var local: Array.from(Plugins.list).find(p => p.id === item.id) ?? null
    readonly property bool fresher: !!local && local.market && Market.newer(item.version, local.version)
    readonly property bool waiting: Market.busy.includes(item.id)
    readonly property string word: item.hidden ? "已被下架" : waiting ? "请稍候…" : fresher ? "更新" : !local ? "安装" : local.market ? "已安装" : item.mine ? "本机已有" : "本机有同名的"
    property bool telling: false
    property bool sure: false
    height: body.height + 26 * z1
    Shade { corner: 18 * card.z1; blur: Theme.liftBlur; offset: Qt.vector2d(0, 3); color: Theme.lift }
    Plate { anchors.fill: parent; radius: 18 * card.z1; color: Theme.card }
    Column {
        id: body
        x: 16 * card.z1; y: 13 * card.z1
        width: parent.width - 2 * x
        spacing: 7 * card.z1
        Item {
            width: parent.width; height: 32 * card.z1
            Label { id: name; raw: true; width: Math.min(implicitWidth, parent.width - 200 * card.z1); elide: Text.ElideRight; height: parent.height; text: card.item.name; bold: true; px: 13.5 * card.z1 }
            Label { raw: true; x: name.width + 8 * card.z1; height: parent.height; text: "v" + card.item.version; px: 11.5 * card.z1; color: Theme.muted }
            PillButton { objectName: "marketGet-" + card.item.id; anchors { right: parent.right; verticalCenter: parent.verticalCenter } z1: card.z1; visible: !card.item.hidden && (!card.local || card.fresher); primary: true; enabled: !card.waiting; text: card.word; onClicked: Market.install(card.item.id) }
            Label { anchors.right: parent.right; visible: card.item.hidden || !!card.local && !card.fresher; height: parent.height; text: card.word; px: 12 * card.z1; color: Theme.muted }
        }
        Label { raw: true; width: parent.width; wrapMode: Text.Wrap; text: card.item.description; px: 12 * card.z1; line: 18 * card.z1; color: Theme.ink }
        Label { visible: card.item.grants.length > 0; width: parent.width; wrapMode: Text.Wrap; text: card.item.grants.includes("interface") ? "能改软件的任何地方，安装时会再问你" : "要连网或者读你的 B站内容，安装时会再问你"; px: 11 * card.z1; color: "#e8963c" }
        Item {
            width: parent.width; height: 20 * card.z1
            Label { height: parent.height; raw: true; text: [card.item.author || Tongue.say("匿名"), card.item.downloads + " " + Tongue.say("次安装"), card.item.updated].join(" · "); px: 11 * card.z1; color: Theme.muted }
            Link { objectName: "marketReport-" + card.item.id; visible: !card.item.mine; anchors { right: parent.right; verticalCenter: parent.verticalCenter } z1: card.z1; text: card.telling ? "取消" : "举报"; color: Theme.muted; onClicked: { card.telling = !card.telling; if (card.telling) why.forceActiveFocus() } }
            // 点两下才删
            Link { objectName: "marketDrop-" + card.item.id; visible: card.item.mine; anchors { right: parent.right; verticalCenter: parent.verticalCenter } z1: card.z1; text: card.sure ? "再点一次确认删除" : "从市场删除"; color: "#f0525a"; onClicked: { if (card.sure) Market.remove(card.item.id); card.sure = !card.sure; if (card.sure) calm.restart() } }
            Timer { id: calm; interval: 3000; onTriggered: card.sure = false }
        }
        Row {
            visible: card.telling
            spacing: 10 * card.z1
            Item {
                width: body.width - 80 * card.z1; height: 32 * card.z1
                Plate { anchors.fill: parent; radius: 11 * card.z1; color: Theme.field }
                TextLine { id: why; name: "marketWhy-" + card.item.id; anchors { fill: parent; leftMargin: 11 * card.z1; rightMargin: 11 * card.z1 } px: 12.5 * card.z1; maximumLength: 200; hint: "哪里有问题？"; onAccepted: send.clicked() }
            }
            PillButton { id: send; objectName: "marketTell-" + card.item.id; z1: card.z1; primary: true; text: "发送"; onClicked: { if (why.text.trim().length < 2) return why.forceActiveFocus(); Market.report(card.item.id, why.text); why.text = ""; card.telling = false } }
        }
    }
}
