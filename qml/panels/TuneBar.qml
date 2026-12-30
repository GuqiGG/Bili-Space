import QtQuick
import BiliSpace
import BiliSpace.Core

// 音频的播放条，待在窗口下边中间，换到别的页面也接着放
Item {
    id: bar
    readonly property bool on: !!Tunes.song
    readonly property alias view: view
    signal say(string text)
    width: Math.min(600, parent.width - 160); height: 68
    x: (parent.width - width) / 2; y: parent.height - (on ? height + 18 : -20)
    visible: y < parent.height
    Behavior on y { enabled: !Theme.still; NumberAnimation { duration: 320; easing: Curves.ease } }
    property var last: null
    readonly property var song: Tunes.song ?? last
    Connections { target: Tunes; function onSongChanged() { if (Tunes.song) bar.last = Tunes.song } function onAddressChanged() { if (Tunes.address) view.open(Tunes.address, "", 0); else view.close() } function onWrongChanged() { if (Tunes.wrong) bar.say(Tunes.wrong) } }
    function state() { return { tune: true, on: on, title: song?.title ?? "", at: Tunes.at, playing: Tunes.playing, ready: view.ready, position: view.position, duration: view.duration, wrong: Tunes.wrong } }
    Shade { corner: 16; blur: 36; offset: Qt.vector2d(0, 10); color: "#40000000" }
    Plate { anchors.fill: parent; radius: 16; color: Theme.panel }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: wheel => wheel.accepted = true }
    // 没有画面，只出声音
    VideoView { id: view; width: 2; height: 2; opacity: .01; paused: !Tunes.playing; volume: Prefs.playerVolume; muted: Prefs.playerMuted; onEndedChanged: if (ended) { if (Tunes.list.length > 1) Tunes.step(1); else Tunes.playing = false } onFailed: bar.say("这首放不了") }
    Picture { x: 12; y: 12; width: 44; height: 44; radius: 8; address: bar.song?.cover ?? "" }
    Label { x: 68; y: 11; width: parent.width - 320; height: 20; elide: Text.ElideRight; raw: true; text: bar.song?.title ?? ""; px: 14; bold: true }
    Label { x: 68; y: 32; width: parent.width - 320; height: 16; elide: Text.ElideRight; raw: true; text: bar.song?.author ?? ""; px: 11; color: Theme.muted }
    Row {
        anchors { right: parent.right; rightMargin: 44 } y: 12; spacing: 4
        component Key: Item {
            id: key
            property string icon
            property real size: 16
            signal clicked
            width: 34; height: 34
            scale: tap.pressed ? .9 : 1
            Rectangle { anchors.fill: parent; radius: 17; color: hot.hovered ? Theme.field : "transparent"; Behavior on color { ColorAnimation { duration: 150 } } }
            Icon { anchors.centerIn: parent; size: key.size; name: key.icon; color: hot.hovered ? Theme.accent : Theme.ink }
            HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
            Tap { id: tap; onTapped: key.clicked() }
        }
        Label { height: 34; raw: true; text: Tunes.time(view.position) + " / " + Tunes.time(view.duration || bar.song?.length); px: 12; color: Theme.muted; width: implicitWidth + 8 }
        Key { objectName: "tuneBack"; visible: Tunes.list.length > 1; icon: "back1"; onClicked: Tunes.step(-1) }
        Key { objectName: "tunePlay"; icon: Tunes.playing ? "pause" : "playFull"; size: 20; onClicked: { if (view.ended) view.seek(0); Tunes.playing = !Tunes.playing } }
        Key { objectName: "tuneNext"; visible: Tunes.list.length > 1; icon: "skip"; onClicked: Tunes.step(1) }
    }
    Item { objectName: "tuneShut"; x: parent.width - 34; y: 20; width: 22; height: 22; Icon { anchors.centerIn: parent; size: 12; name: "close"; color: off.hovered ? Theme.accent : Theme.muted } HoverHandler { id: off; cursorShape: Qt.PointingHandCursor } Tap { onTapped: Tunes.shut() } }
    Item {
        id: rail
        objectName: "tuneRail"
        x: 68; y: 50; width: parent.width - 88; height: 14
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: slide.containsMouse || slide.pressed ? 5 : 3; radius: height / 2; color: Theme.field; Behavior on height { NumberAnimation { duration: 120 } } Rectangle { height: parent.height; radius: height / 2; color: Theme.accent; width: parent.width * Math.max(0, Math.min(1, slide.pressed ? slide.mouseX / rail.width : view.duration > 0 ? view.position / view.duration : 0)) } }
        MouseArea { id: slide; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onReleased: view.seek(Math.max(0, Math.min(1, mouseX / rail.width)) * view.duration) }
    }
}
