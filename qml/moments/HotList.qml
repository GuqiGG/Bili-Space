import QtQuick
import BiliSpace
import BiliSpace.Core

// 单列的时候右边有：社区中心的图和热搜
Item {
    id: hot
    property var desk
    property var words: []
    property var banner: null
    property real stick: 0
    height: (banner ? 151 : 0) + list.height
    function load() {
        Account.get("/x/web-interface/wbi/search/square", { limit: 10, platform: "web" }, (data, error) => { if (!error) words = Array.from(data?.trending?.list ?? []) })
        Account.get("/x/dynamic/feed/dyn/banner", { platform: "web", position: "web动态" }, (data, error) => { const b = data?.banners?.[0]; if (!error && b?.img_url) banner = b })
    }
    Item {
        visible: !!hot.banner
        width: parent.width; height: 143
        Picture { anchors.fill: parent; radius: 6; plain: true; address: hot.banner?.img_url ?? "" }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: hot.desk.web(hot.banner.link.startsWith("//") ? "https:" + hot.banner.link : hot.banner.link) }
    }
    Item {
        id: list
        visible: hot.words.length > 0
        y: Math.max(hot.banner ? 151 : 0, hot.stick)
        width: parent.width; height: 58 + hot.words.length * 41
        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#161618" : "#fafafa" }
        Label { x: 16; y: 16; height: 22; text: "bilibili热搜"; px: 17; bold: true; color: Theme.text1 }
        Repeater {
            model: hot.words
            Item {
                id: row
                required property var modelData
                required property int index
                objectName: "hot-" + index
                x: 4; y: 41.6 + index * 41; width: list.width - 8; height: 41
                Rectangle { anchors.fill: parent; radius: 6; antialiasing: true; color: Theme.dark ? "#202023" : "#f1f2f3"; visible: on.hovered }
                Label { x: 12; width: 22; height: 41; horizontalAlignment: Text.AlignHCenter; text: row.index + 1; px: 16; bold: true; color: ["#fdad13", "#8aace1", "#dfa777"][row.index] ?? (Theme.dark ? "#4a4a52" : "#9499a0") }
                Label { id: word; x: 46; width: Math.min(implicitWidth, parent.width - 46 - (mark.visible ? 30 : 12)); height: 41; elide: Text.ElideRight; text: row.modelData.show_name ?? row.modelData.keyword ?? ""; px: 15; color: Theme.text1 }
                Picture { id: mark; visible: !!row.modelData.icon; x: word.x + word.width + 4; y: 13.5; width: 14; height: 14; plain: true; address: row.modelData.icon ?? "" }
                HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: hot.desk.search(row.modelData.keyword) }
            }
        }
    }
}
