import QtQuick
import BiliSpace

// 回复树左边的线。lines 里每项：第几级、要不要拐到头像、后面还通不通
Item {
    id: rails
    property var lines: []
    // 拐弯在多高
    property real bend: 23
    readonly property color ink: Theme.dark ? "#3c3c44" : "#d9dce0"
    // 第 0 级在楼主头像正下方，往后在上一级头像下面
    function at(depth) { return depth === 0 ? 39 : 91 + (depth - 1) * 32 }
    Repeater {
        model: rails.lines
        Item {
            id: rail
            required property var modelData
            x: rails.at(modelData.at); width: modelData.elbow ? 80 + modelData.at * 32 - 6 - x : 2; height: rails.height
            Rectangle { visible: rail.modelData.on; y: rail.modelData.from ?? 0; width: 1.6; height: parent.height - y; color: rails.ink }
            Item {
                visible: rail.modelData.elbow
                width: parent.width; height: rails.bend + .8; clip: true
                Rectangle { y: -20; width: parent.width + 20; height: parent.height + 20; radius: 10; antialiasing: true; color: "transparent"; border { width: 1.6; color: rails.ink } }
            }
        }
    }
}
