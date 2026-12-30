import QtQuick
import BiliSpace

// 名字后面的等级和 UP 主标记。每个占一格，和网页一样
Row {
    id: badges
    property int level: 0
    property bool senior: false
    property bool up: false
    height: 30
    Item {
        width: 30; height: 30
        Rectangle { x: .5; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: .6; width: 20.4; height: 9.8; radius: 1; antialiasing: true; color: ["#c0c0c0", "#c0c0c0", "#8bd29b", "#7bcdef", "#febb8b", "#ee672a", "#f04c49"][Math.max(0, Math.min(6, badges.level))]
            Label { anchors.centerIn: parent; text: "LV" + badges.level; px: 8.2; bold: true; tracking: .4; color: "white" }
        }
        // 硬核会员多一道闪电
        Rectangle { visible: badges.senior; x: 20; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: .6; width: 7; height: 9.8; radius: 1; color: "#f04c49"; Icon { anchors.centerIn: parent; size: 9; name: "bolt"; color: "white" } }
    }
    Item {
        visible: badges.up
        width: 24; height: 30
        Rectangle { anchors.centerIn: parent; width: 18; height: 11.6; radius: 2; antialiasing: true; color: "#ff6699"; Label { anchors.centerIn: parent; text: "UP"; px: 9.5; bold: true; color: "white" } }
    }
}
