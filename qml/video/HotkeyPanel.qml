import QtQuick
import BiliSpace
import BiliSpace.Core

// 快捷键说明。样子和说法照网页，多出来的几条是我们自己有的
Item {
    id: panel
    property bool open: false
    readonly property var list: [
        ["Space", "播放/暂停"], ["→", "单次快进5s，长按倍速播放"], ["长按 → + ↑/↓", "倍速播放（可选倍速）"], ["←", "快退5s"],
        ["↑", "音量增加5%"], ["↓", "音量降低5%"], ["Esc", "退出全屏"], ["媒体键 play/pause", "播放/暂停"], ["F", "全屏/退出全屏"],
        ["[", "多P 上一个"], ["]", "多P 下一个"], ["Enter", "发弹幕"], ["C", "打开/收起评论"], ["D", "开启/关闭弹幕"], ["M", "开启/关闭静音"],
        ["Shift + 1", "一倍速（正常倍速）"], ["Shift + 2", "二倍速"]].concat(Prefs.speedKeys ? [["1 ~ 9", "一倍速到九倍速"]] : []).concat([
        ["Q", "点赞，长按一键三连"], ["W", "投币"], ["E", "收藏"], ["Alt + ←/→", "后退/前进"], ["Ctrl + W", "关掉这个视频"], ["Ctrl + 1 ~ 9", "切到第几个打开的视频"], ["Ctrl + T", "回首页"], ["Ctrl + 滚轮、+/-", "放大/缩小界面"], ["Ctrl + 0", "界面回到 100%"], ["Ctrl + Enter", "发布评论"]]).concat(Prefs.bossHotkey ? [["Alt + Q", "老板键，隐藏/恢复窗口"]] : [])
    visible: open
    anchors.centerIn: parent
    width: Math.min(400, parent.width - 20); height: Math.min(329, parent.height - 20)
    Plate { anchors.fill: parent; radius: 4; plain: true; color: "#e6212121" }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: wheel => wheel.accepted = true }
    Label { anchors.horizontalCenter: parent.horizontalCenter; height: 40; text: "快捷键说明"; px: 16; bold: true; color: "white" }
    Rectangle { y: 40; width: parent.width; height: 1; color: "#1affffff" }
    Item { objectName: "hotkeyClose"; x: parent.width - 32; y: 10; width: 22; height: 22; Icon { anchors.centerIn: parent; size: 14; name: "close"; color: "white" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: panel.open = false } }
    Smooth {
        x: 20; y: 51; width: parent.width - 40; height: parent.height - 61
        contentHeight: rows.height
        Column {
            id: rows
            Repeater {
                model: panel.list
                Item {
                    id: row
                    required property var modelData
                    width: 360; height: 24
                    Label { width: 120; height: 24; horizontalAlignment: Text.AlignHCenter; text: row.modelData[0]; px: 12; color: "white" }
                    Label { x: 120; height: 24; text: row.modelData[1]; px: 12; color: "#999999" }
                }
            }
        }
    }
}
