import QtQuick
import BiliSpace
import BiliSpace.Core

// 看大图。左右键翻；滚轮以鼠标为中心放大，点图放大和还原，拖着看；Esc 或点空白关。动图照样动
FocusScope {
    id: photo
    property var list: []
    property int at: 0
    property bool open: false
    property real zoom: 1
    signal save(string address)
    signal copy(string address)
    // 右键菜单找到这里就不再往下找
    readonly property bool wall: true
    readonly property string now: list[at] ?? ""
    readonly property bool moves: /\.gif$/i.test(now.split("@")[0])
    // 100% 就是原大小：屏幕上一个点对应图里一个点
    readonly property real percent: picture.fit * zoom * Screen.devicePixelRatio
    readonly property real most: Math.max(8, 4 / (picture.fit * Screen.devicePixelRatio))
    // 以某一点为中心放大；x、y 从中间算起
    function scaleAt(to, x, y) {
        const next = Math.max(1, Math.min(most, to)), k = next / zoom, a = picture.anchors
        if (next === 1) return still()
        zoom = next
        a.horizontalCenterOffset = x - (x - a.horizontalCenterOffset) * k
        a.verticalCenterOffset = y - (y - a.verticalCenterOffset) * k
    }
    // 点一下图：先到原大小（本来就是原大小的放大一倍），再点还原
    function flip(x, y) { if (zoom > 1) still(); else scaleAt(percent < .95 ? 1 / (picture.fit * Screen.devicePixelRatio) : 2, x, y) }
    signal closed
    onOpenChanged: if (!open) closed()
    anchors.fill: parent
    visible: dim.opacity > 0
    enabled: open
    function show(all, index) { list = all; at = index; still(); open = true; forceActiveFocus() }
    function still() { zoom = 1; picture.anchors.horizontalCenterOffset = picture.anchors.verticalCenterOffset = 0 }
    function turn(by) { if (list.length < 2) return; at = (at + by + list.length) % list.length; still() }
    Keys.onEscapePressed: open = false
    Keys.onLeftPressed: turn(-1)
    Keys.onRightPressed: turn(1)
    Keys.onPressed: event => {
        event.accepted = true
        const ctrl = event.modifiers & Qt.ControlModifier
        if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) scaleAt(zoom * 1.25, 0, 0)
        else if (event.key === Qt.Key_Minus) scaleAt(zoom / 1.25, 0, 0)
        else if (event.key === Qt.Key_0) still()
        else if (ctrl && event.key === Qt.Key_S) save(now)
        else if (ctrl && event.key === Qt.Key_C && !moves) copy(now)
    }
    Rectangle { id: dim; anchors.fill: parent; color: "#d9000000"; opacity: photo.open ? 1 : 0; Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 220 } } }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        property point from
        property bool moved: false
        cursorShape: photo.zoom > 1 ? Qt.OpenHandCursor : Qt.ArrowCursor
        onPressed: mouse => { from = Qt.point(mouse.x - picture.anchors.horizontalCenterOffset, mouse.y - picture.anchors.verticalCenterOffset); moved = false }
        onPositionChanged: mouse => { if (!pressed || photo.zoom <= 1 || !moved && Math.abs(mouse.x - from.x - picture.anchors.horizontalCenterOffset) + Math.abs(mouse.y - from.y - picture.anchors.verticalCenterOffset) < 5) return; moved = true; picture.anchors.horizontalCenterOffset = mouse.x - from.x; picture.anchors.verticalCenterOffset = mouse.y - from.y }
        onClicked: mouse => {
            if (moved) return
            const p = mapToItem(picture, mouse.x, mouse.y)
            if (picture.status === AnimatedImage.Ready && p.x >= 0 && p.y >= 0 && p.x <= picture.width && p.y <= picture.height) photo.flip(mouse.x - width / 2, mouse.y - height / 2)
            else photo.open = false
        }
        onWheel: wheel => photo.scaleAt(photo.zoom * Math.pow(1.2, wheel.angleDelta.y / 120), wheel.x - width / 2, wheel.y - height / 2)
    }
    Film {
        id: picture
        objectName: "photo"
        readonly property string artwork: status === AnimatedImage.Ready ? photo.now.split("@")[0] : ""
        readonly property bool quick: Prefs.saveCommentImages
        anchors.centerIn: parent
        readonly property real fit: implicitWidth > 0 ? Math.min(1, (photo.width - 160) / implicitWidth, (photo.height - 120) / implicitHeight) : 1
        address: photo.open || dim.opacity > 0 ? Account.picture(photo.list[photo.at] ?? "") : ""
        width: implicitWidth * fit; height: implicitHeight * fit
        opacity: status === AnimatedImage.Ready ? dim.opacity : 0
        Behavior on opacity { NumberAnimation { duration: 160 } }
        scale: photo.zoom * (photo.open || Theme.still ? 1 : .94)
        Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Tap { acceptedButtons: Qt.RightButton; enabled: Prefs.saveCommentImages; onTapped: photo.save(photo.list[photo.at]) }
    }
    Label { visible: picture.status !== AnimatedImage.Ready; anchors.centerIn: parent; text: picture.status === AnimatedImage.Error ? "加载失败" : "加载中..."; px: 13; color: "#b3ffffff" }
    Rectangle { x: 14; y: 16; width: paged.implicitWidth + 20; height: 30; radius: 15; antialiasing: true; color: "#99202024"; opacity: dim.opacity }
    Label { id: paged; x: 24; y: 21; height: 20; text: (photo.at + 1) + " / " + photo.list.length; px: 15; bold: true; color: "white" }
    component Knob: Item {
        id: knob
        property string icon
        property real turned: 0
        signal clicked
        width: 44; height: 44
        Rectangle { anchors.fill: parent; radius: 22; antialiasing: true; color: hot.hovered ? "#cc3a3a40" : "#99202024"; Behavior on color { ColorAnimation { duration: 140 } } }
        Icon { anchors.centerIn: parent; size: 20; rotation: knob.turned; name: knob.icon; color: "white" }
        HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
        Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: knob.clicked() }
    }
    Knob { objectName: "photoPrev"; visible: photo.list.length > 1; anchors { left: parent.left; leftMargin: 20; verticalCenter: parent.verticalCenter } icon: "right"; turned: 180; onClicked: photo.turn(-1) }
    Knob { objectName: "photoNext"; visible: photo.list.length > 1; anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } icon: "right"; onClicked: photo.turn(1) }
    Knob { objectName: "photoClose"; anchors { right: parent.right; top: parent.top; margins: 20 } icon: "close"; onClicked: photo.open = false }
    Row {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 22 }
        spacing: 10; opacity: dim.opacity
        Knob { objectName: "photoLess"; icon: "minus"; onClicked: photo.scaleAt(photo.zoom / 1.25, 0, 0) }
        Item {
            objectName: "photoReset"
            width: 74; height: 44
            Rectangle { anchors.fill: parent; radius: 22; antialiasing: true; color: "#99202024" }
            Label { anchors.centerIn: parent; text: Math.round(photo.percent * 100) + "%"; px: 13; bold: true; color: "white" }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: photo.flip(0, 0) }
        }
        Knob { objectName: "photoMore"; icon: "plus"; onClicked: photo.scaleAt(photo.zoom * 1.25, 0, 0) }
        Knob { objectName: "photoSave"; icon: "download"; onClicked: photo.save(photo.now) }
    }
    function state() { return { photo: true, open: open, at: at, count: list.length, zoom: Math.round(zoom * 100) / 100, x: Math.round(picture.anchors.horizontalCenterOffset), y: Math.round(picture.anchors.verticalCenterOffset), moves: moves, frames: picture.frameCount, frame: picture.currentFrame, wide: picture.implicitWidth } }
}
