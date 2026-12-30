import QtQuick
import BiliSpace
import BiliSpace.Core

// 没有内容、出错、要验证时的那块
Item {
    id: hollow
    property string text
    property bool empty: true
    property bool gate: false
    property bool retry: false
    // 没登录时 B站会给一份空的，分不清是真没有还是不给
    property bool doubt: false
    // 在浏览器里打开的地址
    property string address
    property var desk
    signal again
    height: 340
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 30; spacing: 20
        Image { visible: hollow.empty && !hollow.gate && !hollow.doubt; anchors.horizontalCenter: parent.horizontalCenter; width: 320; height: 180.6; mipmap: true; asynchronous: true; fillMode: Image.PreserveAspectFit; source: visible ? Account.picture("https://i0.hdslb.com/bfs/static/laputa-search/assets/nodata.67f7a1c9.png") : "" }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: hollow.gate ? "B站要先验证一下是不是真人，这里还弹不出那个验证" : hollow.doubt ? "没拿到内容。没登录的时候 B站有时候不给，登录后再看看" : hollow.text; px: 14; color: Theme.text3 }
        Row {
            visible: hollow.retry || hollow.gate || hollow.doubt || !!hollow.address
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12
            PillButton { objectName: "spaceRetry"; visible: hollow.retry || hollow.gate || hollow.doubt; primary: true; text: "再试一次"; onClicked: hollow.again() }
            PillButton { visible: (hollow.gate || hollow.doubt) && !Account.signedIn; text: "登录后再看"; onClicked: hollow.desk.login() }
            PillButton { objectName: "spaceWeb"; visible: !!hollow.address; text: "在浏览器里打开"; onClicked: hollow.desk.web(hollow.address) }
        }
    }
}
