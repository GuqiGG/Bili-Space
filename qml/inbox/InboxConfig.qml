import QtQuick
import BiliSpace
import BiliSpace.Core

// 消息设置。改的是账号在 B站的设置，手机上也会跟着变
Item {
    id: config
    property var desk
    readonly property var rules: desk.rules
    readonly property int count: 1
    readonly property var yes: [["开启", 1], ["关闭", 0]]
    readonly property var whom: [["所有人", 0], ["关注的人", 1], ["不接收任何消息提醒", 2]]
    width: parent ? parent.width : 0
    height: col.height
    component Line: Item {
        id: line
        property var owner
        property string key
        property string title
        property string note
        property var options: []
        property bool last: false
        width: parent.width; height: 101 + (last ? 0 : .8)
        Row { x: 16; y: 24; Label { height: 21; raw: true; text: line.title; px: 14; bold: true; color: Theme.text1 } Label { height: 21; text: line.note; px: 14; color: Theme.text3 } }
        Row { x: 16; y: 55; spacing: 57; Repeater { model: line.options; Choice { required property var modelData; objectName: "rule-" + line.key + "-" + modelData[1]; text: modelData[0]; on: line.owner.rules[line.key] === modelData[1]; onPicked: line.owner.desk.setRule(line.key, modelData[1]) } } }
        Rectangle { visible: !line.last; y: 101; width: parent.width; height: 1; color: Theme.edge }
    }
    component Card: Item {
        default property alias inside: stack.data
        width: parent.width; height: stack.height
        Shade { visible: !Theme.dark; corner: 4; blur: 4; offset: Qt.vector2d(0, 2); color: "#8a7992b9" }
        Plate { anchors.fill: parent; radius: 4; plain: true; color: Theme.dark ? "#202023" : Theme.page }
        Column { id: stack; width: parent.width }
    }
    Column {
        id: col
        width: parent.width; spacing: 10
        Card { Line { owner: config; key: "msg_notify"; title: "消息提醒"; note: "（关闭后，消息将不再进行提醒）"; options: [["开启", 1], ["关闭", 3]]; last: true } }
        Card {
            Line { owner: config; key: "ai_intercept"; title: "私信智能拦截"; note: "（开启后，将自动拦截疑似骚扰和不良的会话）"; options: config.yes }
            BlockWords { desk: config.desk }
        }
        Card {
            Line { owner: config; key: "set_comment"; title: "回复我的消息提醒"; note: "（接收谁的评论消息提醒）"; options: config.whom }
            Line { owner: config; key: "set_at"; title: "@我的消息提醒"; note: "（接收谁的@消息提醒）"; options: config.whom }
            Line { owner: config; key: "set_like"; title: "收到的赞消息提醒"; options: [["开启", 0], ["关闭", 5]]; last: true }
        }
        Card {
            Line { owner: config; key: "receive_unfollow_msg"; title: "接收未关注人消息"; note: "（若关闭此开关，你将不再收到未关注人的私信，但通知类消息不受影响）"; options: config.yes; last: !config.rules.receive_unfollow_msg }
            Line { visible: !!config.rules.receive_unfollow_msg; owner: config; key: "show_unfollowed_msg"; title: "收起未关注人消息"; note: "（开启后，未关注人消息将被折叠起来）"; options: config.yes; last: true }
        }
        Item { width: 1; height: 1 }
    }
}
