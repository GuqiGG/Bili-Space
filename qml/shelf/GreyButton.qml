import QtQuick
import BiliSpace

// 历史、稍后再看上面那种灰底按钮。slim 时只剩图标，收放有动画
Item {
    id: button
    property string text
    property string icon
    // 右边的小箭头：-90 朝上，90 朝下，空的没有
    property var arrow
    property bool slim: false
    property bool framed: true
    property bool lit: false
    property real least: 100
    // 图标和字隔多远
    property real space: 2
    signal clicked
    readonly property real full: Math.max(least, (icon ? 16 + space : 0) + words.implicitWidth + (arrow !== undefined ? 17 : 0) + 25.6)
    width: slim ? 34 : full; height: 34
    Behavior on width { enabled: !Theme.still; NumberAnimation { duration: 300; easing.type: Easing.InOutQuad } }
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Plate { anchors.fill: parent; radius: 8; plain: true; color: hot.hovered ? Theme.dark ? "#303036" : "#f1f2f3" : Theme.dark ? "#26262b" : "#ffffff"; borderWidth: button.framed ? .8 : 0; borderColor: Theme.dark ? "#38383f" : "#e3e5e7"; Behavior on color { ColorAnimation { duration: 200 } } }
    Row {
        anchors.centerIn: parent; spacing: button.space
        Icon { visible: !!button.icon; size: 16; name: button.icon; color: button.lit ? "#00aeec" : Theme.dark ? "#d4d4dc" : Theme.text1; anchors.verticalCenter: parent.verticalCenter }
        Label { id: words; visible: opacity > 0; opacity: button.slim ? 0 : 1; width: button.slim ? 0 : implicitWidth; height: 34; text: button.text; px: 14; color: Theme.dark ? "#d4d4dc" : Theme.text1; Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 200 } } }
        Nib { visible: button.arrow !== undefined && !button.slim; scale: .82; rotation: button.arrow ?? 0; color: words.color; anchors.verticalCenter: parent.verticalCenter; Behavior on rotation { enabled: !Theme.still; NumberAnimation { duration: 300 } } }
    }
    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
    Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: button.clicked() }
}
