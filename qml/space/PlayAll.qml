import QtQuick
import BiliSpace

// 「播放全部」
SortChip {
    id: button
    kind: "frame"
    width: 100; height: 34
    text: "播放全部"
    tail: -16
    Icon { x: (button.width - 72) / 2; anchors.verticalCenter: parent.verticalCenter; size: 12; name: "playFull"; color: button.ink }
}
