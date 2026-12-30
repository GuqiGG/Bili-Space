import QtQuick
import QtQuick.Shapes
import BiliSpace
import BiliSpace.Core

// 画面上面那一条，照直播网页：头像、名字、一行轮着滚的小字、关注（关注以后变成粉丝团和大航海两半），右边是更多
Item {
    id: head
    property var room
    property bool open: false
    readonly property alias medals: medals
    readonly property var heat: scroll.lines
    readonly property bool mine: String(room.info?.uid ?? "") === String(Account.me.mid ?? "-")
    // 这个主播的粉丝牌
    readonly property var here: medals.list.find(m => m.target === String(head.room.info?.uid ?? "")) ?? null
    function shut() { open = false; medals.clear() }
    function calm() { open = false; medals.open = false }
    function amount(n) { return n > 1e8 ? (n / 1e8).toFixed(1) + " 亿" : n > 1e4 ? (n / 1e4).toFixed(1) + " 万" : String(n) }
    height: 52

    Picture {
        id: face
        x: 17; y: 8; width: 36; height: 36; circle: true; address: head.room.host?.info?.face ?? ""
        scale: over.hovered && !Theme.still ? 1.06 : 1
        Behavior on scale { NumberAnimation { duration: 200; easing: Curves.ease } }
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: head.room.desk.space(String(head.room.info.uid)) }
    }
    Item {
        id: words
        x: 59; y: 9; width: Math.min(180, Math.max(called.implicitWidth, scroll.width)); height: 34
        Label { id: called; width: parent.width; height: 16; elide: Text.ElideRight; raw: true; text: head.room.host?.info?.uname ?? ""; px: 14; color: near.hovered ? "#ff6699" : Theme.text1; HoverHandler { id: near; cursorShape: Qt.PointingHandCursor } Tap { onTapped: head.room.desk.space(String(head.room.info.uid)) } }
        // 多少人看过、多少点赞，三秒换一行，往上滚
        Item {
            id: scroll
            objectName: "liveHeat"
            readonly property var lines: [head.room.living ? head.room.watched : "未开播", head.room.cheers_ + head.room.total > 0 ? head.amount(head.room.cheers_ + head.room.total) + "点赞" : ""].filter(t => t)
            property int at: 0
            y: 18; width: Math.max(first.implicitWidth, second.implicitWidth); height: 16; clip: true
            onLinesChanged: { roll.stop(); belt.y = 0; at = 0 }
            Column { id: belt; Label { id: first; height: 16; text: scroll.lines[scroll.at] ?? ""; px: 11; color: Theme.text3 } Label { id: second; height: 16; text: scroll.lines[(scroll.at + 1) % Math.max(1, scroll.lines.length)] ?? ""; px: 11; color: Theme.text3 } }
            NumberAnimation { id: roll; target: belt; property: "y"; from: 0; to: -16; duration: Theme.still ? 1 : 500; easing: Curves.ease; onFinished: { scroll.at = (scroll.at + 1) % Math.max(1, scroll.lines.length); belt.y = 0 } }
            Timer { interval: 3000; repeat: true; running: head.visible && scroll.lines.length > 1; onTriggered: roll.restart() }
        }
    }
    // ---- 拉黑主播：点一次变成「确定拉黑？」，三秒内再点才算，之后可以撤销
    Item {
        id: knock
        objectName: "liveBlock"
        property bool armed: false
        property bool done: false
        property bool busy: false
        readonly property string who: String(head.room.info?.uid ?? "")
        onWhoChanged: armed = done = busy = false
        visible: Prefs.blacklistButtons && !head.mine && !!who
        x: pills.x + pills.width + 8; y: 15; width: say.implicitWidth + 20; height: 22
        opacity: busy ? .5 : 1
        Rectangle { anchors.fill: parent; radius: 11; antialiasing: true; color: knock.armed ? near2.hovered ? "#d84a4a" : "#e25d5d" : near2.hovered ? Theme.dark ? "#2effffff" : "#1a000000" : Theme.dark ? "#1affffff" : "#0d000000"; Behavior on color { ColorAnimation { duration: 160 } } }
        Label { id: say; anchors.centerIn: parent; text: knock.done ? "已拉黑 · 撤销" : knock.armed ? "确定拉黑？" : "拉黑主播"; px: 12; color: knock.armed ? "white" : Theme.text2 }
        HoverHandler { id: near2; cursorShape: Qt.PointingHandCursor }
        Timer { id: calmDown; interval: 3000; onTriggered: knock.armed = false }
        Tap {
            onTapped: {
                if (knock.busy) return
                if (!Account.signedIn) return head.room.desk.say("请先登录 B站")
                if (!knock.done && !knock.armed) { knock.armed = true; return calmDown.restart() }
                calmDown.stop(); knock.armed = false; knock.busy = true
                const who = knock.who, on = !knock.done
                Account.post("/x/relation/modify", { fid: who, act: on ? 5 : 6, re_src: 11 }, (data, error) => {
                    if (who !== knock.who) return
                    knock.busy = false
                    if (error && !(on && error.includes("拉黑"))) return head.room.desk.say(error)
                    knock.done = on
                    head.room.desk.say(on ? "已拉黑这位主播" : "已取消拉黑")
                })
            }
        }
    }
    // ---- 关注
    Item {
        id: pills
        visible: !head.mine
        x: words.x + words.width + 8; y: 15; height: 22
        width: head.room.friend ? left.width + right.width - 3 : 68
        Behavior on width { enabled: !Theme.still; NumberAnimation { duration: 300; easing: Curves.ease } }
        Item {
            objectName: "liveBond"
            anchors.fill: parent
            opacity: head.room.friend ? 0 : 1; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 200 } }
            scale: press.pressed ? .95 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
            Rectangle { anchors.fill: parent; radius: 11; antialiasing: true; color: ask.hovered ? "#ff85ad" : Theme.dark ? "#d44e7d" : "#ff6699"; Behavior on color { ColorAnimation { duration: 200 } } }
            Label { x: 10; height: 22; text: "关注"; px: 12; color: "white" }
            Rectangle { x: 40; y: 4; width: 14; height: 14; radius: 2; color: "#f3c3d3"; Rectangle { width: 12; height: 12; radius: 2; color: "white" } Label { width: 12; height: 12; horizontalAlignment: Text.AlignHCenter; text: "G"; px: 9; color: "#ff6699" } }
            Hint { text: "快捷键 G 关注主播"; shown: ask.hovered && !head.room.friend; under: true }
            HoverHandler { id: ask; cursorShape: Qt.PointingHandCursor }
            Tap { id: press; onTapped: head.room.bond() }
        }
        // 左半边粉丝团、右半边大航海，中间斜着切开
        component Half: Item {
            id: half
            property bool rear: false
            property color fill
            property string tip
            default property alias inside: slot.data
            readonly property alias hovered: hot.hovered
            signal clicked
            width: 48; height: 22
            opacity: head.room.friend ? 1 : 0; visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 200 } }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: hot.hovered ? Qt.darker(half.fill, Theme.dark ? .8 : 1.05) : half.fill
                    Behavior on fillColor { ColorAnimation { duration: 200 } }
                    PathSvg { path: half.rear ? `M7 0H${half.width - 11}a11 11 0 0 1 0 22H1Z` : `M11 0H${half.width}L${half.width - 6} 22H11a11 11 0 0 1 0 -22Z` }
                }
            }
            Item { id: slot; x: half.rear ? 3 : 0; width: parent.width - 3; height: 22; scale: touch.pressed ? .9 : hot.hovered && !Theme.still ? 1.12 : 1; Behavior on scale { NumberAnimation { duration: 200; easing: Curves.ease } } }
            Hint { text: half.tip; shown: hot.hovered; under: true }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { id: touch; onTapped: half.clicked() }
        }
        Half {
            id: left
            objectName: "liveMedal"
            fill: Theme.dark ? "#45303a" : "#ffeaf1"
            tip: head.here ? head.here.name + " " + head.here.level + " 级" : "粉丝牌"
            onClicked: { head.open = false; medals.flip() }
            // 没点亮的是灰的，里面写等级
            Icon { anchors.centerIn: parent; size: 17; name: "heart"; color: head.here && !head.here.lit ? "#a4a8ae" : "#f4486f"; inside: color }
            Label { visible: !!head.here; anchors.centerIn: parent; raw: true; text: head.here?.level ?? ""; px: 9; bold: true; color: "white" }
        }
        Half {
            id: right
            objectName: "liveGuard"
            rear: true
            x: left.width - 3
            fill: Theme.dark ? "#463b28" : "#fdebc3"
            tip: "大航海"
            onClicked: head.room.board()
            Icon { anchors.centerIn: parent; size: 17; name: "anchor"; color: "#f0a32e" }
        }
    }
    // ---- 更多
    Item {
        id: more
        objectName: "liveMore"
        anchors { right: parent.right; rightMargin: 15 } y: 8; width: 36; height: 36
        readonly property color ink: turn.hovered || head.open ? "#ff6699" : Theme.text1
        Rectangle { anchors.fill: parent; radius: 8; color: Qt.alpha(Theme.text3, turn.hovered || head.open ? .18 : .1); Behavior on color { ColorAnimation { duration: 200 } } }
        Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 4; size: 17; name: "ring"; color: more.ink }
        Label { y: 21; width: 36; height: 12; horizontalAlignment: Text.AlignHCenter; text: "更多"; px: 10; color: more.ink }
        HoverHandler { id: turn; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: { medals.open = false; head.open = !head.open } }
    }
    Item {
        id: sheet
        anchors { right: parent.right; rightMargin: 15 }
        width: 270; height: body.height + 20
        y: 50 + (head.open ? 0 : 12); z: 5
        opacity: head.open ? 1 : 0; visible: opacity > 0
        Behavior on y { NumberAnimation { duration: Theme.still ? 1 : 300; easing: Curves.ease } }
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 200 } }
        Shade { corner: 12; blur: 30; color: "#33000000" }
        Plate { anchors.fill: parent; radius: 12; plain: true; color: Theme.panel }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }
        Column {
            id: body
            x: 12; y: 12; width: parent.width - 24
            Row {
                spacing: 12; height: 84
                Picture { width: 126; height: 72; radius: 8; plain: true; address: head.room.info?.user_cover || head.room.info?.keyframe || "" }
                Column { spacing: 8; Label { width: 108; wrapMode: Text.Wrap; lines: 3; elide: Text.ElideRight; raw: true; text: head.room.info?.title ?? ""; px: 12; line: 16; color: Theme.text1 } Label { width: 108; elide: Text.ElideRight; raw: true; text: [head.room.info?.parent_area_name, head.room.info?.area_name].filter(t => t).join(" · "); px: 12; color: Theme.text3 } }
            }
            component Line: Item {
                id: line
                property string text
                property string icon
                signal clicked
                width: body.width; height: 44
                Rectangle { width: parent.width; height: 1; color: Theme.edge }
                Rectangle { anchors.fill: parent; anchors.topMargin: 1; radius: 4; color: lit.hovered ? Theme.bone : "transparent"; Behavior on color { ColorAnimation { duration: 150 } } }
                Icon { x: 4; anchors.verticalCenter: parent.verticalCenter; size: 20; name: line.icon; color: Theme.text1 }
                Label { x: 34; height: 44; text: line.text; px: 14; color: Theme.text1 }
                HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: { head.open = false; line.clicked() } }
            }
            Line { objectName: "liveCopy"; icon: "share"; text: "复制直播间地址"; onClicked: { App.copy("https://live.bilibili.com/" + head.room.number); head.room.desk.say("已复制") } }
            Line { objectName: "liveBrowser"; icon: "globe"; text: "在浏览器里打开"; onClicked: head.room.desk.web("https://live.bilibili.com/" + head.room.number) }
            Line { objectName: "liveMedals"; icon: "heart"; text: "粉丝牌"; onClicked: medals.flip() }
            Line { objectName: "liveUnbond"; visible: head.room.friend && !head.mine; icon: "close"; text: "取消关注"; onClicked: head.room.bond() }
        }
    }
    MedalPanel { id: medals; room: head.room; z: 5; x: Math.min(pills.x, head.width - width - 8); y: 50 }
}
