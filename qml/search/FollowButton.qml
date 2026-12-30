import QtQuick
import BiliSpace

// 「+ 关注」。关注了就变灰，写着已关注，再点一下取消
SortChip {
    property bool followed: false
    width: 100; height: 32
    kind: followed ? "frame" : "main"
    text: followed ? (hovered ? "取消关注" : "已关注") : "+ 关注"
}
