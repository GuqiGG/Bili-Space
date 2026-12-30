import QtQuick
import BiliSpace
import BiliSpace.Core

// 右边的弹幕栏。往上翻的时候不自动滚，下面出一个「新弹幕」
Item {
    id: chat
    property var room
    property alias rows: rows
    property bool stuck: true
    property int fresh: 0
    signal say(string text)
    signal shoot(string unique)
    // 弹幕、观众两页
    property bool crowded: false
    readonly property alias emotes: emotes
    readonly property bool typing: input.activeFocus
    readonly property alias notes: notes
    readonly property alias crowdList: crowd
    function shut() { crowded = false; emotes.clear(); crowd.clear(); notes.clear(); input.text = "" }
    ListModel { id: rows }
    function clear() { rows.clear(); stuck = true; fresh = 0 }
    function put(row) {
        rows.append(Object.assign({ kind: "say", name: "", text: "", mid: "", badge: "", badgeLevel: 0, badgeColor: "#5866c7", captain: 0, host: false, price: 0, color: "", emote: "", emoteW: 0, emoteH: 0, mine: false, icon: "" }, row))
        if (rows.count > 240) rows.remove(0, 40)
        if (stuck) Qt.callLater(list.positionViewAtEnd); else fresh++
    }
    function catchUp() { stuck = true; fresh = 0; list.positionViewAtEnd() }
    // 点进输入框，下面那块从 60 长到 80
    property real foot: input.activeFocus ? 80 : 60
    Behavior on foot { enabled: !Theme.still; NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: [.25, .8, .25, 1, 1, 1] } }
    // 点赞：从按钮上飘起来一串小心
    function puff() { if (!Theme.still) for (let i = 0; i < 3; i++) hearts.createObject(like, { late: i * 90 }) }
    Component {
        id: hearts
        Item {
            id: one
            property int late: 0
            readonly property real side: (Math.random() - .5) * 60
            readonly property string hue: ["#ff6699", "#ff85ad", "#ffb027", "#7cc8ff", "#b48cff"][Math.floor(Math.random() * 5)]
            property real k: 0
            z: 20
            x: 12 - 9 + Math.sin(k * 5) * side * k; y: 2 - 92 * k; width: 18; height: 18
            opacity: k <= 0 ? 0 : Math.min(1, (1 - k) * 2.2)
            scale: .5 + Math.min(1, k * 4) * .6
            Icon { anchors.fill: parent; size: 18; name: "heart"; color: one.hue; inside: one.hue }
            SequentialAnimation on k { PauseAnimation { duration: one.late } NumberAnimation { from: 0; to: 1; duration: 1100; easing.type: Easing.OutQuad } ScriptAction { script: one.destroy() } }
        }
    }
    Shade { corner: 16; blur: 8; offset: Qt.vector2d(0, 2); color: "#14000000" }
    Plate { anchors.fill: parent; radius: 16; plain: true; color: Theme.dark ? "#1c1c1f" : "#ffffff" }
    // ---- 上面：房间观众，前七名的头像。点一下展开整张榜
    Item {
        id: rank
        objectName: "liveCrowdTab"
        width: parent.width; height: 31
        readonly property color ink: atop.hovered ? "#ff6699" : Theme.text1
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; height: 31; spacing: 4
            Label { height: 31; text: chat.room.crowd ? "房间观众(" + chat.room.crowd + ")" : "房间观众"; px: 12; bold: true; color: rank.ink }
            Icon { anchors.verticalCenter: parent.verticalCenter; size: 10; name: "chevron"; color: rank.ink; rotation: chat.crowded ? 180 : 0; Behavior on rotation { NumberAnimation { duration: Theme.still ? 1 : 250; easing: Curves.ease } } }
        }
        HoverHandler { id: atop; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: chat.crowded = !chat.crowded }
    }
    Row {
        x: 12; y: 36; height: 50
        opacity: chat.crowded ? 0 : 1; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 200 } }
        Repeater {
            model: crowd.list.slice(0, 7)
            Item {
                id: seat
                required property var modelData
                required property int index
                width: (chat.width - 24) / 7; height: 50
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter; width: 32; height: 32
                    scale: here.hovered && !Theme.still ? 1.12 : 1
                    Behavior on scale { NumberAnimation { duration: 200; easing: Curves.ease } }
                    Rectangle { visible: seat.index < 3; anchors.fill: parent; anchors.margins: -1.5; radius: 18; antialiasing: true; color: ["#ffb21a", "#8fa9c4", "#c98b5d"][seat.index] ?? "transparent" }
                    Picture { anchors.fill: parent; circle: true; address: seat.modelData.face }
                }
                Label { y: 35; width: parent.width - 2; height: 14; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; raw: true; text: seat.modelData.name; px: 10; color: here.hovered ? "#ff6699" : Theme.text3 }
                HoverHandler { id: here; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: chat.room.desk.space(seat.modelData.mid) }
            }
        }
    }
    Label { visible: !crowd.list.length && !chat.crowded; y: 36; width: parent.width; height: 44; horizontalAlignment: Text.AlignHCenter; text: "还没有人上榜"; px: 12; color: Theme.text3 }
    CrowdList {
        id: crowd
        objectName: "crowdList"
        room: chat.room; wide: chat.crowded
        opacity: chat.crowded ? 1 : 0; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 200 } }
        y: 33 + (chat.crowded || Theme.still ? 0 : -14); width: parent.width; height: parent.height - 41
        Behavior on y { NumberAnimation { duration: 250; easing: Curves.ease } }
    }
    NoteStrip { id: notes; room: chat.room; visible: height > 0 && !chat.crowded; y: 94; z: 2; width: parent.width }
    ListView {
        id: list
        objectName: "liveChat"
        visible: !chat.crowded
        x: 15; y: 96 + notes.height; width: parent.width - 24; height: parent.height - y - chat.foot
        clip: true; model: rows; spacing: 10
        onHeightChanged: if (chat.stuck) Qt.callLater(positionViewAtEnd)
        // 最上面一张卡片：标题和分区
        header: Item {
            width: list.width; height: card.height + 14
            Rectangle {
                id: card
                x: -3; y: 4; width: parent.width - 3; height: named.implicitHeight + 48; radius: 6; color: Theme.bone
                Label { id: named; x: 12; y: 12; width: parent.width - 24; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; raw: true; text: chat.room.info?.title ?? ""; px: 14; line: 20; color: Theme.text1 }
                Label { x: 12; anchors { bottom: parent.bottom; bottomMargin: 12 } width: parent.width - 24; height: 18; elide: Text.ElideRight; raw: true; text: [chat.room.info?.parent_area_name, chat.room.info?.area_name].filter(t => t).join(" · "); px: 12; color: Theme.text2 }
            }
        }
        footer: Item { width: 1; height: 5 }
        interactive: false; boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 200
        onContentYChanged: if (contentHeight - contentY - height < 12) { chat.stuck = true; chat.fresh = 0 }
        WheelHandler { onWheel: event => { list.contentY = Math.max(list.originY, Math.min(list.originY + list.contentHeight - list.height, list.contentY - event.angleDelta.y * .8)); chat.stuck = list.originY + list.contentHeight - list.contentY - list.height < 12 } }
        delegate: Item {
            id: line
            required property string kind
            required property string name
            required property string text
            required property string mid
            required property string badge
            required property int badgeLevel
            required property string badgeColor
            required property bool host
            required property bool mine
            required property int price
            required property string color
            required property string emote
            required property int emoteW
            required property int emoteH
            required property string icon
            readonly property bool quiet: kind === "enter" || kind === "gift" || kind === "note"
            width: list.width
            height: kind === "super" ? supers.height + 34 : words.implicitHeight + (emote ? 44 : 0)
            Item {
                visible: line.kind === "super"
                width: parent.width; height: parent.height
                Plate { anchors.fill: parent; radius: 6; plain: true; color: line.color || "#2a60b2" }
                Label { x: 10; y: 6; width: parent.width - 80; height: 18; elide: Text.ElideRight; raw: true; text: line.name; px: 13; bold: true; color: "white" }
                Label { anchors { right: parent.right; rightMargin: 10 } y: 6; height: 18; text: "¥" + line.price; px: 13; bold: true; color: "white" }
                Label { id: supers; x: 10; y: 26; width: parent.width - 20; wrapMode: Text.Wrap; text: line.text; px: 14; line: 20; color: "white" }
            }
            HoverHandler { id: over }
            Plate { id: medal; visible: !!line.badge && line.kind === "say"; y: 2; width: tag.implicitWidth + 12; height: 16; radius: 8; plain: true; color: line.badgeColor; Label { id: tag; anchors.centerIn: parent; text: line.badge + " " + line.badgeLevel; px: 10; color: "white" } }
            RichLabel {
                id: words
                visible: line.kind !== "super"
                width: parent.width
                px: 12; line: 20; indent: medal.visible ? medal.width + 4 : 0
                color: line.quiet ? Theme.text3 : over.hovered && line.kind === "say" ? "#00aeec" : Theme.text1
                function safe(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") }
                // [笑] 这种小表情换成图；礼物后面跟一张小图
                function worded(t) { return safe(t).replace(/\[[^\[\]]{1,12}\]/g, w => { const url = chat.room.emoteWords[w]; return url ? "<img src=\"" + url + "\" width=\"" + grow(20) + "\" height=\"" + grow(20) + "\" align=\"middle\">" : w }) + (line.icon ? " <img src=\"" + line.icon + "\" width=\"" + grow(20) + "\" height=\"" + grow(20) + "\" align=\"middle\">" : "") }
                html: "<a href=\"mid:" + line.mid + "\" style=\"color:" + (line.mine ? "#fb7299" : line.host ? "#ff7f24" : Theme.text3) + ";text-decoration:none\">" + safe(line.name) + "</a>" + (line.kind === "say" ? "：" : " ") + (line.emote ? "" : worded(line.text))
                onLink: href => { const who = href.slice(4); if (who && who !== "0") chat.room.desk.space(who) }
            }
            Picture { visible: !!line.emote; y: words.implicitHeight + 2; height: 40; width: line.emoteH > 0 ? Math.min(160, 40 * line.emoteW / line.emoteH) : 40; plain: true; full: true; address: line.emote }
        }
    }
    Item {
        visible: chat.fresh > 0 && !chat.stuck && !chat.crowded
        objectName: "liveFresh"
        anchors.horizontalCenter: parent.horizontalCenter; y: list.y + list.height - 36
        width: hint.implicitWidth + 28; height: 28
        Plate { anchors.fill: parent; radius: 14; plain: true; color: "#fb7299" }
        Label { id: hint; anchors.centerIn: parent; text: chat.fresh + " 条新弹幕"; px: 12; color: "white" }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: chat.catchUp() }
    }
    LiveEmotes { id: emotes; room: chat.room; z: 3; x: (parent.width - width) / 2; y: parent.height - chat.foot - height - 2; onWrite: text => { input.insert(input.cursorPosition, text); input.forceActiveFocus() } onShoot: unique => chat.shoot(unique) }
    // ---- 输入框。鼠标放上去边框泛粉；点进去长高、出粉框，右边的点赞收起来，都是 0.3 秒
    Item {
        id: box
        visible: !chat.crowded
        y: parent.height - chat.foot; width: parent.width; height: chat.foot
        readonly property bool nest: true
        readonly property bool editing: input.activeFocus
        function fire() { if (!input.text.trim()) return; chat.say(input.text.trim()); input.text = "" }
        Rectangle {
            id: field
            x: 8; y: 8; width: parent.width - 16 - (box.editing ? 0 : 61); height: chat.foot - 16
            Behavior on width { enabled: !Theme.still; NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: [.25, .8, .25, 1, 1, 1] } }
            radius: 6; antialiasing: true
            color: Theme.bone
            border { width: box.editing ? 2 : 1; color: box.editing ? "#ff6699" : inn.hovered && Account.signedIn ? "#99ff6699" : "#00ff6699" }
            Behavior on border.color { ColorAnimation { duration: 300 } }
            HoverHandler { id: inn; cursorShape: Account.signedIn ? Qt.IBeamCursor : Qt.ArrowCursor }
            Tap { enabled: Account.signedIn; onTapped: input.forceActiveFocus() }
            Row { visible: !Account.signedIn; x: 14; height: parent.height; Label { height: parent.height; text: "游客状态无法输入弹幕，请先"; px: 12; color: Theme.text3 } Label { objectName: "liveLogin"; height: parent.height; text: "登录"; px: 12; color: "#00aeec"; underline: door.hovered; HoverHandler { id: door; cursorShape: Qt.PointingHandCursor } Tap { onTapped: chat.room.desk.login() } } }
            Flickable {
                id: pane
                visible: Account.signedIn
                x: 14; y: box.editing ? 9 : (parent.height - 18) / 2; width: parent.width - x - 40; height: box.editing ? parent.height - 16 : 18
                clip: true; interactive: false; contentHeight: input.height / 8
                function show(r) { const top = r.y / 8, bottom = (r.y + r.height) / 8; if (top < contentY) contentY = top; else if (bottom > contentY + height) contentY = bottom - height }
                TextEdit {
                    id: input
                    objectName: "liveInput"
                    enabled: Account.signedIn
                    width: pane.width * 8; height: Math.max(pane.height * 8, contentHeight)
                    scale: .125; transformOrigin: Item.TopLeft
                    wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true
                    color: Theme.text1; selectionColor: Qt.alpha("#ff6699", .4); selectedTextColor: Theme.text1
                    font.family: Theme.font; font.pixelSize: 13 * 8
                    cursorDelegate: Rectangle { width: 9; color: "#ff6699"; visible: input.cursorVisible }
                    onCursorRectangleChanged: pane.show(cursorRectangle)
                    // 弹幕只有一行，粘进来的换行去掉；最多四十个字
                    onTextChanged: { if (/[\r\n]/.test(text)) text = text.replace(/[\r\n]+/g, " "); else if (length > 40) remove(40, length) }
                    Accessible.name: "发个弹幕互动一下"
                    Keys.priority: Keys.BeforeItem
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { box.fire(); event.accepted = true }
                        else if (event.key === Qt.Key_Escape) { emotes.open = false; chat.room.screen.forceActiveFocus(); event.accepted = true }
                    }
                }
            }
            Label { visible: Account.signedIn && !input.text && !input.preeditText; x: 14; y: pane.y; width: pane.width; height: 18; elide: Text.ElideRight; text: "发个弹幕互动一下"; px: 13; color: Theme.text3 }
            component Knob: Item {
                id: knob
                property string icon
                property string tip
                property bool on: false
                property bool full: false
                signal clicked
                width: 24; height: 24
                scale: push.pressed ? .88 : near.hovered && !Theme.still ? 1.12 : 1
                Behavior on scale { NumberAnimation { duration: 200; easing: Curves.ease } }
                Rectangle { visible: knob.full; anchors.fill: parent; radius: 12; antialiasing: true; color: near.hovered ? "#ff85ad" : "#ff6699"; Behavior on color { ColorAnimation { duration: 200 } } }
                Icon { anchors.centerIn: parent; size: knob.full ? 14 : 21; name: knob.icon; color: knob.full ? "white" : knob.on || near.hovered ? "#ff6699" : Theme.text2; Behavior on color { ColorAnimation { duration: 200 } } }
                Hint { text: knob.tip; shown: near.hovered && !!knob.tip }
                HoverHandler { id: near; cursorShape: Qt.PointingHandCursor }
                Tap { id: push; onTapped: knob.clicked() }
            }
            Knob {
                objectName: "liveEmote"; icon: "smile"; tip: "表情"; on: emotes.open
                x: parent.width - 32; y: box.editing ? parent.height - 30 : (parent.height - 24) / 2
                Behavior on y { enabled: !Theme.still; NumberAnimation { duration: 300; easing: Curves.ease } }
                onClicked: { chat.room.head.calm(); emotes.flip() }
            }
            Knob {
                objectName: "liveSend"; icon: "plane"; full: true
                x: parent.width - 32; y: 6
                opacity: box.editing ? 1 : 0; visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 200 } }
                onClicked: box.fire()
            }
        }
        Item {
            objectName: "liveNote"
            x: parent.width - 61; y: 18; width: 24; height: 24
            opacity: box.editing ? 0 : 1; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 300 } }
            Icon { anchors.centerIn: parent; size: 21; name: "coinNote"; color: "#ffb027"; scale: poke.pressed ? .85 : bill.hovered && !Theme.still ? 1.15 : 1; Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } } }
            Hint { text: "醒目留言"; shown: bill.hovered }
            HoverHandler { id: bill; cursorShape: Qt.PointingHandCursor }
            Tap { id: poke; onTapped: chat.room.superb.ask() }
        }
        Item {
            id: like
            objectName: "liveLike"
            x: parent.width - 32; y: 18; width: 24; height: 24
            opacity: box.editing ? 0 : 1; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 300 } }
            property bool done: false
            Icon { anchors.centerIn: parent; size: 22; name: "heart"; color: "#ff6699"; inside: thumb.hovered || like.done ? "#ff6699" : "transparent"; scale: dab.pressed ? .8 : thumb.hovered && !Theme.still ? 1.15 : 1; Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } } }
            Hint { text: "按“k”快捷键也可快速点赞"; shown: thumb.hovered && !like.done; anchors.horizontalCenter: undefined; x: parent.width - width }
            HoverHandler { id: thumb; cursorShape: Qt.PointingHandCursor }
            Tap { id: dab; onTapped: { like.done = true; chat.room.cheer() } }
        }
    }
    MouseArea { z: -1; anchors.fill: parent; onClicked: chat.room.screen.forceActiveFocus() }
}
