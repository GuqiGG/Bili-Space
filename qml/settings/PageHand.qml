import QtQuick
import BiliSpace
import BiliSpace.Core

// 要账号、要后端的几页（扩展页在 PluginsTop）：先把框架摆好，数据接上以前说清楚现在没有什么
Column {
    id: hand
    property string page
    property real z1: Theme.zoom
    signal action(string id)
    signal login
    width: parent ? parent.width : 0
    spacing: 14 * z1

    component Status: Label { color: Theme.muted; px: 11 * hand.z1; line: 18.7 * hand.z1; width: hand.width; wrapMode: Text.Wrap }

    // ---- 弹幕与观看记录
    Label { visible: hand.page === "community"; text: "本地观看周报"; topPadding: 24 * hand.z1; color: Theme.accent; px: 11 * hand.z1; tracking: .5 * hand.z1 }
    Loader { objectName: "weekReport"; active: hand.page === "community"; visible: active; width: parent.width; sourceComponent: WeekReport { z1: hand.z1 } }

    // ---- 拉黑管理、我的评论
    readonly property bool personal: page === "blocklist" || page === "mycomments"
    Status { visible: hand.personal && !Account.signedIn; text: hand.page === "blocklist" ? "登录后可以看和取消拉黑的 UP 主" : "登录后可以看自己发过的评论" }
    PillButton { visible: hand.personal && !Account.signedIn; z1: hand.z1; primary: true; text: "登录"; onClicked: hand.login() }
    Loader { objectName: "personal"; active: hand.personal && Account.signedIn; visible: active; width: parent.width; sourceComponent: hand.page === "blocklist" ? blocks : talks }
    Component { id: blocks; BlockPart { z1: hand.z1; onAction: id => hand.action(id) } }
    Component { id: talks; MyTalks { z1: hand.z1; onAction: id => hand.action(id) } }

    // ---- 下载任务
    TasksPart { visible: hand.page === "downloads"; width: hand.width; z1: hand.z1; onAction: id => hand.action(id) }
}
