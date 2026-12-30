import QtQuick
import BiliSpace
import BiliSpace.Core

// 网上的图，见 src/paint/photo.h。这里只多管一件事：动图平时不动，鼠标放上去才动；alive 是在屏幕上就一直动
Photo {
    id: picture
    property bool alive: false
    readonly property real dpr: Screen.devicePixelRatio
    Loader {
        id: film
        anchors.fill: parent
        active: picture.moves && picture.ready && picture.width >= 60
        sourceComponent: Item {
            readonly property bool wanted: over.hovered || picture.alive && near
            readonly property bool on: wanted && art.status === AnimatedImage.Ready
            property bool near: false
            Binding { target: picture; property: "covered"; value: true; when: film.item?.on ?? false }
            function look() { const at = mapToItem(null, 0, 0); near = visible && at.y < Window.height && at.y + height > 0 }
            Timer { interval: 400; repeat: true; triggeredOnStart: true; running: picture.alive; onTriggered: parent.look() }
            HoverHandler { id: over }
            Film { id: art; visible: false; address: parent.wanted ? String(picture.source) : ""; playing: parent.on }
            ShaderEffect {
                anchors.fill: parent
                visible: parent.on
                readonly property var source: art
                readonly property real round_: picture.circle ? 1 : 0
                readonly property real power: picture.plain ? 2 : 2.8284271
                readonly property size size: Qt.size(width, height)
                readonly property vector4d radii: Qt.vector4d(picture.topLeft, picture.topRight, picture.bottomRight, picture.bottomLeft)
                readonly property real shape: height > 0 ? width / height : 1
                readonly property real ratio: art.implicitHeight > 0 ? art.implicitWidth / art.implicitHeight : shape
                readonly property size crop: ratio > shape ? Qt.size(shape / ratio / picture.zoom, 1 / picture.zoom) : Qt.size(1 / picture.zoom, ratio / shape / picture.zoom)
                fragmentShader: "qrc:/qt/qml/BiliSpace/shaders/picture.frag.qsb"
            }
            Item {
                visible: !parent.on && picture.width >= 90
                x: parent.width - width - 6; y: parent.height - 25; width: 34; height: 19
                Rectangle { anchors.fill: parent; radius: 4; color: "#99000000" }
                Label { anchors.centerIn: parent; text: "动图"; px: 11.5; color: "white" }
            }
        }
    }
}
