import QtQuick
import BiliSpace
import BiliSpace.Core

// 设置 → 观看记录：最近七天每天看了多久。只存在这台电脑上
Column {
    id: report
    property real z1: 1
    property var days: Memo.week()
    readonly property real total: days.reduce((sum, d) => sum + d.seconds, 0)
    readonly property real most: Math.max(60, ...days.map(d => d.seconds))
    readonly property string line: "最近 7 天 " + last(total) + " · 今天 " + last(days[6]?.seconds ?? 0)
    function last(n) { return Math.floor(n / 3600) + " 小时 " + Math.floor(n % 3600 / 60) + " 分钟" }
    Timer { interval: 5000; repeat: true; running: report.visible; onTriggered: report.days = Memo.week() }
    spacing: 14 * z1
    Label { objectName: "weekLine"; text: report.line; px: 14 * report.z1 }
    Column {
        width: parent.width; spacing: 8 * report.z1
        Repeater {
            model: report.days
            Item {
                id: row
                required property var modelData
                required property int index
                width: parent.width; height: 20 * report.z1
                Label { height: parent.height; raw: true; text: row.modelData.day.slice(5); px: 12 * report.z1; color: row.index === 6 ? Theme.ink : Theme.muted }
                Item {
                    x: 56 * report.z1; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 110 * report.z1; height: 8 * report.z1
                    Rectangle { anchors.fill: parent; radius: height / 2; antialiasing: true; color: Theme.field }
                    Rectangle { visible: row.modelData.seconds > 0; width: Math.max(height, parent.width * row.modelData.seconds / report.most); height: parent.height; radius: height / 2; antialiasing: true; color: row.index === 6 ? Theme.accent : Qt.alpha(Theme.accent, .5) }
                }
                Label { anchors.right: parent.right; height: parent.height; text: report.last(row.modelData.seconds); px: 12 * report.z1; color: row.index === 6 ? Theme.ink : Theme.muted }
            }
        }
    }
    Label { width: parent.width; wrapMode: Text.Wrap; text: "只记每天看了多久，存在这台电脑上，不会发出去"; px: 11 * report.z1; line: 18.7 * report.z1; color: Theme.muted }
}
