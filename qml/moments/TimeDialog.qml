import QtQuick
import BiliSpace
import BiliSpace.Core

// 定时发布：选哪天几点。网页限制最早五分钟后，最晚九十天
Modal {
    id: dialog
    property var done: null
    property int day: 0
    property int hour: 12
    property int minute: 0
    signal say(string text)
    boxWidth: 420; boxHeight: 196
    function ask(at, then) {
        done = then
        const t = new Date(Math.max(at ? at * 1000 : 0, Date.now() + 3600000)), start = new Date(); start.setHours(0, 0, 0, 0)
        day = Math.floor((t - start) / 86400000); hour = t.getHours(); minute = Math.floor(t.getMinutes() / 5) * 5; open = true
    }
    function moment_() { const t = new Date(); t.setHours(hour, minute, 0, 0); return new Date(t.getTime() + day * 86400000) }
    function named(n) { const t = new Date(Date.now() + n * 86400000); return n === 0 ? "今天" : n === 1 ? "明天" : (t.getMonth() + 1) + "月" + t.getDate() + "日" }
    function fire() {
        const t = moment_()
        if (t.getTime() < Date.now() + 300000) return say("时间不可早于当前5分钟")
        open = false
        done?.(Math.floor(t.getTime() / 1000))
    }
    component Wheel_: Item {
        id: spin
        property string text
        signal step(int by)
        width: 110; height: 36
        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#29292e" : "#f1f2f3" }
        Label { anchors.centerIn: parent; text: spin.text; px: 14; color: Theme.text1 }
        Item { objectName: spin.objectName + "Less"; width: 30; height: 36; Nib { x: 8; y: 11.5; rotation: 180; color: Theme.text2 } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: spin.step(-1) } }
        Item { objectName: spin.objectName + "More"; x: parent.width - 30; width: 30; height: 36; Nib { x: 8; y: 11.5; color: Theme.text2 } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: spin.step(1) } }
        WheelHandler { onWheel: event => spin.step(event.angleDelta.y > 0 ? -1 : 1) }
    }
    Label { x: 28; y: 26; height: 24; text: "定时发布"; px: 16; bold: true; color: Theme.text1 }
    Row {
        x: 28; y: 70; spacing: 12
        Wheel_ { objectName: "timeDay"; width: 140; text: dialog.named(dialog.day); onStep: by => dialog.day = Math.max(0, Math.min(89, dialog.day + by)) }
        Wheel_ { objectName: "timeHour"; width: 100; text: String(dialog.hour).padStart(2, "0") + " 时"; onStep: by => dialog.hour = (dialog.hour + by + 24) % 24 }
        Wheel_ { objectName: "timeMinute"; width: 100; text: String(dialog.minute).padStart(2, "0") + " 分"; onStep: by => dialog.minute = (dialog.minute + by * 5 + 60) % 60 }
    }
    Row {
        anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 20 }
        spacing: 12
        PillButton { objectName: "timeNo"; height: 32; text: "取消"; onClicked: dialog.open = false }
        WebButton { objectName: "timeYes"; width: 100; height: 32; text: "定时发布"; onClicked: dialog.fire() }
    }
}
