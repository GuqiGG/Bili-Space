import QtQuick
import BiliSpace

// 页面内容还没做的地方，先摆骨架
Item {
    id: hold
    property string route
    readonly property var names: ({ home: "首页", swipe: "精选", dynamic: "动态", history: "历史", watchlater: "稍后再看", search: "搜索" })
    readonly property int columns: width <= 800 ? 2 : width <= 1100 ? 3 : Math.max(4, Math.min(10, Math.floor(width / 280)))
    readonly property real cell: (width - 96 - (columns - 1) * 20) / columns
    Rectangle { anchors.fill: parent; color: Theme.page }
    Grid {
        x: 48; y: 36
        columns: hold.columns
        columnSpacing: 20
        rowSpacing: 28
        opacity: Theme.dark ? .5 : .8
        Repeater {
            model: hold.columns * 3
            Column {
                spacing: 10
                Plate { width: hold.cell; height: width * 9 / 16; radius: 15; color: Theme.bg }
                Plate { width: hold.cell * .86; height: 13; radius: 6; color: Theme.bg }
                Plate { width: hold.cell * .5; height: 11; radius: 5; color: Theme.bg }
            }
        }
    }
    Label {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 }
        text: (hold.names[hold.route] || hold.route) + "还没做，这一版先做框架"
        color: Theme.muted
        px: 13
    }
}
