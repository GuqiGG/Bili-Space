import QtQuick
import BiliSpace

// 按钮上的小箭头，朝右；转 90 度就是朝下
Item {
    id: nib
    property alias color: mark.color
    width: 13; height: 13
    Icon { id: mark; anchors.centerIn: parent; size: 20; stroke: 1.3; name: "right" }
}
