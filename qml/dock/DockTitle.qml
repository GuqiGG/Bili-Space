import QtQuick
import BiliSpace

// 指着坞里的视频时，旁边的标题
Rectangle {
    id: title
    property real s: 1
    property alias text: words.text
    width: Math.min(280 * s, words.implicitWidth + 24 * s); height: 34 * s
    radius: 10 * s
    color: Theme.dark ? "#f428282e" : "#f8ffffff"
    Shade { z: -1; corner: 12 * title.s; blur: 13 * title.s; offset: Qt.vector2d(0, 4 * title.s); color: "#60000000" }
    Label { id: words; x: 12 * title.s; width: parent.width - 24 * title.s; height: parent.height; px: 13 * title.s; bold: true; lines: 1; elide: Text.ElideRight; color: Theme.dark ? "#f2f2f6" : "#1c1c20" }
}
