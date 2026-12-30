import QtQuick
import BiliSpace
import BiliSpace.Core

// 鼠标放到分享上弹出来的框
StageMenu {
    id: panel
    property string bvid
    // 番剧的一集，地址和普通视频不一样
    property string ep
    property string title
    property string cover
    property real at: 0
    property bool timed: false
    signal say(string text)
    readonly property string link: (ep ? "https://www.bilibili.com/bangumi/play/ep" + ep + "?share_source=copy_web" : "https://www.bilibili.com/video/" + bvid + "/?share_source=copy_web") + (timed ? "&t=" + Math.floor(at) : "")
    function time(s) { const two = n => String(n).padStart(2, "0"); return two(Math.floor(s / 60)) + ":" + two(Math.floor(s) % 60) }
    function copy() { App.copy("【" + title + "】 " + link); say("已成功复制到剪贴板") }
    width: 480; height: 305
    Plate { y: 211; width: parent.width; height: 94; radius: 6; topLeft: 0; topRight: 0; plain: true; color: "#202023" }
    Item {
        x: 28; y: 28; width: 241; height: 135
        Picture { anchors.fill: parent; radius: 6; plain: true; address: panel.cover }
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 40; bottomLeftRadius: 6; bottomRightRadius: 6; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "#b3000000" } } }
        Label { x: 12; y: 108; width: 217; elide: Text.ElideRight; text: panel.title; px: 13; bold: true; color: "white" }
    }
    Tick { x: 28; y: 178; text: "从 " + panel.time(panel.at) + " 开始分享"; ink: "#b0b0b8"; checked: panel.timed; onToggled: on => panel.timed = on }
    WebButton { objectName: "shareCopy"; x: 161; y: 173; width: 108; height: 27; px: 13; round: 5; text: "获取视频分享链接"; onClicked: panel.copy() }
    Rectangle { x: 293; y: 28; width: .8; height: 170; color: "#26ffffff" }
    Rectangle { x: 317; y: 28; width: 135; height: 135; radius: 4; color: "white"; QrCode { anchors { fill: parent; margins: 5 } text: panel.link } }
    Label { x: 317; y: 170; width: 135; horizontalAlignment: Text.AlignHCenter; text: "手机扫码观看/分享"; px: 13; bold: true; color: "#eeeef0" }
    Repeater {
        model: [["动态", "#fb7299", "动"], ["QQ", "#4fa3e8", "Q"], ["QQ空间", "#f3b73b", "空"], ["微博", "#e6453a", "微"], ["贴吧", "#4e7ceb", "贴"], ["嵌入代码", "#5bc0a5", "</>"]]
        Item {
            id: way
            required property var modelData
            required property int index
            objectName: "share-" + index
            x: 28 + index * 62; y: 226; width: 48; height: 62
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 34; height: 34; radius: 17; antialiasing: true; color: way.modelData[1]; opacity: on.hovered ? .85 : 1; Label { anchors.centerIn: parent; text: way.modelData[2]; px: way.index === 5 ? 12 : 16; bold: true; color: "white" } }
            Label { anchors.horizontalCenter: parent.horizontalCenter; y: 42; text: way.modelData[0]; px: 12; bold: true; color: "#eeeef0" }
            HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
            Tap {
                onTapped: {
                    const u = encodeURIComponent(panel.link), t = encodeURIComponent(panel.title), p = encodeURIComponent(Account.picture(panel.cover))
                    if (way.index === 5) { App.copy('<iframe src="//player.bilibili.com/player.html?isOutside=true&bvid=' + panel.bvid + '" scrolling="no" border="0" frameborder="no" framespacing="0" allowfullscreen="true"></iframe>'); panel.say("已成功复制到剪贴板"); return }
                    App.openUrl(["https://t.bilibili.com/", "https://connect.qq.com/widget/shareqq/index.html?url=" + u + "&title=" + t + "&pics=" + p, "https://sns.qzone.qq.com/cgi-bin/qzshare/cgi_qzshare_onekey?url=" + u + "&title=" + t + "&pics=" + p, "https://service.weibo.com/share/share.php?url=" + u + "&title=" + t + "&pic=" + p, "https://tieba.baidu.com/f/commit/share/openShareApi?url=" + u + "&title=" + t + "&pic=" + p][way.index])
                }
            }
        }
    }
}
