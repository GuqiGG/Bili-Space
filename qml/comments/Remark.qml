import QtQuick

// 一条评论或回复的数据。界面改的是这里的属性，不动接口给的原文
QtObject {
    property var raw
    // 属于哪个评论区
    property var owner: null
    readonly property string id: raw.rpid_str
    readonly property string mid: String(raw.mid_str || raw.mid)
    readonly property bool pinned: top || raw.reply_control?.is_up_top === true
    property bool top: false
    property int likes: raw.like
    // 0 没表态，1 赞，2 踩
    property int mood: raw.action
    property bool spread: false
    // ---- 楼中楼
    property var kids: []
    property int total: raw.rcount
    property int page: 0
    property bool loading: false
    // ---- 在回复树里的位置：缩几级，左边要画哪些线
    property int depth: 0
    property var rails: []
    // 滚出去以后界面会拆掉，记住高度占位
    property real tallMain: 0
    property real tallSide: 0
}
