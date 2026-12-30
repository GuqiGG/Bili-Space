import QtQuick
import BiliSpace
import BiliSpace.Core

// 番剧播放页下面那块：封面、名字、数据、声优、简介、评分、追番
Item {
    id: info
    property var page
    readonly property var show: page.show
    readonly property int type: show?.type ?? 1
    // 频道的名字和地址
    readonly property var home: ({ 1: ["番剧", "anime"], 2: ["电影", "movie"], 3: ["纪录片", "documentary"], 4: ["国创", "guochuang"], 5: ["电视剧", "tv"], 7: ["综艺", "variety"] })[type] ?? ["番剧", "anime"]
    readonly property string role: ({ 1: "声优", 3: "制作团队", 4: "配音" })[type] ?? "出演演员"
    readonly property var up: show?.up_info ?? null
    property bool wide: false
    readonly property real rightW: width - 181
    onShowChanged: wide = false
    height: 20.8 + Math.max(221, facts.height + 57) + 10
    function flat(text) { return String(text ?? "").replace(/\s*\n\s*/g, " ").trim() }
    Picture { y: 20.8; width: 165; height: 221; radius: 6; plain: true; address: info.show?.cover ?? "" }
    Column {
        id: facts
        x: 181; y: 20.8; width: info.rightW
        Label { width: parent.width - 222; height: 25; elide: Text.ElideRight; raw: true; text: info.show?.title ?? ""; px: 18; bold: true; color: Theme.text1 }
        Item { width: 1; height: 10 }
        Label { width: parent.width; height: 18; elide: Text.ElideRight; text: [info.page.amount(info.show?.stat?.views) + " 播放", info.page.amount(info.show?.stat?.danmakus) + " 弹幕", info.show?.stat?.follow_text ?? ""].filter(t => t).join("  ·  "); px: 14; color: Theme.text2 }
        Item { width: 1; height: 12 }
        Label { width: parent.width; height: 18; elide: Text.ElideRight; text: [Array.from(info.show?.styles ?? []).join(" / "), String(info.show?.publish?.pub_time ?? "").slice(0, 4), info.show?.new_ep?.desc ?? "", info.page.bvid].filter(t => t).join(" · "); px: 14; color: Theme.text2 }
        Item { visible: cast.visible; width: 1; height: 6 }
        Label { id: cast; visible: !!info.flat(info.type === 3 ? info.show?.staff : info.show?.actors); width: parent.width; height: 18; elide: Text.ElideRight; text: info.role + "：" + info.flat(info.type === 3 ? info.show?.staff : info.show?.actors); px: 14; color: Theme.text2 }
        Item { width: 1; height: 6 }
        Item {
            visible: !!about.text
            width: parent.width; height: about.height
            Label { id: about; width: parent.width - (more.visible && !info.wide ? 0 : 0); wrapMode: Text.Wrap; lines: info.wide ? 99 : 2; elide: Text.ElideRight; text: "简介：" + info.flat(info.show?.evaluate); px: 14; line: 20; bold: true; color: Theme.text1 }
            HoverHandler { cursorShape: more.visible ? Qt.PointingHandCursor : Qt.ArrowCursor }
            Tap { enabled: more.visible; onTapped: info.wide = !info.wide }
        }
        Label { id: more; readonly property bool long_: info.flat(info.show?.evaluate).length * 14 > info.rightW * 2 - 60; visible: long_; height: 20; text: info.wide ? "收起" : "展开"; px: 14; bold: true; color: "#00aeec"; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: info.wide = !info.wide } }
    }
    Row {
        x: 181 + info.rightW - width; y: 20.8; spacing: 8
        Item {
            objectName: "showChannel"
            width: 52 + there.implicitWidth; height: 34
            Plate { anchors.fill: parent; radius: 6; plain: true; color: go.hovered ? "#4000aeec" : "#2e00aeec" }
            Glyph { x: 14; y: 7; size: 20; name: "tiles"; color: "#00aeec" }
            Label { id: there; x: 38; height: 34; text: info.home[0] + "频道"; px: 14; bold: true; color: "#00aeec" }
            HoverHandler { id: go; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: info.page.channel(info.home[1]) }
        }
        Item {
            id: chase
            objectName: "showFollow"
            readonly property bool on: info.page.chase > 0
            width: 62 + word.implicitWidth; height: 34
            Plate { anchors.fill: parent; radius: 6; plain: true; color: chase.on ? Theme.bone : hot.hovered ? "#40c5f1" : "#00aeec" }
            Icon { x: 20; y: 8; size: 18; name: chase.on ? "check" : "heart"; color: chase.on ? Theme.text2 : "white" }
            Label { id: word; x: 42; height: 34; text: (chase.on ? "已追" : "追") + info.page.chaseWord; px: 14; bold: true; color: chase.on ? Theme.text2 : "white" }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: if (!chase.on) info.page.follow_(true) }
            readonly property bool wanted: on && (hot.hovered || list.hovered)
            onWantedChanged: if (wanted) { shut.stop(); list.open = true } else shut.restart()
            Timer { id: shut; interval: 200; onTriggered: list.open = false }
            PopCard {
                id: list
                parent: info.page.popLayer
                readonly property point at: { info.y; info.page.mainW; return open || shown > 0 ? chase.mapToItem(info.page.popLayer, 0, 0) : Qt.point(0, 0) }
                x: at.x + chase.width - width; y: at.y + 38
                width: 150; height: 176; corner: 6; plain: true; originX: width - 40; originY: 0; shadeBlur: 24; shadeY: 6; shadeColor: "#40000000"
                Column {
                    y: 8; width: parent.width
                    Repeater {
                        model: [["标记为 想看", 1], ["标记为 在看", 2], ["标记为 已看", 3], ["取消追" + info.page.chaseWord, 0]]
                        Item {
                            id: line
                            required property var modelData
                            readonly property bool now: modelData[1] === info.page.chase
                            objectName: "chase-" + modelData[1]
                            width: 150; height: 40
                            Rectangle { anchors.fill: parent; visible: on.hovered && !line.now; color: Theme.dark ? "#333338" : "#f1f2f3" }
                            Label { x: 20; height: 40; text: line.modelData[0]; px: 14; color: line.now ? Theme.text3 : on.hovered ? "#00aeec" : Theme.text1 }
                            HoverHandler { id: on; cursorShape: line.now ? Qt.ArrowCursor : Qt.PointingHandCursor }
                            Tap { enabled: !line.now; onTapped: { list.open = false; if (line.modelData[1]) info.page.mark(line.modelData[1]); else info.page.follow_(false) } }
                        }
                    }
                }
            }
        }
    }
    // 评分、出品账号
    Item {
        x: 181; y: 20.8 + Math.max(221, facts.height + 57) - 40.8; width: info.rightW; height: 40.8
        Item {
            id: score
            width: Math.max(72, count.implicitWidth) + 12; height: 40.8
            Row { visible: (info.show?.rating?.score ?? 0) > 0; Label { height: 17; text: Number(info.show?.rating?.score ?? 0).toFixed(1); px: 20; bold: true; color: "#ffa058" } Label { y: 2; height: 17; text: "分"; px: 13; bold: true; color: "#ffa058" } }
            Label { id: count; y: 22.8; height: 18; text: info.show?.rating?.count ? info.page.amount(info.show.rating.count) + "人评分" : "暂无评分"; px: 12; color: Theme.text2 }
        }
        Item {
            visible: !!info.up
            x: score.width; y: 2.4; width: 74 + named.implicitWidth; height: 36
            Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#202023" : "#f1f2f3" }
            Picture { x: 15; y: 6; width: 24; height: 24; circle: true; address: info.up?.avatar ?? "" }
            Label { id: named; x: 45; height: 36; raw: true; text: info.up?.uname ?? ""; px: 14; bold: true; color: info.up?.vip_status === 1 ? "#fb7299" : Theme.text1 }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: info.page.space(String(info.up.mid)) }
        }
        Row {
            anchors.right: parent.right; y: 12; height: 20; spacing: 2
            Label { height: 20; text: "评分  "; px: 12; color: Theme.text3 }
            Repeater { model: 5; Icon { required property int index; y: 2; size: 16; name: "star5"; inside: "transparent"; color: rate.hovered ? "#ffa058" : Theme.dark ? "#73737e" : "#c9ccd0" } }
            HoverHandler { id: rate; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: info.page.web("https://www.bilibili.com/bangumi/media/md" + info.show.media_id) }
        }
    }
}
