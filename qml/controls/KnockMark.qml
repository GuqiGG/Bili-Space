import QtQuick
import BiliSpace
import BiliSpace.Core

// UP 名字旁边的「拉黑」。点了就同步到 B站黑名单，成了以后由 Feed.blocked 告诉各处把他的东西收起来
Item {
    id: knock
    property string mid
    property string name
    property real px: 11
    property bool waiting: false
    visible: Prefs.blacklistButtons && !!mid && mid !== "0" && mid !== String(Account.me?.mid ?? "")
    width: visible ? word.implicitWidth + 11.6 : 0; height: px * 1.6 + .4
    readonly property color ink: waiting ? Theme.dark ? "#40ffffff" : "#b8bcc0" : hot.hovered ? Theme.dark ? "#ff6b6b" : "#e25d5d" : Theme.dark ? "#80ffffff" : "#9499a0"
    scale: press.pressed ? .95 : 1
    Plate { anchors.fill: parent; radius: 4; plain: true; borderWidth: 1; borderColor: knock.waiting ? Theme.dark ? "#14ffffff" : "#d9dce0" : hot.hovered ? knock.ink : Theme.dark ? "#33ffffff" : "#c9ccd0"; color: hot.hovered && !knock.waiting ? "#1ae25d5d" : "transparent" }
    Label { id: word; anchors.centerIn: parent; text: knock.waiting ? "拉黑中…" : "拉黑"; color: knock.ink; px: knock.px }
    HoverHandler { id: hot; enabled: !knock.waiting; cursorShape: Qt.PointingHandCursor }
    Tap { id: press; enabled: !knock.waiting; gesturePolicy: Tap.ReleaseWithinBounds; onTapped: { knock.waiting = Account.signedIn; Feed.block({ id: "", mid: knock.mid, name: knock.name }) } }
    // 成了、没成都会说一句，这时就不用再等
    Connections { target: Feed; enabled: knock.waiting; function onSay() { knock.waiting = false } }
}
