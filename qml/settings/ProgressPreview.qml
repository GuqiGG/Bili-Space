import QtQuick
import BiliSpace
import BiliSpace.Core

// 播放进度条的实时预览
Item {
    id: box
    property real z1: Theme.zoom
    implicitHeight: 116 * z1
    Plate {
        x: 16 * box.z1; y: 14 * box.z1
        width: parent.width - 32 * box.z1; height: 88 * box.z1
        radius: 15 * box.z1
        color: "#111113"
        Label { x: 18 * box.z1; y: 14 * box.z1; text: "进度条预览"; color: "#c0c0c8"; px: 11 * box.z1 }
        Item {
            x: 18 * box.z1
            width: parent.width - 36 * box.z1
            height: Prefs.progressHeight * box.z1
            y: 68 * box.z1 - height
            Rectangle { anchors.fill: parent; radius: Math.min(height / 2, Prefs.progressRadius * box.z1); color: "#25ffffff" }
            Rectangle { width: parent.width * .8; height: parent.height; radius: Math.min(height / 2, Prefs.progressRadius * box.z1); color: "#30ffffff" }
            Rectangle { id: played; width: parent.width * .58; height: parent.height; radius: Math.min(height / 2, Prefs.progressRadius * box.z1); color: Prefs.progressColor }
            Rectangle { visible: Prefs.progressThumb; width: 10 * box.z1; height: width; radius: width / 2; x: played.width - width / 2; anchors.verticalCenter: parent.verticalCenter; color: Prefs.progressColor; antialiasing: true }
        }
    }
}
