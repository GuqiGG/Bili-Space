import QtQuick
import BiliSpace

// 弹幕的图标：小电视里一个「弹」字，右下角按状态是蓝勾、禁止、齿轮。
// 字是画的，不是打的：右下角的笔画要沿着那个小标记让开一条细缝，三种状态各画了一份
Item {
    id: mark
    property string name
    property real size: 24
    property color color: "white"
    readonly property string kind: name.slice(2)
    width: size; height: size
    Icon { anchors.fill: parent; size: mark.size; name: mark.name; color: mark.color }
    Icon { anchors.fill: parent; size: mark.size; name: "dmWord" + mark.kind; color: mark.color }
    Icon { anchors.fill: parent; size: mark.size; name: mark.kind === "On" ? "dmTick" : mark.kind === "Off" ? "dmBan" : "dmGear"; color: mark.kind === "On" ? "#00aeec" : mark.color }
}
