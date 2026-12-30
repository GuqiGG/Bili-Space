import QtQuick
import BiliSpace

// 播放栏上的字幕牌子：白底，「字幕」两个字是镂空的。关着时斜着划掉
Image {
    id: mark
    property bool off: false
    property real size: 22
    readonly property real dots: Math.ceil(size * Screen.devicePixelRatio)
    width: size * 28 / 22; height: size
    sourceSize: Qt.size(dots * 28 / 22, dots)
    source: "data:image/svg+xml;utf8," + encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 28 22'><mask id='m' maskUnits='userSpaceOnUse' x='0' y='0' width='28' height='22'><rect width='28' height='22' fill='white'/>"
        + "<text x='14' y='14.9' text-anchor='middle' font-family='" + Theme.font + "' font-size='10.6' font-weight='700' fill='black'>\u5b57\u5e55</text>"
        + (off ? "<path d='M6.2 2.2L22.8 18.8' stroke='black' stroke-width='4.6' stroke-linecap='round'/>" : "")
        + "</mask><rect x='2' y='3.5' width='24' height='15' rx='2.2' fill='white' mask='url(#m)'/>"
        + (off ? "<path d='M5.4 2.9L21.6 19.1' stroke='white' stroke-width='1.9' stroke-linecap='round'/>" : "") + "</svg>")
}
