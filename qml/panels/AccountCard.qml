import QtQuick
import BiliSpace
import BiliSpace.Core

// 鼠标放到头像上弹出来的卡片。右上角的箭头展开已保存的账号
PopCard {
    id: card
    readonly property real u: Theme.ui
    readonly property var me: Account.me
    readonly property bool banner: !!me.banner
    readonly property real lift: banner ? 0 : -96
    property bool manage: false
    signal login(bool adding)
    signal home(string tab)

    width: 290 * u
    height: (manage ? 198.4 + lift + list.implicitHeight / u + 18.6 : 258.4 + lift) * u
    corner: 21 * u
    color: Theme.bg
    enterMs: 500
    fadeAt: .24
    leaveMs: 120
    small: .96
    curve: Curves.pop
    originX: width
    originY: 0
    onOpenChanged: if (open) Account.refreshStats()
    onVisibleChanged: if (!visible) manage = false
    Behavior on height { enabled: card.visible && !Theme.still; NumberAnimation { duration: 260; easing: Curves.ease } }

    function amount(n) { return n === undefined ? "—" : Number(n).toLocaleString(Qt.locale("zh_CN"), "f", 0) }

    Item {
        anchors.fill: parent
        clip: true
        Plate { visible: card.banner; width: parent.width; height: 100.6 * card.u; topLeft: card.corner; topRight: card.corner; color: Theme.field }
        Picture { visible: card.banner; width: parent.width; height: 100.6 * card.u; topLeft: card.corner; topRight: card.corner; address: card.me.banner ?? "" }

        Item {
            y: (114.7 + card.lift) * card.u
            width: parent.width
            Avatar { x: 18.65 * card.u; y: 1.9 * card.u; width: 52 * card.u; height: width; u: card.u; face: 52; frame: 70; badge: 17; badgeAt: 36; shaded: false; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: card.home("home") } }
            Label { objectName: "accountHome"; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: card.home("home") } x: 82.6 * card.u; y: 4 * card.u; width: 146.8 * card.u; raw: true; text: card.me.name ?? ""; bold: true; px: 15 * card.u; line: 24 * card.u; elide: Text.ElideRight }
            Bounce {
                objectName: "accountSwitch"
                x: 239.3 * card.u
                width: 32 * card.u; height: 32 * card.u
                grow: 1.03
                tip: "管理账号"
                onClicked: card.manage = !card.manage
                Icon { anchors.centerIn: parent; name: "switch"; size: 18 * card.u; color: parent.hovered || card.manage ? Theme.accent : Theme.muted }
            }
            Label { id: level; x: 82.6 * card.u; y: 37.9 * card.u; text: (card.me.level ?? -1) >= 0 ? "Lv." + card.me.level : "等级 —"; color: Theme.accent; px: 12 * card.u }
            Item {
                visible: card.me.vip === true
                x: level.x + level.width + 6 * card.u
                y: level.y
                width: kind.implicitWidth + 10 * card.u
                height: 17.8 * card.u
                Plate { anchors.fill: parent; radius: 6 * card.u; color: "#18fb7299" }
                Label { id: kind; anchors.centerIn: parent; text: card.me.vipLabel ?? ""; color: "#fb7299"; px: 10 * card.u }
            }
        }
        Row {
            x: 18.65 * card.u
            y: (189.6 + card.lift) * card.u
            spacing: 10 * card.u
            opacity: card.manage ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 120 } }
            Repeater {
                model: [["粉丝", "follower"], ["关注", "following"], ["获赞", "likes"]]
                Item {
                    required property var modelData
                    width: 77.5 * card.u
                    height: 38 * card.u
                    Label { anchors.horizontalCenter: parent.horizontalCenter; text: card.amount(card.me[parent.modelData[1]]); bold: true; px: 15 * card.u }
                    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 22.3 * card.u; text: parent.modelData[0]; color: figure.hovered && figure.enabled ? Theme.accent : Theme.muted; px: 12 * card.u }
                    objectName: "account-" + modelData[1]
                    HoverHandler { id: figure; enabled: parent.modelData[1] !== "likes"; cursorShape: Qt.PointingHandCursor }
                    Tap { enabled: figure.enabled; onTapped: card.home(parent.modelData[1] === "follower" ? "fans" : "follow") }
                }
            }
        }
        Column {
            id: list
            x: 18.65 * card.u
            y: (198.4 + card.lift) * card.u
            width: 252.7 * card.u
            opacity: card.manage ? 1 : 0
            visible: opacity > 0
            enabled: card.manage
            Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 220; easing: Curves.quick } }

            Label { text: "已保存的账号"; color: Theme.muted; px: 11 * card.u; bottomPadding: 10 * card.u }
            Repeater {
                model: Account.saved
                Item {
                    id: row
                    required property var modelData
                    objectName: "account-" + modelData.mid
                    width: list.width
                    height: 46 * card.u
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.name
                    Keys.onReturnPressed: Account.switchTo(modelData.mid)
                    scale: tap.pressed ? .97 : Theme.bounce && over.hovered ? 1.03 : 1
                    Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 650; easing: Curves.spring } }
                    Plate { anchors.fill: parent; radius: 13.5 * card.u; color: over.hovered || row.activeFocus ? Theme.field : Qt.alpha(Theme.field, 0); Behavior on color { ColorAnimation { duration: 140 } } }
                    Picture { x: 9 * card.u; anchors.verticalCenter: parent.verticalCenter; width: 28 * card.u; height: width; circle: true; address: row.modelData.face }
                    Label { x: 47 * card.u; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - state.implicitWidth - 19 * card.u; text: row.modelData.name || "B站账号"; px: 12 * card.u; elide: Text.ElideRight }
                    Label { id: state; anchors { right: parent.right; rightMargin: 9 * card.u; verticalCenter: parent.verticalCenter } text: row.modelData.current ? "当前" : row.modelData.expired ? "已过期" : ""; color: row.modelData.expired ? Theme.muted : Theme.accent; px: 10 * card.u }
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    Tap { id: tap; onTapped: Account.switchTo(row.modelData.mid) }
                }
            }
            Item { width: 1; height: 12 * card.u }
            Row {
                spacing: 8 * card.u
                component Act: Bounce {
                    id: act
                    property string text
                    property color ink: Theme.ink
                    width: (list.width - 8 * card.u) / 2
                    height: 30.5 * card.u
                    grow: 1.03
                    tip: text
                    Shade { corner: 12 * card.u; blur: Theme.liftBlur; offset: Qt.vector2d(0, 3); color: Theme.lift }
                    Plate { anchors.fill: parent; radius: 12 * card.u; color: Theme.sheen(Theme.field) }
                    Label { anchors.centerIn: parent; text: act.text; color: act.ink; px: 11 * card.u }
                }
                Act { objectName: "accountAdd"; text: "＋ 添加账号"; ink: Theme.accent; onClicked: card.login(true) }
                Act { objectName: "accountLeave"; text: "退出当前账号"; onClicked: { card.open = false; Account.signOut() } }
            }
            Label { topPadding: 10 * card.u; width: list.width; wrapMode: Text.Wrap; text: "登录资料加密后存在这台电脑上，不会发送给其他服务。"; color: Theme.muted; px: 10 * card.u; line: 17 * card.u }
        }
    }
}
