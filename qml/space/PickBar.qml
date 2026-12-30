import QtQuick
import BiliSpace
import BiliSpace.Core

// 批量管理时那一排：全选、几个动作、完成
Row {
    id: bar
    property bool on: false
    property int count: 0
    property int all: 0
    // [字, 编号]
    property var acts: []
    property bool busy: false
    signal start
    signal every
    signal stop
    signal act(string id)
    spacing: 10
    PillButton { objectName: "pickStart"; visible: !bar.on; height: 32; text: "批量管理"; onClicked: bar.start() }
    Label { visible: bar.on; height: 32; text: bar.busy ? "正在处理…" : "已选 " + bar.count; px: 13; color: Theme.text2 }
    PillButton { objectName: "pickAll"; visible: bar.on; height: 32; text: bar.count && bar.count === bar.all ? "全不选" : "全选"; onClicked: bar.every() }
    Repeater { model: bar.on ? bar.acts : []; PillButton { required property var modelData; objectName: "pick-" + modelData[1]; height: 32; enabled: bar.count > 0 && !bar.busy; opacity: enabled ? 1 : .5; text: modelData[0]; onClicked: bar.act(modelData[1]) } }
    PillButton { objectName: "pickStop"; visible: bar.on; height: 32; primary: true; text: "完成"; onClicked: bar.stop() }
}
