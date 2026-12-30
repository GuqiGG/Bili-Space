import QtQuick
import BiliSpace
import BiliSpace.Core

// 动态：左边选全部还是只看视频，中间一条一条，右边和主页一样
Item {
    id: tab
    property var desk
    readonly property string sub: desk.what.sub || "all"
    readonly property alias flow: list.flow
    readonly property alias wrong: list.wrong
    readonly property alias gate: list.gate
    height: Math.max(side.height, list.height, aside.visible ? aside.height : 0)
    function load() { list.load() }
    SideNav { id: side; stick: Math.min(tab.desk.stick, Math.max(0, tab.height - height)); items: [["全部", "all"], ["视频", "video"]]; at: tab.sub; onPicked: id => tab.desk.visit("dynamic", id === "all" ? {} : { sub: id }) }
    MomentList { id: list; x: 166; width: parent.width - 166 - (aside.visible ? tab.desk.asideW + 16 : 0); desk: tab.desk; booth: tab.desk.booth; host: tab.desk.mid; kind: tab.sub; view: tab.desk.scroller; base: tab.desk.partY; onSettled: tab.desk.settled() }
    SpaceAside { id: aside; visible: tab.desk.asideW > 0; x: parent.width - width; width: tab.desk.asideW; desk: tab.desk }
}
