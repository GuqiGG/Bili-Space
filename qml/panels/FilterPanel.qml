import QtQuick
import BiliSpace
import BiliSpace.Core

// 首页左下角的过滤：常用的几条直接改
PopCard {
    id: panel
    signal more
    // 改了哪一条都换一批
    signal tweaked
    readonly property bool touched: Prefs.feedOnlyFollow || Prefs.feedHideWatched || Prefs.feedMinPlay > 0 || Prefs.feedMinFans > 0 || Prefs.feedMinDuration > 0
    function set(key, value) { Prefs[key] = value; tweaked() }
    width: 264
    height: 309.6
    corner: 24
    color: Theme.bg
    outline: Theme.line
    rise: 0
    small: .9
    enterMs: Theme.bounce ? 520 : 260
    fadeAt: .5
    leaveMs: 140
    curve: Theme.bounce ? Curves.spring : Curves.ease
    originX: -20
    originY: height - 78
    shadeBlur: 60
    shadeY: 20

    readonly property var selects: {
        const out = {}
        for (const page of App.pages) for (const group of page.groups || []) for (const row of group.rows) if (row.type === "select") out[row.key] = row
        return out
    }
    Label { x: 16.8; y: 16.8; text: "首页过滤"; px: 15; line: 24 }
    Label {
        objectName: "filterReset"
        visible: panel.touched
        anchors { right: parent.right; rightMargin: 16.8 }
        y: 16.8; height: 24
        text: "重置"; px: 12; color: clear.hovered ? Theme.accent : Theme.muted
        HoverHandler { id: clear; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: { Prefs.feedOnlyFollow = Prefs.feedHideWatched = false; Prefs.feedMinPlay = Prefs.feedMinFans = Prefs.feedMinDuration = 0; panel.tweaked() } }
    }
    Column {
        x: 16.8; y: 48.8
        width: 230.4
        Repeater {
            model: [["feedOnlyFollow", "只看关注"], ["feedHideWatched", "不推荐看过的"], ["feedMinPlay", "最低播放量"], ["feedMinFans", "UP 主最低粉丝数"], ["feedMinDuration", "最短时长"]]
            Item {
                id: cell
                required property var modelData
                readonly property var choice: panel.selects[modelData[0]]
                width: parent.width
                height: 40
                Label { anchors.verticalCenter: parent.verticalCenter; text: cell.modelData[1]; px: 13 }
                Switch { visible: !cell.choice; anchors { right: parent.right; verticalCenter: parent.verticalCenter } name: cell.modelData[1]; checked: !cell.choice && Prefs[cell.modelData[0]] === true; onToggled: on => panel.set(cell.modelData[0], on) }
                Loader {
                    active: !!cell.choice
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    sourceComponent: Select { width: 104; lined: true; name: cell.modelData[1]; options: cell.choice.options; value: Prefs[cell.modelData[0]]; onPicked: v => panel.set(cell.modelData[0], v) }
                }
            }
        }
    }
    Item {
        x: 16.8; y: 258.8
        width: 230.4; height: 34
        Plate { anchors.fill: parent; radius: 13.5; color: Theme.field }
        Label { anchors.centerIn: parent; text: "更多过滤设置"; px: 12; color: go.hovered ? Theme.ink : Theme.muted }
        HoverHandler { id: go; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: panel.more() }
    }
}
