import QtQuick
import BiliSpace
import BiliSpace.Core

// 进度条。鼠标放上去变粗，显示时间和那一刻的画面
Item {
    id: bar
    property VideoView view
    property var shots: null
    property real u: 1
    // 高能的地方，标黄
    property var hot: []
    readonly property real total: Math.max(.001, view ? view.duration : 0)
    readonly property bool busy: area.pressed
    readonly property bool hovered: area.containsMouse
    readonly property real thick: Prefs.progressHeight * (area.containsMouse || busy ? 1.5 : 1)
    readonly property real spot: Math.max(0, Math.min(1, area.mouseX / Math.max(1, width)))
    // 拖的时候先跟着鼠标走，松手再跳
    readonly property real shown: busy ? spot : (view ? view.position / total : 0)
    height: 16

    component Track: Rectangle { x: 0; anchors.verticalCenter: parent.verticalCenter; height: bar.thick; radius: Math.min(height / 2, Prefs.progressRadius); antialiasing: true; Behavior on height { NumberAnimation { duration: 120 } } }
    Track { width: parent.width; color: "#33ffffff" }
    Track { width: parent.width * Math.min(1, (bar.view ? bar.view.buffered : 0) / bar.total); color: "#4dffffff" }
    Track { width: parent.width * Math.min(1, bar.shown); color: Prefs.progressColor }
    Repeater { model: bar.total > 1 ? bar.hot : []; Rectangle { required property real modelData; x: bar.width * Math.min(1, modelData / bar.total) - 2; anchors.verticalCenter: parent.verticalCenter; width: 4; height: Math.max(10, bar.thick + 6); radius: 2; color: "#ffb21a" } }
    Rectangle {
        visible: Prefs.progressThumb
        x: bar.width * Math.min(1, bar.shown) - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: 14; height: 14; radius: 7
        color: "white"
        antialiasing: true
        border { width: 3; color: Prefs.progressColor }
        scale: area.containsMouse || bar.busy ? 1 : 0
        Behavior on scale { enabled: !Theme.still; NumberAnimation { duration: 200; easing: Curves.ease } }
    }
    MouseArea {
        id: area
        anchors { fill: parent; topMargin: -4; bottomMargin: -4 }
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onReleased: bar.view.seek(bar.spot * bar.view.duration)
    }

    Item {
        id: peek
        visible: (area.containsMouse || bar.busy) && bar.total > 1
        readonly property real at: bar.spot * bar.total
        readonly property bool pictured: !!bar.shots?.image?.length
        readonly property int frame: {
            const list = bar.shots?.index ?? []
            let low = 0, high = list.length - 1
            while (low < high) { const mid = (low + high + 1) >> 1; if (list[mid] <= at) low = mid; else high = mid - 1 }
            // 第一个 0 是占位的
            return Math.max(0, low - 1)
        }
        width: pictured ? 160 : clock.implicitWidth + 14
        height: pictured ? 90 : 26
        x: Math.max(0, Math.min(bar.width - width, bar.spot * bar.width - width / 2))
        y: -height - 8
        Rectangle { anchors.fill: parent; radius: 2; color: "#e6141414" }
        Item {
            anchors.fill: parent
            clip: true
            visible: peek.pictured
            Image {
                readonly property int across: bar.shots?.img_x_len || 10
                readonly property int down: bar.shots?.img_y_len || 10
                readonly property int cell: peek.frame % (across * down)
                source: peek.pictured ? Account.picture(String(bar.shots.image[Math.min(bar.shots.image.length - 1, Math.floor(peek.frame / (across * down)))])) : ""
                width: 160 * across; height: 90 * down
                x: -160 * (cell % across); y: -90 * Math.floor(cell / across)
                asynchronous: true
                // 换到下一张大图时先留着旧的，不然会黑一下
                retainWhileLoading: true
            }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 24; gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: "#b3000000" } } }
        }
        Label { id: clock; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: peek.pictured ? 4 : (parent.height - height) / 2 } text: { const s = Math.floor(peek.at), two = n => String(n).padStart(2, "0"); return (s >= 3600 ? two(Math.floor(s / 3600)) + ":" : "") + two(Math.floor(s / 60) % 60) + ":" + two(s % 60) } color: "white"; px: 12; bold: true }
    }
}
