import QtQuick
import BiliSpace
import BiliSpace.Core

// 发布框的设置：谁能看到、定时发布
Item {
    id: menu
    property bool open: false
    property var box: null
    property bool wide: false
    width: 142; height: 104
    visible: open || main.shown > 0
    onOpenChanged: if (!open) wide = false
    component Choice: Item {
        id: choice
        property string text
        property string note
        property string icon
        property bool lit: false
        readonly property alias over: hot.hovered
        signal picked
        width: 270; height: note ? 56 : 40
        Rectangle { anchors.fill: parent; color: "#1a9499a0"; visible: hot.hovered }
        Icon { x: 27; y: (parent.height - 20) / 2; size: 20; name: choice.icon; color: choice.lit ? "#00aeec" : Theme.text2 }
        Label { x: 63; y: choice.note ? 8 : 0; height: choice.note ? 18 : 40; text: choice.text; px: 13; color: choice.lit ? "#00aeec" : Theme.text2 }
        Label { visible: !!choice.note; x: 63; y: 30; height: 18; text: choice.note; px: 12; color: Theme.text3 }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: choice.picked() }
    }
    PopCard {
        id: main
        open: menu.open
        width: 142; height: 104; corner: 8; plain: true; small: .94; originX: 20; originY: 0
        color: Theme.dark ? "#202023" : "#ffffff"
        Item {
            objectName: "rangeWho"
            y: 12; width: 142; height: 40
            Rectangle { anchors.fill: parent; color: "#1a9499a0"; visible: who.hovered || menu.wide }
            Label { x: 27; height: 40; text: "可见范围"; px: 13; color: Theme.text2 }
            Nib { x: 100; y: 13.5; color: Theme.text2 }
            HoverHandler { id: who; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) menu.wide = true }
            Tap { onTapped: menu.wide = true }
        }
        Item {
            objectName: "rangeTimer"
            y: 52; width: 142; height: 40
            Rectangle { anchors.fill: parent; color: "#1a9499a0"; visible: later.hovered }
            Label { x: 27; height: 40; text: menu.box?.timed ? "立即发布" : "定时发布"; px: 13; color: Theme.text2 }
            HoverHandler { id: later; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) menu.wide = false }
            Tap { onTapped: { menu.box.timed = !menu.box.timed; menu.open = false } }
        }
    }
    PopCard {
        open: menu.open && menu.wide
        x: -272; width: 270; height: 120; corner: 8; plain: true; small: .97; originX: width; originY: 20
        color: Theme.dark ? "#202023" : "#ffffff"
        Choice { objectName: "rangeAll"; y: 12; text: "所有用户可见"; icon: "unlock"; lit: menu.box?.secret !== true; onPicked: { menu.box.secret = false; menu.open = false } }
        Choice { objectName: "rangeMe"; y: 52; text: "仅自己可见"; note: "开启后，将不支持分享、商业推广"; icon: "lock"; lit: menu.box?.secret === true; onPicked: { menu.box.secret = true; menu.open = false } }
    }
}
