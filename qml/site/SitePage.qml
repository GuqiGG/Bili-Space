import QtQuick
import BiliSpace
import BiliSpace.Core

// B站的网页：漫画、课堂、活动、社区中心、新歌热榜、充电、Toy 这些没有原生页面的。
// 点到视频、主页、直播间会回到软件自己的页面。离开这一页网页就关掉，不占内存
Item {
    id: page
    // { url }
    property var what: ({})
    property string wrong: ""
    readonly property real offset: 0
    readonly property bool scrolled: false
    signal web(string url)
    signal full(bool on)
    function open(next) { what = next; wrong = ""; if (visible) go() }
    function go() { wrong = ""; box.browse(what.url, Theme.bg) }
    function reload() { if (box.active) box.reload(); else go() }
    function toTop() {}
    onVisibleChanged: if (visible) { if (what.url && !box.active) go() } else if (box.active) { if (box.address && !App.testing) what = { url: box.address }; box.stop() }
    readonly property string name: ({ "manga.bilibili.com": "漫画", "music.bilibili.com": "新歌热榜" })[(what.url ?? "").split("/")[2]] ?? (/\/cheese\//.test(what.url ?? "") ? "课堂" : /\/b?toy\//.test(what.url ?? "") ? "Toy" : "")
    Item {
        id: bar
        x: 24; width: parent.width - 48; height: 48
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            component Knob: Bounce {
                id: knob
                property string icon
                width: 32; height: 32
                grow: 1.05
                Icon { anchors.centerIn: parent; name: knob.icon; size: 18; color: !knob.enabled ? Theme.muted : knob.hovered ? Theme.accent : Theme.ink; opacity: knob.enabled ? 1 : .4 }
            }
            Knob { objectName: "siteBack"; icon: "left"; tip: "网页后退"; enabled: box.canBack; onClicked: box.turn(-1) }
            Knob { objectName: "siteAgain"; icon: "refresh"; tip: "刷新"; onClicked: page.reload() }
            Label { raw: true; anchors.verticalCenter: parent.verticalCenter; leftPadding: 6; width: Math.min(implicitWidth, bar.width - 260); elide: Text.ElideRight; text: box.title || Tongue.say(page.name || "正在打开…"); bold: true; px: 14 }
        }
        Link { objectName: "siteOut"; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: "用浏览器打开"; onClicked: App.openUrl(box.address || page.what.url) }
    }
    Item {
        anchors { fill: parent; topMargin: bar.height }
        LoadMark { anchors.centerIn: parent; visible: !box.shown && !page.wrong }
        Column {
            anchors.centerIn: parent
            spacing: 14
            visible: !!page.wrong
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: page.wrong; px: 13; color: Theme.muted }
            PillButton { objectName: "siteRetry"; anchors.horizontalCenter: parent.horizontalCenter; primary: true; text: "重试"; onClicked: page.go() }
        }
        VerifyBox {
            id: box
            // 网页是方的，底下留一点，不盖住窗口的圆角
            // 网页里的东西全屏时盖住整个窗口
            anchors { fill: parent; topMargin: filling ? -page.y - bar.height : 0; bottomMargin: filling ? 0 : Window.visibility === Window.Maximized || Window.visibility === Window.FullScreen ? 0 : 12 }
            onFailed: why => page.wrong = why
            onOutside: url => page.web(url)
            onFillingChanged: page.full(filling)
        }
    }
    function state() { return { site: true, what: what, shown: box.shown, active: box.active, title: box.title, address: box.address, back: box.canBack, loading: box.loading, covered: box.covered_, filling: box.filling, tall: box.height, wrong: wrong } }
    function run(script) { return box.run(script) }
    function press(script) { return box.press(script) }
    function photo(file) { return box.photo(file) }
}
