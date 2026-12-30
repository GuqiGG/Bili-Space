import QtQuick
import BiliSpace
import BiliSpace.Core

Item {
    id: cards
    property real z1: Theme.zoom
    implicitHeight: 140.6 * z1
    readonly property real one: (width - 52 * z1) / 3
    Repeater {
        model: [["light", "浅色"], ["dark", "深色"], ["system", "跟随系统"]]
        Item {
            id: card
            required property var modelData
            required property int index
            readonly property bool on: Prefs.theme === modelData[0]
            readonly property color paper: "#fafafa"
            readonly property color night: "#151517"
            x: 16 * cards.z1 + index * (cards.one + 10 * cards.z1)
            y: 14 * cards.z1
            width: cards.one
            height: 112.6 * cards.z1
            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData[1]
            Accessible.checked: on
            Keys.onSpacePressed: Prefs.theme = modelData[0]
            scale: tap.pressed ? .97 : 1
            Shade { corner: 15 * cards.z1; blur: Theme.liftBlur; offset: Qt.vector2d(0, 3); color: Theme.lift }
            Plate { anchors.fill: parent; radius: 15 * cards.z1; color: Theme.sheen(Theme.dark ? Theme.card : Theme.bg) }
            Plate {
                id: mini
                x: 8.8 * cards.z1; y: 8.8 * cards.z1
                width: parent.width - 17.6 * cards.z1
                height: 68 * cards.z1
                radius: 7.5 * cards.z1
                color: card.index > 0 ? card.night : card.paper
                // 跟随系统：左半边是浅色
                Plate { visible: card.index === 2; width: parent.width / 2; height: parent.height; topLeft: parent.radius; bottomLeft: parent.radius; color: card.paper }
                readonly property color ghost: Qt.rgba(146 / 255, 146 / 255, 158 / 255, .208)
                Plate { x: 9 * cards.z1; y: 9 * cards.z1; width: 27.3 * cards.z1; height: 50 * cards.z1; radius: 4.5 * cards.z1; color: mini.ghost }
                Plate { x: 43.3 * cards.z1; y: 9 * cards.z1; width: (mini.width - 52.3 * cards.z1) * .4; height: 6 * cards.z1; radius: 4.5 * cards.z1; color: mini.ghost }
                Plate { x: 43.3 * cards.z1; y: 22 * cards.z1; width: mini.width - 52.3 * cards.z1; height: 37 * cards.z1; radius: 4.5 * cards.z1; color: Qt.alpha(mini.ghost, .145) }
            }
            Label { x: 11.8 * cards.z1; y: 85.8 * cards.z1; text: card.modelData[1]; bold: card.on; color: card.on ? Theme.accent : Theme.ink; px: 12 * cards.z1 }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            Tap { id: tap; onTapped: Prefs.theme = card.modelData[0] }
        }
    }
}
