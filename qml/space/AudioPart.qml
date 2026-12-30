import QtQuick
import BiliSpace
import BiliSpace.Core

// 投稿里的音频：一行一首，点了在下面的播放条里放
Item {
    id: part
    property var desk
    property int at: 1
    property int pages: 1
    property int total: 0
    property var songs: []
    property bool ready: false
    property string wrong
    property int turn: 0
    signal settled
    height: songs.length ? songs.length * 72 + (pages > 1 ? 90 : 20) : 340
    function load(page) {
        const now = ++turn
        Account.get("/audio/music-service/web/song/upper", { uid: desk.mid, pn: page, ps: 30, order: 1 }, (data, error) => {
            if (now !== turn) return
            ready = true; wrong = error
            if (error) return settled()
            at = page; pages = data?.pageCount ?? 1; total = data?.totalSize ?? 0
            songs = Array.from(data?.data ?? []).map(s => ({ sid: String(s.id), title: s.title ?? "", cover: s.cover ?? "", author: s.author || s.uname || "", length: s.duration ?? 0, play: Words.amount(s.statistic?.play ?? 0), date: s.passtime ? Qt.formatDate(new Date(s.passtime * 1000), "yyyy-MM-dd") : "" }))
            settled()
        })
    }
    Component.onCompleted: load(1)
    Repeater {
        model: part.songs
        Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool on: Tunes.song?.sid === modelData.sid
            objectName: "song-" + index
            y: index * 72; width: part.width; height: 64
            Rectangle { anchors.fill: parent; radius: 8; color: row.on ? Qt.alpha("#00aeec", .1) : hot.hovered ? Theme.bone : "transparent"; Behavior on color { ColorAnimation { duration: 150 } } }
            Picture { x: 8; y: 8; width: 48; height: 48; radius: 6; plain: true; address: row.modelData.cover }
            Rectangle { visible: hot.hovered || row.on; x: 8; y: 8; width: 48; height: 48; radius: 6; color: "#73000000"; Icon { anchors.centerIn: parent; size: 18; name: row.on && Tunes.playing ? "pause" : "playFull"; color: "white" } }
            Label { x: 70; y: 11; width: parent.width - 300; height: 22; elide: Text.ElideRight; raw: true; text: row.modelData.title; px: 14; bold: true; color: row.on ? "#00aeec" : Theme.text1 }
            Label { x: 70; y: 34; height: 18; raw: true; text: row.modelData.author; px: 12; color: Theme.text3 }
            Label { anchors { right: parent.right; rightMargin: 180 } height: 64; raw: true; text: "▶ " + row.modelData.play; px: 12; color: Theme.text3 }
            Label { anchors { right: parent.right; rightMargin: 80 } height: 64; raw: true; text: row.modelData.date; px: 12; color: Theme.text3 }
            Label { anchors { right: parent.right; rightMargin: 16 } height: 64; raw: true; text: Tunes.time(row.modelData.length); px: 12; color: Theme.text3 }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: if (row.on) Tunes.playing = !Tunes.playing; else Tunes.play(part.songs, row.index) }
        }
    }
    JumpPager { visible: part.pages > 1; x: (parent.width - width) / 2; y: part.songs.length * 72 + 24; page: part.at; pages: part.pages; total: part.total; onTurn: n => part.load(n) }
    Hollow { visible: part.ready && !part.songs.length; width: parent.width; empty: !part.wrong; retry: !!part.wrong; text: part.wrong || "空间主人还没投过音频，这里什么也没有..."; desk: part.desk; onAgain: part.load(part.at) }
}
