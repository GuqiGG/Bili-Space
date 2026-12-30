import QtQuick
import BiliSpace

// 「查看更多 ›」
SortChip {
    id: button
    kind: "frame"
    width: 100; height: 34
    text: "查看更多"
    tail: 14
    Nib { x: button.width - 29; anchors.verticalCenter: parent.verticalCenter; color: button.ink }
}
