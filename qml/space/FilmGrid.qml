import QtQuick
import BiliSpace

// 一格一格的视频卡。只看不管从哪来：desk 是个人主页
Item {
    id: grid
    property var desk
    property var films: []
    property int columns: 4
    property bool named: false
    // 每张卡下面那行小字，默认是日期
    property var note: card => card.date
    property string prefix: "film-"
    // 自己的投稿，右上角多一个菜单；批量管理时点一下是选中
    property bool own: false
    property bool picking: false
    property var picked: ({})
    signal toggled(var card)
    readonly property real cell: (width - (columns - 1) * 16) / columns
    readonly property real rowH: cell * 9 / 16 + 86
    height: films.length ? Math.ceil(films.length / columns) * rowH - 20 : 0
    Repeater {
        model: grid.films
        FilmCard {
            required property var modelData
            required property int index
            objectName: grid.prefix + index
            x: index % grid.columns * (grid.cell + 16); y: Math.floor(index / grid.columns) * grid.rowH
            width: grid.cell
            card: modelData; named: grid.named; note: grid.note(modelData)
            later: !!grid.desk.laters[modelData.bvid]
            onPlay: if (!modelData.gone) grid.desk.play(modelData)
            onOwner: grid.desk.space(modelData.mid)
            onKeep: grid.desk.keep(modelData)
            own: grid.own && !grid.picking
            onDots: from => grid.desk.cardMenu(from, modelData)
            Item {
                id: cover_
                visible: grid.picking
                objectName: "pickFilm-" + parent.index
                readonly property bool on: grid.picked[parent.modelData.aid] === true
                width: parent.width; height: parent.height - 16
                Plate { width: parent.width; height: parent.width * 9 / 16; radius: 6; plain: true; color: cover_.on ? "#5900aeec" : "#40000000" }
                CheckMark { x: 10; y: 10; on: cover_.on }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: grid.toggled(cover_.parent.modelData) }
            }
        }
    }
}
