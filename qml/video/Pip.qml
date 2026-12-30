import QtQuick
import QtQuick.Window
import BiliSpace
import BiliSpace.Core

// 画中画：总在最前面的小窗。画面和弹幕是从播放页搬过来的，不是另外放一份。
// 弹幕要不要、多宽以上才有，由设置里的「画中画弹幕」管
Window {
    id: pip
    objectName: "pip"
    property VideoView show
    readonly property alias holder: holder
    readonly property real ratio: show && show.facts.width > 0 && show.facts.height > 0 ? show.facts.width / show.facts.height : 16 / 9
    signal back
    signal shut
    // 不跟着主窗口最小化
    transientParent: null
    // 自动测试时待在最底层，不抢焦点
    flags: App.testing ? Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnBottomHint | Qt.WindowDoesNotAcceptFocus : Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "black"
    width: 560
    height: Math.round(width / ratio)
    // 竖着的视频别太高
    onRatioChanged: if (ratio < 1) width = Math.min(width, 270)
    property bool placed: false
    function appear(screen) {
        if (!placed) {
            placed = true
            x = screen.virtualX + screen.desktopAvailableWidth - width - 24
            y = screen.virtualY + screen.desktopAvailableHeight - height - 24
        }
        visible = true
        App.soften(pip)
    }

    Item { id: holder; anchors.fill: parent }
    Item {
        anchors.fill: parent
        focus: true
        Keys.onSpacePressed: pip.show.paused = !pip.show.paused
        Keys.onEscapePressed: pip.back()
        HoverHandler { id: over }
        // 按在按钮上时不抢
        DragHandler { target: null; grabPermissions: PointerHandler.TakeOverForbidden; onActiveChanged: if (active) pip.startSystemMove() }
        Tap { onDoubleTapped: pip.back() }
        Item {
            anchors.fill: parent
            opacity: over.hovered || pip.show?.paused ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            Rectangle { anchors.fill: parent; color: "#59000000" }
            component Knob: Item {
                id: knob
                property string icon
                property string label
                property real glyph: 18
                signal clicked
                width: 32; height: 32
                scale: press.pressed ? .9 : 1
                Behavior on scale { NumberAnimation { duration: 120 } }
                Rectangle { anchors.fill: parent; radius: width / 2; antialiasing: true; color: hot.hovered ? "#b3000000" : "#80000000"; Behavior on color { ColorAnimation { duration: 120 } } }
                Icon { anchors.centerIn: parent; size: knob.glyph; name: knob.icon; color: "white" }
                HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                Tap { id: press; gesturePolicy: Tap.ReleaseWithinBounds; onTapped: knob.clicked() }
                Accessible.role: Accessible.Button
                Accessible.name: label
                Accessible.onPressAction: clicked()
            }
            Knob { objectName: "pipBack"; x: 10; y: 10; icon: "pip"; label: "回到播放页"; onClicked: pip.back() }
            Knob { objectName: "pipShut"; anchors { right: parent.right; top: parent.top; margins: 10 } icon: "close"; glyph: 16; label: "关闭小窗"; onClicked: pip.shut() }
            Knob { objectName: "pipPlay"; anchors.centerIn: parent; width: 52; height: 52; glyph: 24; icon: pip.show?.paused || pip.show?.ended ? "playFull" : "pause"; label: "播放或暂停"; onClicked: pip.show.paused = pip.show.ended ? false : !pip.show.paused }
            Item {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 3
                Rectangle { anchors.fill: parent; color: "#40ffffff" }
                Rectangle { height: 3; width: parent.width * Math.min(1, (pip.show?.position ?? 0) / Math.max(.01, pip.show?.duration ?? 1)); color: Prefs.progressColor }
            }
        }
        // 右下角拖着改大小，比例不变
        Item {
            anchors { right: parent.right; bottom: parent.bottom }
            width: 22; height: 22
            HoverHandler { cursorShape: Qt.SizeFDiagCursor }
            DragHandler {
                target: null
                property real from: 0
                onActiveChanged: if (active) from = pip.width
                onActiveTranslationChanged: if (active) pip.width = Math.round(Math.max(200, Math.min(1280, from + activeTranslation.x)))
            }
        }
    }
}
