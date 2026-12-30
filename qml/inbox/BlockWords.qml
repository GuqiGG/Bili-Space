import QtQuick
import BiliSpace
import BiliSpace.Core

// 消息屏蔽词：添加、展开、删除
Item {
    id: block
    property var desk
    property var words: []
    property int most: 100
    property int longest: 20
    property bool adding: false
    property bool wide: false
    readonly property real addY: 55
    readonly property real listY: words.length < most ? addY + 10 + (adding ? 40 : 20) + 20 : addY + 6
    width: parent.width; height: words.length ? listY + 17 + (wide ? 12 + 8 + flow.height + 8 : 0) + 24 : addY + 10 + (adding ? 40 : 20) + 24
    Component.onCompleted: Account.get("/x/im/link_setting/get_block_words", {}, (data, error) => { if (error || !block) return; words = Array.from(data?.words ?? []).map(w => w.content).reverse(); most = data?.max_words_size || 100; longest = data?.max_word_length || 20 })
    function add() {
        const w = field.text.trim()
        if (!w) return
        if (words.includes(w)) return desk.say("这个词已经有了")
        Account.post("/x/im/link_setting/add_block_word", { content: w }, (data, error) => { if (error) return desk.say(error); desk.say("添加成功"); if (block) { words = [w].concat(words); field.text = "" } })
    }
    function drop(w) { desk.ask("删除屏蔽词？", "该屏蔽词将不会再生效", () => Account.post("/x/im/link_setting/del_block_word", { content: w }, (data, error) => { if (error) return desk.say(error); desk.say("删除成功"); if (block) words = words.filter(x => x !== w) }), "删除", true) }
    Row { x: 16; y: 24; Label { height: 21; text: "消息屏蔽词"; px: 14; bold: true; color: Theme.text1 } Label { height: 21; text: "（添加后，将不再接受包含屏蔽词的消息）"; px: 14; color: Theme.text3 } }
    Item {
        objectName: "blockAdd"
        visible: !block.adding && block.words.length < block.most
        x: 16; y: block.addY + 10; width: 26 + hint.implicitWidth; height: 20
        Rectangle { width: 20; height: 20; radius: 10; antialiasing: true; color: "#2e00aeec"; Icon { anchors.centerIn: parent; size: 14; name: "plus"; color: Theme.blue } }
        Label { id: hint; x: 26; height: 20; text: "添加屏蔽词"; px: 14; bold: true; color: Theme.blue }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: { block.adding = true; field.forceActiveFocus() } }
    }
    Item {
        visible: block.adding && block.words.length < block.most
        x: 16; y: block.addY + 10; width: 440; height: 40
        Plate { width: 330; height: 40; radius: 8; plain: true; color: field.editing ? "transparent" : Theme.bone; borderWidth: .8; borderColor: field.editing || fly.hovered ? Theme.blue : Theme.bone }
        HoverHandler { id: fly }
        TextLine { id: field; name: "blockWord"; x: 16; width: 298; height: 40; hint: "添加屏蔽词"; hintColor: Theme.text3; color: Theme.text1; px: 14; maximumLength: block.longest; onAccepted: block.add(); onEscaped: { text = ""; block.adding = false } }
        Item {
            objectName: "blockSave"
            x: 338; width: 93.6; height: 41
            opacity: field.text.trim() ? 1 : .5
            Plate { anchors.fill: parent; radius: 4; plain: true; color: go.hovered && field.text.trim() ? "#2e00aeec" : "transparent"; borderWidth: .8; borderColor: Theme.blue }
            Row { anchors.centerIn: parent; spacing: 6; Icon { anchors.verticalCenter: parent.verticalCenter; size: 18; name: "plus"; color: Theme.blue } Label { text: "添加"; px: 16; color: Theme.blue } }
            HoverHandler { id: go; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: block.add() }
        }
    }
    Label { visible: block.words.length >= block.most; x: 16; y: block.addY; height: 17; text: "已到达屏蔽词添加上限，请删除部分屏蔽词"; px: 12; color: Theme.text2 }
    Item {
        objectName: "blockWide"
        visible: block.words.length > 0
        x: 16; y: block.listY; width: many.implicitWidth + 16; height: 17
        Label { id: many; height: 17; text: (block.wide ? "收起" : "展开") + "屏蔽词列表(" + block.words.length + "/" + block.most + ")"; px: 12; color: open.hovered ? Theme.blue : Theme.text2 }
        Icon { x: many.implicitWidth + 4; y: 2.5; size: 12; name: "right"; rotation: block.wide ? -90 : 90; color: open.hovered ? Theme.blue : Theme.text2 }
        HoverHandler { id: open; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: block.wide = !block.wide }
    }
    Flow {
        id: flow
        visible: block.wide
        x: 16; y: block.listY + 17 + 20; width: parent.width - 32; spacing: 8
        Repeater {
            model: block.words
            Item {
                id: word
                required property string modelData
                required property int index
                objectName: "word-" + index
                width: said.implicitWidth + 28; height: 33
                Plate { anchors.fill: parent; radius: 16.5; plain: true; color: Theme.dark ? on.hovered ? "#36363b" : "#29292e" : on.hovered ? "#e3e5e7" : "#f1f2f3" }
                Label { id: said; x: 14; height: 33; text: word.modelData; px: 14; bold: true; color: Theme.text1 }
                HoverHandler { id: on }
                Item { objectName: "blockDrop-" + word.index; visible: on.hovered; x: parent.width - 14; y: -4; width: 18; height: 18; Rectangle { anchors.centerIn: parent; width: 16; height: 16; radius: 8; antialiasing: true; color: Theme.text2; Icon { anchors.centerIn: parent; size: 10; name: "close"; color: Theme.page } } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: block.drop(word.modelData) } }
            }
        }
    }
}
