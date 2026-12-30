import QtQuick
import BiliSpace
import BiliSpace.Core

// 正文里的一段：文字、图片、分割线、引用、列表、卡片、代码、小标题
Item {
    id: part
    property var para
    property var desk
    // 图片离得近了才去下载
    property bool close: true
    readonly property int kind: para.para_type ?? 0
    readonly property var pics: Array.from(para.pic?.pics ?? [])
    readonly property int align: para.align || para.format?.align || 0
    height: body.item?.height ?? 0
    Loader {
        id: body
        width: parent.width
        sourceComponent: part.kind === 2 && part.pics.length ? part.pics.length > 1 ? tiles : picture : part.kind === 3 ? rule : part.kind === 5 ? list : part.kind === 6 ? card : part.kind === 7 ? code : words
    }
    Component {
        id: words
        Item {
            readonly property var quote: part.para.blockquote
            readonly property var heading: part.para.heading
            readonly property bool framed: part.kind === 4 || !!quote
            readonly property int level: heading?.level ?? 0
            readonly property real px: level === 1 ? 22 : level === 2 ? 20 : level ? 18 : 17
            height: framed ? text.implicitHeight + 24 : text.implicitHeight + (level ? 8 : 0)
            Plate { visible: parent.framed; anchors.fill: parent; radius: 6; plain: true; color: Theme.bone }
            Rectangle { visible: parent.framed; width: 3; height: parent.height; radius: 1.5; color: Theme.dark ? "#5c5c66" : "#c9ccd0" }
            Rectangle { visible: parent.level > 0; y: 9; width: 4; height: parent.px; radius: 2; color: "#00aeec" }
            RichLabel {
                id: text
                x: parent.framed ? 18 : parent.level ? 14 : 0; y: parent.framed ? 12 : parent.level ? 4 : 0; width: parent.width - x - (parent.framed ? 18 : 0)
                px: parent.px; line: parent.level ? 32 : 29; color: parent.framed ? Theme.text2 : Theme.dark ? "#d4d4dc" : "#2f3238"
                loose: part.desk.bulky(nodes)
                readonly property var nodes: parent.heading?.nodes ?? part.para.text?.nodes ?? [].concat(...Array.from(parent.quote?.children ?? parent.quote?.paragraphs ?? []).map(p => Array.from(p.text?.nodes ?? [])))
                html: (part.align ? "<div align=\"" + (part.align === 1 ? "center" : "right") + "\">" : "") + part.desk.html(nodes, grow, parent.level > 0) + (part.align ? "</div>" : "")
                onLink: href => part.desk.follow(href)
            }
        }
    }
    Component {
        id: picture
        Item {
            readonly property var pic: part.pics[0]
            readonly property real k: Math.min(1, part.width / Math.max(1, pic.width || part.width))
            readonly property real w: (pic.width || part.width) * k
            height: Math.max(20, (pic.height || w * .6) * k) + (note.visible ? 30 : 0)
            Plate { x: (parent.width - parent.w) / 2; width: parent.w; height: parent.height - (note.visible ? 30 : 0); radius: 6; plain: true; color: Theme.bone }
            Picture { x: (parent.width - parent.w) / 2; width: parent.w; height: parent.height - (note.visible ? 30 : 0); radius: 6; plain: true; alive: true; address: part.close ? parent.pic.url : ""; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: part.desk.show(parent.parent.pic.url) } }
            Label { id: note; visible: !!parent.pic.comment; y: parent.height - 26; width: parent.width; height: 20; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: parent.pic.comment ?? ""; px: 13; color: Theme.text3 }
        }
    }
    Component {
        id: tiles
        Item {
            readonly property int n: part.pics.length === 2 || part.pics.length === 4 ? 2 : 3
            readonly property real cell: (part.width - 8 * (n - 1)) / n
            height: Math.ceil(part.pics.length / n) * (cell + 8) - 8
            Repeater {
                model: part.pics
                Picture { required property var modelData; required property int index; x: index % parent.n * (parent.cell + 8); y: Math.floor(index / parent.n) * (parent.cell + 8); width: parent.cell; height: parent.cell; radius: 6; plain: true; alive: true; address: part.close ? modelData.url : ""; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: part.desk.show(parent.modelData.url) } }
            }
        }
    }
    Component { id: rule; Item { height: 25; Picture { visible: !!part.para.line?.pic?.url; anchors.centerIn: parent; width: Math.min(parent.width, part.para.line?.pic?.width ?? 0); height: 20; plain: true; address: part.para.line?.pic?.url ?? "" } Rectangle { visible: !part.para.line?.pic?.url; y: 12; width: parent.width; height: 1; color: Theme.edge } } }
    Component {
        id: list
        Column {
            spacing: 4
            Repeater {
                model: Array.from(part.para.list?.items ?? [])
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property real lead: 24 + 20 * Math.max(0, (modelData.level ?? 1) - 1)
                    width: part.width; height: line.implicitHeight
                    Label { x: row.lead - 22; height: 29; text: part.para.list?.style === 1 ? (row.modelData.order || row.index + 1) + "." : "•"; px: 16; color: Theme.text2 }
                    RichLabel { id: line; x: row.lead; width: parent.width - x; px: 17; line: 29; color: Theme.dark ? "#d4d4dc" : "#2f3238"; html: part.desk.html(row.modelData.nodes ?? [], grow); onLink: href => part.desk.follow(href) }
                }
            }
        }
    }
    Component {
        id: card
        Item {
            readonly property var of: part.desk.linked(part.para.link_card?.card)
            height: of ? 92 : 0
            Plate { anchors.fill: parent; radius: 8; plain: true; color: over.hovered ? Theme.edge : Theme.bone; Behavior on color { enabled: !Theme.still; ColorAnimation { duration: 160 } } }
            Picture { visible: !!parent.of?.cover; x: 10; y: 10; width: parent.of?.square ? 72 : 128; height: 72; radius: 6; plain: true; alive: true; address: parent.of?.cover ?? "" }
            Label { x: parent.of?.cover ? (parent.of?.square ? 96 : 152) : 16; y: 18; width: parent.width - x - 16; height: 24; elide: Text.ElideRight; raw: true; text: parent.of?.title ?? ""; px: 16; bold: true; color: over.hovered ? "#00aeec" : Theme.text1 }
            Label { x: parent.of?.cover ? (parent.of?.square ? 96 : 152) : 16; y: 48; width: parent.width - x - 16; height: 20; elide: Text.ElideRight; text: parent.of?.sub ?? ""; px: 13; color: Theme.text3 }
            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: part.desk.follow(parent.of.url) }
        }
    }
    Component {
        id: code
        Item {
            height: lines.implicitHeight + 28
            Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#101012" : "#f4f5f7" }
            TextEdit { id: lines; x: 16; y: 14; width: parent.width - 32; readOnly: true; selectByMouse: true; wrapMode: TextEdit.WrapAnywhere; text: part.para.code?.content ?? ""; font.family: "Consolas"; font.pixelSize: 14; color: Theme.text1; selectionColor: Qt.alpha(Theme.accent, .45) }
        }
    }
}
