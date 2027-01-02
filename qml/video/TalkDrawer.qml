import QtQuick
import BiliSpace
import BiliSpace.Core

// 网页全屏和全屏时按 C，从右边推出来的评论。和页面里的评论是同一份
Item {
    id: drawer
    property var host
    // 推出来多少
    property real room: 0
    property real wide: 360
    Item {
        objectName: "talkDrawer"
        x: drawer.width - drawer.room; width: drawer.wide; height: drawer.height
        Rectangle { anchors.fill: parent; color: Theme.dark ? "#1c1c1f" : "#ffffff" }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onPressed: booth.calm(); onWheel: wheel => wheel.accepted = true }
        Smooth {
            id: view
            objectName: "drawerTalk"
            anchors { fill: parent; topMargin: 8 }
            contentHeight: remarks.height + 40
            TalkView { id: remarks; objectName: "talkBeside"; x: 16; y: 10; width: parent.width - 32; side: true; talk: drawer.host.talk; desk: booth; view: view; base: 10 }
        }
        Item {
            objectName: "drawerShut"
            anchors { right: parent.right; rightMargin: 12 } y: 14; width: 32; height: 32
            Plate { anchors.fill: parent; radius: 10; plain: true; color: lit.hovered ? Theme.bone : "transparent" }
            Icon { anchors.centerIn: parent; size: 14; name: "close"; color: Theme.text2 }
            HoverHandler { id: lit; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: drawer.host.chatter() }
        }
    }
    MomentDesk {
        id: booth
        anchors.fill: parent
        sheets: drawer.host.sheets; view: view
        onPlay: card => drawer.host.go(card)
        onSpace: mid => drawer.host.space(mid)
        onWeb: url => drawer.host.web(url)
        onSay: text => drawer.host.say(text)
        onLogin: drawer.host.login()
        onLook: (pictures, at) => drawer.host.photos(pictures, at)
        onSave: address => drawer.host.save(address)
        onFiles: drawer.host.files()
        onFreed: drawer.host.stage.rest()
    }
}
