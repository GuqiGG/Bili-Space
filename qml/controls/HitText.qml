import QtQuick
import BiliSpace

// 搜索结果里的标题：命中的字是粉红的。shown 里用 U+E000、U+E001 夹着命中的字，见 src/search.h
Label {
    property string shown
    readonly property bool hit: shown.indexOf("\ue000") >= 0
    format: hit ? Text.StyledText : Text.PlainText
    text: hit ? shown.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\u00a0/g, "&nbsp;").replace(/\ue000/g, '<font color="#f25d8e">').replace(/\ue001/g, "</font>") : shown
}
