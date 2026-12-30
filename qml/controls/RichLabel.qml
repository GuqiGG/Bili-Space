import QtQuick
import BiliSpace

// 一段能选中、能点链接、夹着表情的文字。和 Label 一样按 8 倍排版再缩小。html 里的尺寸都要用 grow() 放大
Item {
    id: rich
    property string html
    property real px: 15
    property real line: 24
    // 第一行往右缩多少，给前面的名字留地方
    property real indent: 0
    property color color: Theme.text1
    // 里面有大表情：有它的那一行要撑高，不能写死行高
    property bool loose: false
    readonly property int rows: Math.max(1, Math.round(words.contentHeight / 8 / line))
    // 单行时文字有多宽
    readonly property real inked: words.contentWidth / 8
    readonly property alias picked: words.selectedText
    signal link(string href)
    function grow(v) { return Math.round(v * 8) }
    implicitHeight: loose ? words.contentHeight / 8 : rows * line
    TextEdit {
        id: words
        // 网页把行高平分在字的上下，Qt 按 4:1 分，挪一下
        y: rich.loose ? 0 : rich.px * -.11
        width: rich.width * 8
        scale: .125
        transformOrigin: Item.TopLeft
        textFormat: TextEdit.RichText
        wrapMode: TextEdit.Wrap
        readOnly: true
        selectByMouse: true
        activeFocusOnPress: true
        color: rich.color
        selectionColor: Qt.alpha(Theme.accent, .45)
        selectedTextColor: rich.color
        font.family: Theme.font
        font.pixelSize: Math.round(rich.px * 8)
        text: "<p style=\"margin:0;white-space:pre-wrap;line-height:" + rich.grow(rich.line) + "px;-qt-line-height-type:" + (rich.loose ? "minimum" : "fixed") + ";text-indent:" + rich.grow(rich.indent) + "px\">" + rich.html + "</p>"
        onLinkActivated: href => rich.link(href)
        HoverHandler { cursorShape: words.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor }
    }
}
