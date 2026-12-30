import QtQuick
import BiliSpace
import BiliSpace.Core

// 弹幕上面那一排还在展示的醒目留言。颜色从右往左褪，褪完就下架；点一下看全文
Item {
    id: strip
    property var room
    property var notes: []
    property var shown: null
    property real clock: Date.now() / 1000
    height: notes.length ? 34 : 0
    visible: height > 0
    clip: false
    Behavior on height { NumberAnimation { duration: Theme.still ? 1 : 250; easing: Curves.ease } }
    function clear() { notes = []; shown = null }
    // { id, name, face, mid, price, text, color, dark, from, to }
    function put(n) { if (!n.id || n.to <= Date.now() / 1000) return; notes = [n].concat(notes.filter(o => o.id !== n.id)).sort((a, b) => b.price - a.price).slice(0, 30) }
    function drop(ids) { notes = notes.filter(n => !ids.includes(n.id)); if (shown && ids.includes(shown.id)) shown = null }
    Timer { interval: 1000; repeat: true; running: strip.notes.length > 0; onTriggered: { strip.clock = Date.now() / 1000; const left = strip.notes.filter(n => n.to > strip.clock); if (left.length !== strip.notes.length) { strip.notes = left; if (strip.shown && !left.some(n => n.id === strip.shown.id)) strip.shown = null } } }
    ListView {
        id: belt
        anchors { fill: parent; leftMargin: 10; rightMargin: 10; topMargin: 4 }
        orientation: ListView.Horizontal; spacing: 6; clip: true; interactive: false; boundsBehavior: Flickable.StopAtBounds
        model: strip.notes
        WheelHandler { onWheel: event => belt.contentX = Math.max(0, Math.min(belt.contentWidth - belt.width, belt.contentX - event.angleDelta.y * .6)) }
        delegate: Item {
            id: pill
            required property var modelData
            required property int index
            objectName: "note-" + index
            width: price.implicitWidth + 40; height: 26
            readonly property real rest: Math.max(0, Math.min(1, (modelData.to - strip.clock) / Math.max(1, modelData.to - modelData.from)))
            scale: tap.pressed ? .95 : hot.hovered && !Theme.still ? 1.04 : 1
            Behavior on scale { NumberAnimation { duration: 150 } }
            Rectangle { anchors.fill: parent; radius: 13; antialiasing: true; color: Qt.alpha(pill.modelData.dark, .45) }
            Item { width: parent.width * pill.rest; height: 26; clip: true; Behavior on width { NumberAnimation { duration: 1000 } } Rectangle { width: pill.width; height: 26; radius: 13; antialiasing: true; color: pill.modelData.dark } }
            Picture { x: 3; y: 3; width: 20; height: 20; circle: true; address: pill.modelData.face }
            Label { id: price; x: 28; height: 26; raw: true; text: "¥" + pill.modelData.price; px: 12; bold: true; color: "white" }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { id: tap; onTapped: strip.shown = strip.shown?.id === pill.modelData.id ? null : pill.modelData }
        }
    }
    Item {
        id: card
        property var last: null
        readonly property var one: strip.shown ?? last
        Connections { target: strip; function onShownChanged() { if (strip.shown) card.last = strip.shown } }
        x: 10; y: 38; z: 6; width: parent.width - 20; height: said.implicitHeight + 74
        opacity: strip.shown ? 1 : 0; visible: opacity > 0; scale: strip.shown || Theme.still ? 1 : .94; transformOrigin: Item.Top
        Behavior on opacity { NumberAnimation { duration: Theme.still ? 1 : 180 } }
        Behavior on scale { NumberAnimation { duration: 200; easing: Curves.ease } }
        Shade { corner: 8; blur: 24; offset: Qt.vector2d(0, 6); color: "#40000000" }
        Plate { anchors.fill: parent; radius: 8; plain: true; color: card.one?.dark ?? "#2a60b2" }
        Plate { width: parent.width; height: 48; topLeft: 8; topRight: 8; plain: true; color: card.one?.color || "#edf5ff" }
        MouseArea { anchors.fill: parent; onWheel: wheel => wheel.accepted = true }
        Picture { x: 10; y: 8; width: 32; height: 32; circle: true; address: card.one?.face ?? ""; Tap { onTapped: strip.room.desk.space(card.one.mid) } }
        Label { x: 50; y: 7; width: parent.width - 80; height: 17; elide: Text.ElideRight; raw: true; text: card.one?.name ?? ""; px: 13; color: "#333333" }
        Label { x: 50; y: 25; height: 16; raw: true; text: "¥" + (card.one?.price ?? 0); px: 12; bold: true; color: "#333333" }
        Icon { objectName: "noteClose"; anchors { right: parent.right; rightMargin: 12 } y: 18; size: 11; name: "close"; color: "#666666"; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: strip.shown = null } }
        Label { id: said; x: 12; y: 60; width: parent.width - 24; wrapMode: Text.Wrap; raw: true; text: card.one?.text ?? ""; px: 13; line: 20; color: "white" }
    }
}
