import QtQuick
import BiliSpace

// 名字后面的等级
Item {
    id: mark
    property int level: 0
    property bool senior: false
    readonly property color ink: ["#c0c0c0", "#c0c0c0", "#8bd29b", "#7bcdef", "#febb8b", "#ee672a", "#ff0000"][Math.max(0, Math.min(6, level))]
    width: senior ? 35 : 26; height: 14
    // 左边矮、右边高的两块拼在一起
    Rectangle { x: 1.3; y: 2.4; width: 23.6; height: 10.4; radius: .8; antialiasing: true; color: mark.ink }
    Rectangle { x: 16; y: 1.2; width: 8.9; height: 11.6; radius: .8; antialiasing: true; color: mark.ink }
    Label { x: 4; y: 2.4; height: 10.4; text: "LV"; px: 9.6; bold: true; tracking: .4; color: "white" }
    Label { x: 16; y: 1.2; width: 8.9; height: 11.6; horizontalAlignment: Text.AlignHCenter; text: mark.level; px: 10.6; bold: true; color: "white" }
    Rectangle { visible: mark.senior; x: 24.4; y: 1.2; width: 10.4; height: 11.6; radius: .8; antialiasing: true; color: mark.ink; Icon { anchors.centerIn: parent; size: 11; name: "bolt"; color: "white" } }
}
