import QtQuick
import BiliSpace
import BiliSpace.Core

// 隐私设置：哪些内容别人能看到。改了马上生效，和网页一样
Item {
    id: setting
    property var desk
    property var values: desk.setup.privacy ?? {}
    function load() { desk.settled() }
    // 名字、接口里的键；前面带 ! 的是反着记的。最后两个是放在哪
    readonly property var switches: [["公开我的收藏", "fav_video", 0, 0], ["公开我的追番追剧", "bangumi", 0, 50], ["公开最近投币的视频", "coins_video", 0, 100], ["公开最近点赞的视频", "likes_video", 0, 150], ["公开我的关注列表", "!disable_following", 0, 200], ["公开我的粉丝列表", "!disable_show_fans", 0, 250], ["公开我的追漫(仅APP)", "comic", 0, 360], ["公开拥有的粉丝装扮(仅APP)", "dress_up", 0, 410],
        ["公开我的生日、个人标签", "user_info", 380, 0], ["公开学校信息", "!disable_show_school", 380, 50], ["公开最近玩过的游戏", "played_game", 380, 100], ["公开佩戴的粉丝勋章", "!close_space_medal", 380, 150], ["勋章墙公开显示所有粉丝勋章(仅在上一选项公开时展现)", "!only_show_wearing", 380, 200]]
    height: 54 + 460 + 40
    function put(key, on) {
        const name = key.replace("!", ""), value = (on !== key.startsWith("!")) ? 1 : 0, was = values
        values = Object.assign({}, values, { [name]: value })
        Account.post("/x/space/privacy/modify", { field: name, value: value }, (data, error) => { if (!error) return; values = was; desk.say("设置模块公开性失败，" + error) })
    }
    Label { height: 34; text: "隐私设置"; px: 24; bold: true; color: Theme.text1 }
    Repeater {
        model: setting.switches
        Item {
            id: row
            required property var modelData
            readonly property string key: modelData[1].replace("!", "")
            readonly property bool on: (setting.values[key] === 1) !== modelData[1].startsWith("!")
            x: modelData[2]; y: 54 + modelData[3]; width: 320; height: 50
            Label { y: 14; width: 272; wrapMode: Text.Wrap; text: row.modelData[0]; px: 16; line: 22; color: Theme.text1 }
            Item {
                objectName: "privacy-" + row.key
                x: 288; y: 15; width: 32; height: 20
                Accessible.role: Accessible.CheckBox
                Accessible.name: row.modelData[0]
                Accessible.checked: row.on
                Rectangle { anchors.fill: parent; radius: 10; antialiasing: true; color: row.on ? "#00aeec" : "#e3e5e7"; Behavior on color { enabled: !Theme.still; ColorAnimation { duration: 300 } } }
                Rectangle { x: row.on ? 15 : 3; y: 3; width: 14; height: 14; radius: 7; antialiasing: true; color: "white"; Behavior on x { enabled: !Theme.still; NumberAnimation { duration: 300; easing.type: Easing.InOutQuad } } }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: setting.put(row.modelData[1], !row.on) }
            }
        }
    }
}
