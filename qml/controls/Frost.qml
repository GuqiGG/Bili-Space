import QtQuick
import QtQuick.Effects
import BiliSpace

// 磨砂底：把 behind 在这一块的画面糊掉，再盖一层半透明的底色。behind 不能是自己的上级
Item {
    id: frost
    property Item behind: null
    property real radius: 20
    property bool on: visible
    // 位置跟着什么变，变了就重新算
    property var nudge: 0
    readonly property real rim: 40
    readonly property point at: { const watch = [nudge, width, height, behind?.width, behind?.height, on]; return behind ? mapToItem(behind, 0, 0) : Qt.point(0, 0) }
    // 多取一圈，边上才糊得匀
    ShaderEffectSource {
        id: sheet
        visible: false
        width: frost.width + frost.rim * 2; height: frost.height + frost.rim * 2
        sourceItem: frost.on ? frost.behind : null
        sourceRect: Qt.rect(frost.at.x - frost.rim, frost.at.y - frost.rim, width, height)
        // 反正要糊掉，一半大就够
        textureSize: Qt.size(Math.max(1, Math.round(width / 2)), Math.max(1, Math.round(height / 2)))
        smooth: true
    }
    Item {
        id: shape
        visible: false
        width: sheet.width; height: sheet.height
        layer.enabled: frost.on
        Plate { x: frost.rim; y: frost.rim; width: frost.width; height: frost.height; radius: frost.radius; plain: true; color: "black" }
    }
    MultiEffect {
        visible: frost.on && !!frost.behind
        x: -frost.rim; y: -frost.rim; width: sheet.width; height: sheet.height
        source: sheet
        blurEnabled: true; blurMax: 48; blur: .8; saturation: .25
        autoPaddingEnabled: false
        maskEnabled: true; maskSource: shape; maskThresholdMin: .5; maskSpreadAtMin: 1
    }
    Plate { anchors.fill: parent; radius: frost.radius; plain: true; color: frost.behind ? Theme.glass : Theme.panel }
}
