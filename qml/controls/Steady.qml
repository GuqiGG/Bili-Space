import QtQuick

// 拖窗口大小时先不变的数，比如一行几张
Item {
    property int fair
    property int value: 1
    function settle() { if (!Theme.holding) value = fair }
    onFairChanged: settle()
    Component.onCompleted: settle()
    Connections { target: Theme; function onHoldingChanged() { settle() } }
}
