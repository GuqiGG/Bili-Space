import QtQuick
import BiliSpace
import BiliSpace.Core

// 一条消息都没有，或者没拿到
Item {
    id: hollow
    property string wrong
    signal again
    height: 304
    Plate { anchors.fill: parent; radius: 4; plain: true; color: Theme.dark ? "#202023" : Theme.page }
    Image { visible: !hollow.wrong; anchors.centerIn: parent; height: 256; width: 300; asynchronous: true; mipmap: true; fillMode: Image.PreserveAspectFit; source: visible ? Account.picture("https://i0.hdslb.com/bfs/seed/jinkela/short/message/img/empty.png") : "" }
    Label { visible: !!hollow.wrong; y: 118; width: parent.width; height: 20; horizontalAlignment: Text.AlignHCenter; text: hollow.wrong; px: 14; color: Theme.text2 }
    WebButton { objectName: "inboxAgain"; visible: !!hollow.wrong; anchors.horizontalCenter: parent.horizontalCenter; y: 152; width: 100; height: 32; text: "再试一次"; onClicked: hollow.again() }
}
