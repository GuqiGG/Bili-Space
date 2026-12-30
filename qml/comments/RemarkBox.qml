import QtQuick
import BiliSpace
import BiliSpace.Core

// 写评论的框：点进去以后出现表情、@ 和发布
Item {
    id: box
    property Talk talk
    // 回复谁；都空着就是发新评论
    property Remark root: null
    property Remark parentNote: null
    property var desk
    property string hint: talk?.hint ?? ""
    property bool sending: false
    // 点在这个范围里不算离开输入框，见 Main 的 pressedAt
    readonly property bool nest: true
    readonly property bool active: input.activeFocus || input.text.length > 0 || pics.length > 0
    readonly property alias text: input.text
    // 图：{ src 本机地址, up 传好以后的信息, bad }；只有发新评论能带图
    property var pics: []
    property bool share: false
    // @ 过谁：名字对应编号
    property var known: ({})
    readonly property bool loading: pics.some(p => !p.up)
    signal sent
    function addFiles(list) {
        if (root) return
        const room = 9 - pics.length
        if (list.length > room) talk.say("上传图片不得超过9张（￣∞￣）")
        for (const file of list.slice(0, room)) {
            const src = String(file)
            pics = pics.concat([{ src: src, up: null }])
            Account.upload(file, (data, error) => {
                if (!box) return
                if (error || !data?.image_url) { box.pics = box.pics.filter(p => p.src !== src); box.talk.say(error || "上传失败"); return }
                box.pics = box.pics.map(p => p.src === src ? { src: src, up: { img_src: data.image_url, img_width: data.image_width, img_height: data.image_height, img_size: data.img_size } } : p)
            })
        }
    }
    // 光标前面是「@几个字」就去找人
    function hunt() {
        const m = input.activeFocus && Account.signedIn ? input.text.slice(0, input.cursorPosition).match(/@([^\s@]{0,20})$/) : null
        if (!m) { desk.mention(null); return }
        desk.mention(caret, m[1], (name, mid) => {
            const end = input.cursorPosition, from = end - m[1].length
            // 这中间可能又打了字，重新找 @ 在哪
            const at = input.text.lastIndexOf("@", end - 1)
            input.remove(at < 0 ? from : at + 1, end)
            input.insert(input.cursorPosition, name + " ")
            box.known = Object.assign({}, box.known, { [name]: mid })
            input.forceActiveFocus()
        })
    }
    function focusIn() { input.forceActiveFocus() }
    function insert(text) { input.insert(input.cursorPosition, text); input.forceActiveFocus() }
    function fire() {
        const text = input.text.trim()
        if (sending || (!text && !pics.length)) return
        if (loading) { talk.say("图片还在上传，稍等一下"); return }
        sending = true
        const names = {}
        for (const name of Object.keys(known)) if (text.includes("@" + name)) names[name] = known[name]
        talk.send(text, root, parentNote, { names: names, pictures: pics.map(p => p.up), share: share }, good => { if (!box) return; box.sending = false; if (good) { input.clear(); box.pics = []; box.known = {}; box.sent() } })
    }
    implicitHeight: 49.6 + Math.max(0, field.height - 32) + (pics.length ? 80 : 0) + (active && Account.signedIn ? 42 : 0)

    Face { x: 16; y: 1; size: 48; member: Account.signedIn ? { avatar: Account.me.face ?? "", pendant: { image: Account.me.pendant ?? "" } } : { avatar: "https://i0.hdslb.com/bfs/face/member/noface.jpg" }; onClicked: if (!Account.signedIn) box.talk.login() }
    Item {
        x: 80; width: parent.width - 80; height: 17.6 + field.height + (box.pics.length ? 80 : 0)
        id: editor
        // 网页：鼠标放上去或者正在写，底色变成页面的颜色，边框深一点，0.2 秒过渡
        readonly property bool lit: box.active || (over.hovered && Account.signedIn)
        Plate {
            anchors.fill: parent; radius: 6; plain: true; borderWidth: 1
            color: editor.lit ? Theme.page : Theme.bone
            borderColor: Theme.dark ? (editor.lit ? "#4a4a52" : "#36363b") : (editor.lit ? "#c9ccd0" : "#e3e5e7")
            Behavior on color { ColorAnimation { duration: 200 } }
            Behavior on borderColor { ColorAnimation { duration: 200 } }
        }
        HoverHandler { id: over; enabled: Account.signedIn; cursorShape: Qt.IBeamCursor }
        // 点框里哪儿都能开始写，不用点准那一行字
        MouseArea { anchors.fill: parent; enabled: Account.signedIn; cursorShape: Qt.IBeamCursor; onPressed: { if (!input.activeFocus) input.cursorPosition = input.length; input.forceActiveFocus() } }
        // 没登录
        Row {
            visible: !Account.signedIn
            anchors.centerIn: parent
            spacing: 6
            Label { height: 26; text: "请先"; px: 13; color: Theme.text3 }
            WebButton { objectName: "talkLogin"; width: 50; height: 26; px: 13; text: "登录"; onClicked: box.talk.login() }
            Label { height: 26; text: "后发表评论 (・ω・)"; px: 13; color: Theme.text3 }
        }
        Flickable {
            id: field
            visible: Account.signedIn
            x: 8; y: 8.8; width: parent.width - 16; height: Math.max(32, Math.min(160, input.contentHeight / 8 + 14))
            clip: true
            interactive: false
            contentHeight: input.height / 8
            function show(r) { const top = r.y / 8, bottom = (r.y + r.height) / 8 + 14; if (top < contentY) contentY = top; else if (bottom > contentY + height) contentY = bottom - height }
            TextEdit {
                id: input
                objectName: box.root ? "replyInput" : "talkInput"
                width: field.width * 8
                height: Math.max(field.height * 8, contentHeight + 14 * 8)
                scale: .125
                transformOrigin: Item.TopLeft
                topPadding: 7 * 8
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                selectByMouse: true
                color: Theme.text1
                selectionColor: Qt.alpha(Theme.accent, .45)
                selectedTextColor: Theme.text1
                font.family: Theme.font
                font.pixelSize: 14 * 8
                cursorDelegate: Rectangle { width: 9; color: Theme.text1; visible: input.cursorVisible }
                onCursorRectangleChanged: field.show(cursorRectangle)
                onTextChanged: { if (length > 1000) remove(1000, length); Qt.callLater(box.hunt) }
                onCursorPositionChanged: Qt.callLater(box.hunt)
                onActiveFocusChanged: Qt.callLater(box.hunt)
                Accessible.name: box.hint
                Keys.priority: Keys.BeforeItem
                Keys.onPressed: event => {
                    if (box.desk.mentionKey(event.key)) { event.accepted = true; return }
                    if (!box.root && event.matches(StandardKey.Paste)) { const file = App.pasted(); if (String(file)) { box.addFiles([file]); event.accepted = true; return } }
                    if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ControlModifier)) { box.fire(); event.accepted = true }
                    else if (event.key === Qt.Key_Escape) { box.desk.calm(); event.accepted = true }
                }
            }
        }
        // 光标在哪，@ 的框跟着它
        Item { id: caret; x: 8 + input.cursorRectangle.x / 8; y: 8.8 + input.cursorRectangle.y / 8 - field.contentY; width: 1; height: 18 }
        Row {
            visible: box.pics.length > 0
            x: 8; y: 12 + field.height; spacing: 6
            Repeater {
                model: box.pics
                Item {
                    id: thumb
                    required property var modelData
                    required property int index
                    width: 68; height: 68
                    Rectangle { anchors.fill: parent; radius: 4; color: Theme.edge }
                    Image { anchors.fill: parent; source: thumb.modelData.src; sourceSize.width: 160; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: thumb.modelData.up ? 1 : .4 }
                    Label { visible: !thumb.modelData.up; anchors.centerIn: parent; text: "上传中"; px: 11; color: "white" }
                    Rectangle {
                        objectName: "pictureDrop"
                        x: 50; y: 2; width: 16; height: 16; radius: 8; antialiasing: true; color: "#b3000000"
                        Icon { anchors.centerIn: parent; size: 10; name: "close"; color: "white" }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        Tap { onTapped: box.pics = box.pics.filter((p, i) => i !== thumb.index) }
                    }
                }
            }
            Item {
                visible: box.pics.length < 9 && parent.width + 74 < box.width - 90
                width: 68; height: 68
                Rectangle { anchors.fill: parent; radius: 4; antialiasing: true; color: "transparent"; border { width: 1; color: Theme.edge } }
                Icon { anchors.centerIn: parent; size: 22; name: "plus"; color: Theme.text3 }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: box.desk.choose(box) }
            }
        }
        DropArea { anchors.fill: parent; enabled: Account.signedIn && !box.root; onDropped: drop => { if (drop.hasUrls) { box.addFiles(drop.urls); input.forceActiveFocus() } } }
        Label { visible: Account.signedIn && !input.text && !input.preeditText; x: 16; y: 8.8; width: parent.width - 32; height: 32; elide: Text.ElideRight; text: box.hint; px: 14; color: Theme.text3 }
    }
    // 没写进去的按键（比如到头了的方向键）不要漏给播放器
    Keys.onPressed: event => event.accepted = true
    Item {
        visible: box.active && Account.signedIn
        x: 80; y: 59.6 + Math.max(0, field.height - 32) + (box.pics.length ? 80 : 0); width: parent.width - 80; height: 32
        component Tool: Item {
            id: tool
            property string icon
            signal clicked
            width: 32; height: 26; y: 3
            Rectangle { anchors.fill: parent; radius: 4; antialiasing: true; color: Theme.page; border { width: 1; color: Theme.dark ? "#36363b" : "#e3e5e7" } }
            Icon { anchors.centerIn: parent; size: 16; name: tool.icon; color: on.hovered ? "#00aeec" : Theme.text2 }
            HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: tool.clicked() }
        }
        Tool { id: smile; objectName: box.root ? "replyEmote" : "talkEmote"; icon: "smile"; onClicked: box.desk.emotes(smile, text => box.insert(text)) }
        Tool { x: 38; objectName: box.root ? "replyMention" : "talkMention"; icon: "mention"; onClicked: box.insert("@") }
        Tool { visible: !box.root; x: 76; objectName: "talkPicture"; icon: "picture"; onClicked: box.desk.choose(box) }
        Tick { visible: !box.root && box.width > 480; objectName: "talkShare"; x: 132; y: 8; text: "同时转发到我的动态"; ink: Theme.text2; rim: Theme.text3; checked: box.share; onToggled: on => box.share = on }
        WebButton { objectName: box.root ? "replySend" : "talkSend"; anchors.right: parent.right; width: 70; height: 32; px: 16; hover: "#00aeec"; opacity: (input.text.trim() || box.pics.length || hovered) && !box.sending ? 1 : .5; text: "发布"; onClicked: box.fire() }
    }
}
