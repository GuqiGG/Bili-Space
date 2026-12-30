import QtQuick
import BiliSpace
import BiliSpace.Core

// 发动态
Item {
    id: box
    property var desk
    readonly property bool nest: true
    property var pics: []
    property bool album: false
    property bool secret: false
    property bool timed: false
    property bool sending: false
    // 附带的投票、预约、抽奖：{ kind id title }，视频和直播预约只能有一个
    property var extras: []
    function attach(made) { const slot = k => k === "video" || k === "live" ? "reserve" : k; extras = extras.filter(e => slot(e.kind) !== slot(made.kind)).concat([made]) }
    readonly property real extrasH: extras.length ? 40 : 0
    readonly property bool loading: pics.some(p => !p.up)
    readonly property bool ready: Account.signedIn && !sending && (words.text.trim().length > 0 || pics.length > 0 || extras.length > 0)
    readonly property int perRow: Math.max(1, Math.floor((width - 40 + 8) / 100))
    readonly property real picsH: album ? Math.ceil(Math.min(9, pics.length + 1) / perRow) * 100 + 2 : 0
    height: 78 + Math.max(40, words.height + 16) + 12 + picsH + extrasH + 32 + 12
    function focusIn() { words.focusIn() }
    function addFiles(list) {
        const room = 9 - pics.length
        if (list.length > room) desk.say("上传图片不得超过9张（￣∞￣）")
        if (room > 0) album = true
        for (const file of Array.from(list).slice(0, room)) {
            const src = String(file)
            pics = pics.concat([{ src: src, up: null }])
            Account.upload(file, (data, error) => {
                if (!box) return
                if (error || !data?.image_url) { box.pics = box.pics.filter(p => p.src !== src); box.desk.say(error || "上传失败"); return }
                box.pics = box.pics.map(p => p.src === src ? { src: src, up: { img_src: data.image_url, img_width: data.image_width, img_height: data.image_height, img_size: data.img_size } } : p)
            })
        }
    }
    function clear() { words.clear(); title.text = ""; pics = []; album = false; pill.topic = null; secret = false; timed = false; extras = [] }
    function fire() {
        if (!Account.signedIn) return desk.login()
        if (!ready) return
        if (loading) return desk.say("图片还在上传，稍等一下")
        if (timed) return desk.when(0, at => send(at))
        send(0)
    }
    function send(at) {
        sending = true
        desk.publish({ text: words.text.trim(), names: words.names(), title: title.text.trim(), pics: pics.map(p => p.up), topic: pill.topic, secret: secret, extras: extras, at: at }, good => { if (!box) return; box.sending = false; if (good) box.clear() })
    }
    Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#26262b" : "#fafafa" }
    TopicPill { id: pill; objectName: "publishTopic"; x: 20; y: 20; desk: box.desk }
    TextLine { id: title; name: "publishTitle"; x: 22; y: 50; width: parent.width - 90; height: 26; maximumLength: 20; px: 15; hint: "好的标题更容易获得支持，选填20字"; hintColor: Theme.text3; color: Theme.text1; onAccepted: words.focusIn(); onEscaped: box.desk.calm() }
    Label { visible: title.editing || !!title.text; anchors { right: parent.right; rightMargin: 24 } y: 50; height: 26; text: 20 - title.text.length; px: 13; color: Theme.text3 }
    WordBox { id: words; name: "publishWords"; x: 20; y: 78; width: parent.width - 40; desk: box.desk; pictures: true; hint: "有什么想和大家分享的？"; onFire: box.fire(); onPasted: file => box.addFiles([file]) }
    // ---- 图片
    Grid {
        visible: box.album
        x: 20; y: 78 + Math.max(40, words.height + 16) + 12
        columns: box.perRow; spacing: 8
        Repeater {
            model: box.pics
            Item {
                id: thumb
                required property var modelData
                required property int index
                width: 92; height: 92
                Rectangle { anchors.fill: parent; radius: 4; color: Theme.edge }
                Image { anchors.fill: parent; source: thumb.modelData.src; sourceSize.width: 200; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: thumb.modelData.up ? 1 : .4 }
                Label { visible: !thumb.modelData.up; anchors.centerIn: parent; text: "上传中"; px: 12; color: "white" }
                Rectangle { objectName: "publishDrop"; x: 72; y: 4; width: 16; height: 16; radius: 8; antialiasing: true; color: "#b3000000"; Icon { anchors.centerIn: parent; size: 10; name: "close"; color: "white" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: box.pics = box.pics.filter((p, i) => i !== thumb.index) } }
            }
        }
        Item {
            objectName: "publishAdd"
            visible: box.pics.length < 9
            width: 92; height: 92
            Canvas { anchors.fill: parent; property color ink: add.hovered ? "#00aeec" : "#80daf6"; onInkChanged: requestPaint(); onPaint: { const c = getContext("2d"); c.reset(); c.strokeStyle = ink; c.lineWidth = 1.6; c.setLineDash([3, 2.4]); c.beginPath(); c.roundedRect(1, 1, 90, 90, 4, 4); c.stroke() } }
            Icon { anchors.centerIn: parent; size: 40; stroke: 1.6; name: "plus"; color: add.hovered ? "#00aeec" : "#80daf6" }
            HoverHandler { id: add; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: box.desk.choose(box) }
        }
    }
    DropArea { anchors.fill: parent; enabled: Account.signedIn; onDropped: drop => { if (drop.hasUrls) { box.addFiles(drop.urls); words.focusIn() } } }
    // ---- 附带的东西
    Row {
        visible: box.extras.length > 0
        x: 20; y: parent.height - 84; spacing: 8
        Repeater {
            model: box.extras
            Item {
                id: bit
                required property var modelData
                objectName: "extra-" + modelData.kind
                width: Math.min(260, tagged.implicitWidth + 44); height: 30
                Plate { anchors.fill: parent; radius: 8; plain: true; color: Theme.dark ? "#2900aeec" : "#1f00aeec" }
                Label { id: tagged; x: 12; width: parent.width - 40; height: 30; elide: Text.ElideRight; raw: true; text: Tongue.say(({ vote: "投票", video: "视频预约", live: "直播预约", lottery: "转发抽奖" })[bit.modelData.kind]) + (bit.modelData.kind === "lottery" ? "" : "：" + bit.modelData.title); px: 13; color: "#00aeec" }
                Icon { objectName: "extraDrop-" + bit.modelData.kind; x: parent.width - 24; y: 8; size: 14; name: "close"; color: "#00aeec"; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: box.extras = box.extras.filter(e => e !== bit.modelData) } }
            }
        }
    }
    // ---- 工具
    component Tool: Item {
        id: tool
        property string icon
        property bool lit: false
        signal clicked
        width: 24; height: 24
        Icon { anchors.fill: parent; size: 24; name: tool.icon; color: tool.lit || on.hovered ? "#00aeec" : Theme.text3 }
        HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: tool.clicked() }
    }
    Item {
        x: 20; y: parent.height - 44; width: parent.width - 40; height: 32
        Tool { id: smile; objectName: "publishEmote"; y: 4; icon: "smile"; onClicked: box.desk.emotes(smile, text => words.insert(text)) }
        Tool { objectName: "publishPicture"; x: 40; y: 4; icon: "picture"; lit: box.album; onClicked: if (!Account.signedIn) box.desk.login(); else if (!box.pics.length) box.album = !box.album }
        Tool { objectName: "publishMention"; x: 80; y: 4; icon: "mention"; onClicked: words.insert("@") }
        Tool { id: adding; objectName: "publishAddMore"; x: 120; y: 4; icon: "plus"; lit: box.extras.length > 0; onClicked: if (!Account.signedIn) box.desk.login(); else box.desk.extra(adding, box) }
        Label { visible: box.secret; x: 164; height: 32; text: "仅自己可见"; px: 13; color: "#00aeec" }
        Label { anchors { right: sep.left; rightMargin: 12 } height: 32; text: words.text.length; px: 14; color: Theme.text3 }
        Rectangle { id: sep; x: gear.x - 13; y: 10; width: 1; height: 12; color: Theme.dark ? "#36363b" : "#c9ccd0" }
        Tool { id: gear; objectName: "publishGear"; x: parent.width - 106; y: 4; icon: "hexagon"; onClicked: box.desk.range(gear, box) }
        Item {
            objectName: "publishFire"
            x: parent.width - 70; width: 70; height: 32
            opacity: box.ready ? 1 : .5
            Plate { anchors.fill: parent; radius: 6; plain: true; color: go.hovered && box.ready ? "#40c5f1" : "#00aeec" }
            Label { anchors.centerIn: parent; text: box.sending ? "发布中" : box.timed ? "定时发布" : "发布"; px: 14; color: "white" }
            HoverHandler { id: go; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: box.fire() }
        }
    }
}
