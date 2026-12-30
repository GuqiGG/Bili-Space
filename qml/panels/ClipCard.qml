import QtQuick
import BiliSpace
import BiliSpace.Core

// 复制了视频链接或者 BV 号：右下角问一句要不要看
Item {
    id: card
    property string url
    property bool open: false
    property Item behind: null
    signal go(string url)
    width: Math.min(310, (parent?.width ?? 400) - 32); height: words.height + 88
    visible: opacity > 0
    opacity: open ? 1 : 0
    transform: Translate { y: (1 - card.opacity) * 12 }
    Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 220; easing: Curves.ease } }
    // 从一段文字里认出视频，认不出是空的。短链接也算
    function find(text) {
        if (typeof text !== "string" || text.length > 16384) return ""
        text = text.trim()
        if (/^bv[a-z0-9]{10}$/i.test(text)) return "https://www.bilibili.com/video/BV" + text.slice(2)
        const m = text.match(/(^|[^\w.\/@-])((?:https?:\/\/)?(?:(?:www\.|m\.)?bilibili\.com\/video\/bv[a-z0-9]{10}(?=[\/?#\s<>]|$)(?:[\/?#][^\s<>]*)?|b23\.tv\/[a-z0-9]+(?=[\/?#\s<>]|$)(?:[\/?#][^\s<>]*)?))/i)
        if (!m) return ""
        const at = m[2].replace(/^https?:\/\//i, "")
        const brief = at.match(/^b23\.tv\/([a-z0-9]+)/i)
        if (brief) return "https://b23.tv/" + brief[1]
        const id = at.match(/\/video\/bv([a-z0-9]{10})/i)[1], part = at.match(/[?&]p=(\d+)/)?.[1], time = at.match(/[?&]t=(\d+(?:\.\d+)?)/)?.[1]
        return "https://www.bilibili.com/video/BV" + id + (part || time ? "?" + [part ? "p=" + part : "", time ? "t=" + time : ""].filter(x => x).join("&") : "")
    }
    property string last
    function offer(text) {
        const found = find(text)
        if (!found) { last = ""; return }
        if (found === last || !Prefs.clipboardAutoOpen) return
        last = found; url = found; open = true
    }
    Connections { target: Prefs; function onValueChanged(key) { if (key === "clipboardAutoOpen" && !Prefs.clipboardAutoOpen) card.open = false } }
    Shade { corner: 20; blur: 28; offset: Qt.vector2d(0, 8); color: Theme.dark ? "#33000000" : "#18292934" }
    // 弹出来的时候再建：藏着的时候建好的，糊的那层不会画
    Loader { anchors.fill: parent; active: card.visible; sourceComponent: Frost { radius: 20; behind: card.behind; nudge: [card.x, card.y, card.opacity] } }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: wheel => wheel.accepted = true }
    component Choice: Item {
        id: choice
        property string text
        property bool strong: false
        signal picked
        width: name.implicitWidth + 28; height: 36
        scale: press.pressed ? .96 : 1
        Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 160; easing: Curves.ease } }
        Shade { corner: 10; blur: 10; offset: Qt.vector2d(0, 3); color: "#10000000" }
        Plate { anchors.fill: parent; radius: 10; color: Theme.dark ? near.hovered ? "#e0404048" : "#c2323238" : near.hovered ? "#f2ffffff" : "#c7ffffff" }
        Label { id: name; anchors.centerIn: parent; text: choice.text; px: 13; bold: choice.strong; color: choice.strong ? Theme.accent : Theme.ink }
        HoverHandler { id: near; cursorShape: Qt.PointingHandCursor }
        Tap { id: press; onTapped: choice.picked() }
    }
    Column {
        id: words
        x: 20; y: 20; width: parent.width - 40; spacing: 6
        Label { text: "检测到视频链接"; px: 15; bold: true }
        Label { text: "是否跳转观看？"; px: 13; color: Theme.muted }
        Label { width: parent.width; elide: Text.ElideRight; raw: true; text: card.url.replace(/^https:\/\//, "").replace("www.bilibili.com/video/", ""); px: 12; color: Theme.muted }
    }
    Row {
        anchors { right: parent.right; rightMargin: 20; bottom: parent.bottom; bottomMargin: 18 }
        spacing: 10
        Choice { objectName: "clipNo"; text: "暂不"; onPicked: card.open = false }
        Choice { objectName: "clipGo"; strong: true; text: "跳转观看"; onPicked: { card.open = false; card.go(card.url) } }
    }
}
