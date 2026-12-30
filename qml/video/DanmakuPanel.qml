import QtQuick
import BiliSpace
import BiliSpace.Core

// 弹幕设置，两页：常用的，和「高级设置」。文字和位置照网页
StageMenu {
    id: panel
    property int page: 0
    property bool shadeable: false
    width: page === 1 ? 266 : 320
    height: page === 1 ? 250 : 366
    clip: true
    Behavior on width { enabled: panel.open && !Theme.still; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    Behavior on height { enabled: panel.open && !Theme.still; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    onVisibleChanged: if (!visible) page = 0

    component Bar: Item {
        id: line
        property string text
        property string key
        property real from: 0
        property real to: 100
        property real step: 1
        property int dots: 0
        property var show: v => v + "%"
        readonly property real k: (Prefs[key] - from) / (to - from)
        width: 280; height: 16
        Label { height: 16; text: line.text; color: "white"; px: 12; bold: true }
        MouseArea {
            x: 58; y: -5; width: 171; height: 26
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Slider
            Accessible.name: line.text
            function move(at) { const v = line.from + Math.max(0, Math.min(1, (at - 6) / 159)) * (line.to - line.from); Prefs[line.key] = Math.round(v / line.step) * line.step }
            onPressed: mouse => move(mouse.x)
            onPositionChanged: mouse => { if (pressed) move(mouse.x) }
            Rectangle { y: 10; width: 171; height: 6; radius: 3; color: "#33ffffff" }
            Rectangle { y: 10; width: 6 + 159 * line.k; height: 6; radius: 3; color: "#00aeec" }
            Repeater { model: line.dots; Rectangle { required property int index; x: 4 + 159 * index / (line.dots - 1); y: 11; width: 4; height: 4; radius: 2; color: "white" } }
            Rectangle { x: 159 * line.k; y: 7; width: 12; height: 12; radius: 6; antialiasing: true; color: "white" }
        }
        Label { x: 237; height: 16; text: line.show(Prefs[line.key]); color: "#ccffffff"; px: 12 }
    }
    component Flat: Item {
        id: flat
        property string text
        signal clicked
        width: 134; height: 24
        Rectangle { anchors.fill: parent; radius: 2; color: tip.hovered ? "#66ffffff" : "#4dffffff" }
        Label { anchors.centerIn: parent; text: flat.text; color: "white"; px: 12; bold: true }
        HoverHandler { id: tip; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: flat.clicked() }
    }
    // 一排里选一个
    component Pick: Item {
        id: pick
        property string text
        property string key
        property var choices: []
        width: 280; height: 26
        Rectangle { anchors.fill: parent; radius: 2; color: "#4dffffff" }
        Label { x: 10; anchors.verticalCenter: parent.verticalCenter; text: pick.text; color: "white"; px: 12; bold: true }
        Row {
            anchors.right: parent.right
            Repeater {
                model: pick.choices
                Item {
                    id: choice
                    required property int index
                    required property string modelData
                    width: 53.6; height: 26
                    Rectangle { visible: choice.index > 0; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 12; color: "#4dffffff" }
                    Label { anchors.centerIn: parent; text: choice.modelData; px: 12; bold: true; color: Prefs[pick.key] === choice.index ? "#00aeec" : "white" }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: Prefs[pick.key] = choice.index }
                }
            }
        }
    }

    // ---- 第一页
    Item {
        width: 320; height: 366
        visible: x > -320
        x: panel.page ? -320 : 0
        Behavior on x { enabled: panel.open && !Theme.still; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Label { x: 20; y: 12; height: 16; text: "按类型过滤"; color: "white"; px: 12; bold: true }
        Repeater {
            model: [["滚动", "scroll", "dmRoll"], ["固定", "fixed", "dmFixed"], ["彩色", "color", "dmColor"], ["高级", "special", "dmStar"]]
            Item {
                id: kind
                required property int index
                required property var modelData
                readonly property bool gone: Prefs.dmHidden.includes(modelData[1])
                objectName: "dm-" + modelData[1]
                x: 20 + index * 50; y: 33; width: 28; height: 44
                Accessible.role: Accessible.CheckBox
                Accessible.name: modelData[0]
                Accessible.checked: gone
                Icon { size: 28; name: kind.modelData[2]; color: kind.gone ? "#00aeec" : "#e6ffffff" }
                Rectangle { visible: kind.gone; x: 2; y: 13; width: 24; height: 2; rotation: 45; radius: 1; antialiasing: true; color: "#00aeec" }
                Label { anchors.horizontalCenter: parent.horizontalCenter; y: 28; height: 16; text: kind.modelData[0]; px: 12; color: kind.gone ? "#00aeec" : "white" }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: Prefs.dmHidden = kind.gone ? Prefs.dmHidden.filter(x => x !== kind.modelData[1]) : Prefs.dmHidden.concat([kind.modelData[1]]) }
            }
        }
        Tick { x: 20; y: 87; text: "弹幕随屏幕缩放"; checked: Prefs.dmFit; onToggled: on => Prefs.dmFit = on }
        Tick { x: 132; y: 87; text: "防挡字幕"; checked: Prefs.dmSpare; onToggled: on => Prefs.dmSpare = on }
        // 不是每个视频都有遮罩，没有的点不了
        Tick { objectName: "dmShade"; x: 208; y: 87; text: "智能防挡弹幕"; enabled: panel.shadeable; opacity: enabled ? 1 : .4; checked: Prefs.dmShade; onToggled: on => Prefs.dmShade = on }
        Flat { x: 20; y: 115; objectName: "dmWords"; text: "弹幕观看屏蔽词"; onClicked: panel.page = 2 }
        Flat { x: 166; y: 115; objectName: "dmSync"; text: "同步屏蔽列表"; onClicked: panel.sync() }
        Bar { x: 20; y: 153; text: "显示区域"; key: "dmArea"; from: 0; to: 100; step: 25; dots: 5 }
        Pick { x: 20; y: 179; text: "弹幕密度"; key: "dmDensity"; choices: ["正常", "较多", "重叠"] }
        Bar { x: 20; y: 221; text: "不透明度"; key: "dmOpacity"; from: 10; to: 100 }
        Bar { x: 20; y: 253; text: "弹幕字号"; key: "dmSize"; from: 50; to: 170 }
        Bar { x: 20; y: 285; text: "弹幕速度"; key: "dmPace"; from: 40; to: 160; step: 30; dots: 5; show: v => v < 55 ? "极慢" : v < 85 ? "较慢" : v < 115 ? "适中" : v < 145 ? "较快" : "极快" }
        Rectangle { x: 20; y: 326; width: 280; height: .8; color: "#26ffffff" }
        Item {
            objectName: "dmMore"
            x: 20; y: 334; width: 280; height: 24
            Label { height: 24; text: "高级设置"; color: "white"; px: 12; bold: true }
            Icon { anchors { right: parent.right; verticalCenter: parent.verticalCenter } size: 14; name: "right"; color: "white" }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: panel.page = 1 }
        }
    }
    // ---- 第二页
    component Back: Item {
        id: back
        property string text
        width: parent.width; height: 32
        Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; size: 14; name: "right"; rotation: 180; color: "white" }
        Label { x: 37; height: 32; text: back.text; color: "white"; px: 12; bold: true }
        Rectangle { y: 32; width: parent.width; height: .8; color: "#26ffffff" }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: panel.page = 0 }
    }
    Item {
        width: 266; height: 250
        visible: panel.page === 1
        Back { text: "更多弹幕设置" }
        Tick { x: 20; y: 45; text: "弹幕速度同步播放倍数"; checked: Prefs.dmSync; onToggled: on => Prefs.dmSync = on }
        Label { x: 20; y: 73; height: 16; text: "弹幕字体"; color: "white"; px: 12; bold: true }
        Item {
            id: face
            readonly property var all: [["SimHei", "黑体"], ["SimSun", "宋体"], ["NSimSun", "新宋体"], ["FangSong", "仿宋"], ["Microsoft YaHei", "微软雅黑"], ["Microsoft YaHei Light", "微软雅黑 Light"], ["Noto Sans SC DemiLight", "Noto Sans DemiLight"], ["Noto Sans SC", "Noto Sans Regular"]]
            property bool open: false
            objectName: "dmFace"
            x: 20; y: 93; width: 164; height: 22; z: 2
            Rectangle { anchors.fill: parent; radius: 2; color: "#4dffffff" }
            Label { x: 10; height: 22; text: face.all.find(f => f[0] === Prefs.dmFont)?.[1] ?? "黑体"; color: "white"; px: 12 }
            Icon { anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } size: 12; name: "right"; rotation: face.open ? -90 : 90; color: "white" }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: face.open = !face.open }
        }
        Tick { x: 198; y: 96; text: "粗体"; checked: Prefs.dmBold; onToggled: on => Prefs.dmBold = on }
        Label { x: 20; y: 127; height: 16; text: "描边类型"; color: "white"; px: 12; bold: true }
        Row {
            x: 20; y: 147; spacing: 1
            Repeater {
                model: ["重墨", "描边", "45°投影"]
                Item {
                    id: edge
                    required property int index
                    required property string modelData
                    objectName: "dm-edge-" + index
                    width: 74.6; height: 20
                    Rectangle { anchors.fill: parent; radius: 2; color: Prefs.dmEdge === edge.index ? "#00aeec" : "#4dffffff" }
                    Label { anchors.centerIn: parent; text: edge.modelData; px: 12; color: "white" }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: Prefs.dmEdge = edge.index }
                }
            }
        }
        Rectangle { y: 179; width: parent.width; height: .8; color: "#26ffffff" }
        Flat { objectName: "dmReset"; x: 20; y: 189; width: 116; height: 22; text: "恢复默认设置"; onClicked: { for (const [k, v] of Object.entries({ dmHidden: [], dmFit: true, dmSpare: false, dmShade: true, dmArea: 100, dmDensity: 0, dmOpacity: 80, dmSize: 100, dmPace: 100, dmSync: true, dmFont: "SimHei", dmBold: true, dmEdge: 0 })) Prefs[k] = v } }
        Rectangle {
            visible: face.open
            x: 20; y: 116; z: 3; width: 164; height: 132; radius: 2; color: "#f2282828"
            Smooth {
                anchors.fill: parent
                contentHeight: 8 * 24
                Column {
                    Repeater {
                        model: face.all
                        Item {
                            id: one
                            required property var modelData
                            objectName: "dm-face-" + modelData[0]
                            width: 164; height: 24
                            Rectangle { anchors.fill: parent; color: "white"; opacity: hot.hovered ? .15 : 0 }
                            Label { x: 10; height: 24; text: one.modelData[1]; px: 12; color: one.modelData[0] === Prefs.dmFont ? "#00aeec" : "white" }
                            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                            Tap { onTapped: { Prefs.dmFont = one.modelData[0]; face.open = false } }
                        }
                    }
                }
            }
        }
    }
    // ---- 屏蔽词
    signal say(string text)
    // 打完字关掉以后，键盘还给播放器
    signal calm
    onOpenChanged: if (!open && input.editing) calm()
    function sync() {
        if (!Account.signedIn) { say("请先登录"); return }
        Account.get("/x/dm/filter/user", {}, (data, error) => {
            if (error) { panel.say("网络异常，同步失败"); return }
            const mine = (data?.rule ?? []).filter(r => r.type === 0 || r.type === 1).map(r => r.type === 1 ? "/" + r.filter + "/" : r.filter)
            Prefs.dmWords = [...new Set(Prefs.dmWords.concat(mine))]
            panel.say("弹幕屏蔽列表已同步")
        })
    }
    function add() {
        const word = input.text.trim()
        if (!word) return
        if (Prefs.dmWords.includes(word)) { say("屏蔽词已存在"); return }
        Prefs.dmWords = [word].concat(Prefs.dmWords)
        input.text = ""
        say("屏蔽词已添加")
    }
    Item {
        width: 320; height: 366
        visible: panel.page === 2
        Back { text: "弹幕观看屏蔽词" }
        Rectangle { x: 20; y: 46; width: 220; height: 28; radius: 2; color: "#33ffffff" }
        TextLine { id: input; name: "dmWordInput"; x: 30; y: 46; width: 200; height: 28; px: 12; maximumLength: 50; color: "white"; hintColor: "#99ffffff"; hint: "屏蔽词，或者 /正则表达式/"; onAccepted: panel.add(); onEscaped: panel.page = 0 }
        WebButton { objectName: "dmWordAdd"; x: 246; y: 46; width: 54; height: 28; round: 2; px: 12; text: "添加"; onClicked: panel.add() }
        ListView {
            id: words
            x: 20; y: 84; width: 280; height: 270
            clip: true; interactive: false
            boundsBehavior: Flickable.StopAtBounds
            model: Prefs.dmWords
            Wheel { view: words }
            delegate: Item {
                id: word
                required property string modelData
                width: 280; height: 26
                Label { height: 26; width: 240; elide: Text.ElideRight; text: word.modelData; color: "white"; px: 12 }
                Icon { anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter } size: 12; name: "close"; color: "#b3ffffff"; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: Prefs.dmWords = Prefs.dmWords.filter(w => w !== word.modelData) } }
            }
            Label { visible: !Prefs.dmWords.length; anchors.centerIn: parent; text: "暂无记录"; px: 12; color: "#99ffffff" }
        }
    }
}
