import QtQuick
import BiliSpace
import BiliSpace.Core

// 最近更新过的 UP 主，点一个只看他的
Item {
    id: strip
    property var ups: []
    property string at: ""
    property bool more: false
    // 看过的不再亮蓝点
    property var seen: ({})
    signal picked(string mid)
    signal hungry
    height: 119
    readonly property color tone: Theme.dark ? "#26262b" : "#fafafa"
    Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#26262b" : "#fafafa" }
    Flickable {
        id: view
        anchors.fill: parent
        clip: true; boundsBehavior: Flickable.StopAtBounds; acceptedButtons: Qt.NoButton
        contentWidth: 16 + strip.ups.length * 74 + 68
        onContentXChanged: if (strip.more && contentX + width > contentWidth - 200) strip.hungry()
        NumberAnimation { id: slide; target: view; property: "contentX"; duration: Theme.still ? 0 : 350; easing.type: Easing.InOutQuad }
        function turn(by) { slide.to = Math.max(0, Math.min(contentWidth - width, contentX + by * (width - 100))); slide.restart() }
        component One: Item {
            id: one
            property string mid
            property string text
            property string face
            property bool fresh: false
            readonly property bool on: strip.at === mid
            readonly property bool lit: on || hot.hovered
            y: 9; width: 68; height: 100
            Rectangle { x: 8.2; y: 8; width: 51.6; height: 51.6; radius: 25.8; antialiasing: true; color: one.lit ? "#00aeec" : Theme.page }
            Rectangle { visible: !one.mid; x: 9.2; y: 9; width: 49.6; height: 49.6; radius: 24.8; antialiasing: true; color: "#b9e9f9"; Icon { anchors.centerIn: parent; size: 26; name: "windmill"; color: "#00aeec" } }
            Picture { visible: !!one.mid; x: 10; y: 9.8; width: 48; height: 48; circle: true; address: one.face }
            Rectangle { visible: one.fresh; x: 46.8; y: 46.6; width: 11.2; height: 11.2; radius: 5.6; antialiasing: true; color: Theme.page; Rectangle { anchors { fill: parent; margins: 1.6 } radius: 4; antialiasing: true; color: "#00aeec" } }
            Label { y: 63.6; width: 68; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WrapAnywhere; lines: 2; elide: Text.ElideRight; text: one.text; px: 13; line: 18; color: one.lit ? "#00aeec" : Theme.text2 }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: strip.picked(one.mid) }
        }
        One { objectName: "up-all"; x: 8; text: "全部动态" }
        Repeater { model: strip.ups; One { required property var modelData; required property int index; objectName: "up-" + index; x: 82 + index * 74; mid: String(modelData.mid); text: modelData.uname ?? ""; face: modelData.face ?? ""; fresh: modelData.has_update === true && !strip.seen[mid] } }
    }
    HoverHandler { id: over }
    component Side: Item {
        id: side
        property int by: 1
        readonly property bool can: by > 0 ? view.contentX < view.contentWidth - view.width - 1 : view.contentX > 1
        visible: opacity > 0
        opacity: over.hovered && can ? 1 : 0
        Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 350 } }
        width: 60; height: parent.height
        Rectangle { anchors { fill: parent; topMargin: 4; bottomMargin: 4 } gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: side.by > 0 ? Qt.alpha(strip.tone, 0) : strip.tone } GradientStop { position: .8; color: side.by > 0 ? strip.tone : Qt.alpha(strip.tone, .3) } GradientStop { position: 1; color: side.by > 0 ? strip.tone : Qt.alpha(strip.tone, 0) } } }
        Rectangle { objectName: side.by > 0 ? "upNext" : "upPrev"; x: side.by > 0 ? 28 : 8; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24; radius: 12; antialiasing: true; color: Theme.dark ? "#26262b" : "#fafafa"; border { width: 1; color: Theme.dark ? "#36363b" : "#c9ccd0" } Nib { anchors.centerIn: parent; rotation: side.by > 0 ? 0 : 180; color: press.hovered ? Theme.text1 : Theme.text3 } HoverHandler { id: press; cursorShape: Qt.PointingHandCursor } Tap { onTapped: view.turn(side.by) } }
    }
    Side { by: -1 }
    Side { by: 1; x: parent.width - 60 }
}
