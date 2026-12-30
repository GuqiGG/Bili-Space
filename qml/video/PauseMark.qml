import QtQuick
import QtQuick.Shapes
import BiliSpace
import BiliSpace.Core

// 暂停时的小电视，和官方播放器是同一张图，从 B站图床上取（有缓存）。三角是镂空的，看得到后面的画面。
// 直接出现、直接消失，没有渐变和缩放。没网时用下面自己画的顶上
Item {
    id: mark
    property bool on: false
    signal clicked
    width: 64; height: 64
    visible: on
    Image {
        id: art
        anchors.fill: parent
        // 自动测试不上网
        source: App.testing ? "" : Account.picture("https://s1.hdslb.com/bfs/static/player/img/play.svg")
        sourceSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
        asynchronous: true
    }
    Item {
        anchors.fill: parent
        visible: art.status !== Image.Ready
        opacity: .8
        // 先拼成一整块再变透明，不然耳朵和机身重叠的地方会更亮
        layer.enabled: visible
        layer.smooth: true
        Shape {
            width: 80; height: 80
            scale: mark.width / 80
            transformOrigin: Item.TopLeft
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: "white"; strokeWidth: 6.6; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathSvg { path: "M26.6 11.3 33 20M53.6 11.3 47.2 20" } }
            ShapePath {
                strokeWidth: -1; fillColor: "white"; fillRule: ShapePath.OddEvenFill
                PathSvg { path: "M17.6 18Q40 16.6 62.4 18C68.6 18.6 72.6 22.6 73 28.4Q74.8 45 73 61.6C72.6 67.4 68.6 71 62.4 71.6Q40 73.4 17.6 71.6C11.4 71 7.4 67.4 7 61.6Q5.2 45 7 28.4C7.4 22.6 11.4 18.6 17.6 18ZM29.7 36.5Q29 45.3 29.7 54.6C30 58.2 33.200 59.4 36 57.900Q44 54 51.700 48.900C54.300 47 54.300 43.900 51.700 42.100Q44 37 36 33.100C33.200 31.700 30 32.900 29.700 36.500Z" }
            }
        }
    }
    Tap { onTapped: mark.clicked() }
}
