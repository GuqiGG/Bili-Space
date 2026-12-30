import QtQuick
import BiliSpace
import BiliSpace.Core

// 转发框，在动态下面展开
Item {
    id: box
    property var desk
    property var moment
    property bool sending: false
    readonly property bool nest: true
    signal done
    readonly property real room: width - 128 - 24
    height: 12 + editor.height + 8 + 30 + 10
    function focusIn() { words.focusIn() }
    function fire() {
        if (!desk.able() || sending) return
        sending = true
        desk.publish({ text: words.text.trim(), names: words.names(), topic: pill.topic, from: moment.raw.id_str }, good => { if (!box) return; box.sending = false; if (good) { words.clear(); box.done() } })
    }
    // 转发别人的转发：把原来那句带上
    Component.onCompleted: {
        if (moment.raw.type === "DYNAMIC_TYPE_FORWARD") { const said = (moment.parts.module_dynamic?.desc?.text ?? ""); words.text = "//@" + moment.who.name + ":" + said; words.known = { [moment.who.name]: String(moment.who.mid) } }
        words.focusIn()
    }
    Picture { x: 88; y: 12; width: 32; height: 32; circle: true; address: Account.me.face ?? "" }
    Item {
        id: editor
        x: 128; y: 12; width: box.room; height: 34 + Math.max(46, words.height + 12)
        Plate { anchors.fill: parent; radius: 4; plain: true; color: "transparent"; borderWidth: .8; borderColor: words.editing ? "#00aeec" : Theme.dark ? "#303034" : "#e3e5e7" }
        TopicPill { id: pill; objectName: "forwardTopic"; x: 8; y: 10; bare: true; desk: box.desk }
        WordBox { id: words; name: "forwardWords"; x: 15; y: 39; width: parent.width - 30; px: 14; line: 20; limit: 1000; desk: box.desk; hint: "请自觉遵守互联网相关的政策法规，严禁发布色情、暴力、反动的言论。"; onFire: box.fire() }
    }
    Item {
        x: 128; y: editor.y + editor.height + 8; width: box.room; height: 30
        Item { id: smile; objectName: "forwardEmote"; y: 5; width: 20; height: 20; Icon { anchors.fill: parent; size: 20; name: "smile"; color: on.hovered ? "#00aeec" : Theme.text3 } HoverHandler { id: on; cursorShape: Qt.PointingHandCursor } Tap { onTapped: box.desk.emotes(smile, text => words.insert(text)) } }
        Label { anchors { right: go.left; rightMargin: 15 } height: 30; text: 1000 - words.text.length; px: 13; color: Theme.text3 }
        Item { id: go; objectName: "forwardFire"; anchors.right: parent.right; width: 58; height: 30; opacity: box.sending ? .5 : 1; Plate { anchors.fill: parent; radius: 6; plain: true; color: lit.hovered ? "#40c5f1" : "#00aeec" } Label { anchors.centerIn: parent; text: "转发"; px: 14; color: "white" } HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor } Tap { onTapped: box.fire() } }
    }
}
