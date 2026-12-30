import QtQuick
import BiliSpace
import BiliSpace.Core

// 视频笔记：左边一页是我自己的，另一页是别人公开的。自己的只存在 B站自己的账号里，不公开发布
Item {
    id: panel
    property var page
    // 点在面板里不算点到输入框外面
    readonly property bool nest: true
    property bool open: false
    // 0 我的 1 公开的
    property int at: 0
    property string aid: ""
    property string noteId: ""
    property string kept: ""
    property bool busy: false
    property bool loaded: false
    property string trouble: ""
    // 里面有图片、时间标签这些，只有文字的框一改就没了，所以只给看
    property bool rich: false
    property var others: []
    property bool more: false
    property int next: 1
    property bool asked: false
    readonly property bool dirty: !rich && words.text !== kept
    signal read(string cv)
    signal say(string text)
    signal login
    width: 380
    visible: opacity > 0
    opacity: open ? 1 : 0
    transform: Translate { x: panel.open || Theme.still ? 0 : 40; Behavior on x { NumberAnimation { duration: 320; easing: Curves.ease } } }
    Behavior on opacity { NumberAnimation { duration: Theme.still ? 0 : 200 } }

    function toggle(aid_) { if (open) return close_(); show(aid_) }
    function show(aid_) {
        if (aid_ !== aid) { aid = aid_; noteId = kept = trouble = ""; words.text = ""; loaded = rich = asked = more = false; others = []; next = 1 }
        open = true
        pick(Account.signedIn ? at : 1)
    }
    // 没存的先存，换视频、关面板都不会丢
    function close_() { if (dirty && loaded) save(); open = false }
    function pick(to) {
        if (to === 0 && !Account.signedIn) return login()
        at = to
        if (to === 0 && !loaded) load()
        if (to === 1 && !asked) list()
    }
    // 存下来的是一段段的：文字，或者图片、时间标签
    function unpack(content) { try { return Array.from(JSON.parse(content || "[]")) } catch (e) { return [] } }
    function load() {
        const mine = aid
        busy = true; trouble = ""
        Account.get("/x/note/list/archive", { oid: aid, oid_type: 0 }, (data, error) => {
            if (mine !== aid) return
            if (error) { busy = false; trouble = error; return }
            const id = Array.from(data?.noteIds ?? [])[0]
            if (!id) { busy = false; loaded = true; return }
            noteId = String(id)
            Account.get("/x/note/info", { oid: aid, oid_type: 0, note_id: noteId }, (info, wrong) => {
                if (mine !== aid) return
                busy = false
                if (wrong) { trouble = wrong; return }
                const parts = unpack(info?.content)
                rich = parts.some(p => typeof p.insert !== "string")
                words.text = kept = parts.map(p => typeof p.insert === "string" ? p.insert : p.insert?.tag ? "▶ " + (p.insert.tag.title ?? "") : "[图片]").join("").replace(/\n$/, "")
                loaded = true
            })
        })
    }
    function save() {
        if (busy || !loaded || rich) return
        const text = words.text, mine = aid
        if (!text.trim() && !noteId) return say("先写点什么")
        busy = true
        const form = { oid: aid, oid_type: 0, title: (page?.heading ?? "").slice(0, 40), summary: text.trim().slice(0, 100), content: JSON.stringify([{ insert: text + "\n" }]), tags: "", cls: 1, cont_len: text.length, from: "save", hash: String(Date.now()), platform: "web" }
        if (noteId) form.note_id = noteId
        Account.post("/x/note/add", form, (data, error) => {
            busy = false
            if (error) return say(error)
            if (mine === aid) { kept = text; if (data?.note_id) noteId = String(data.note_id) }
            say("笔记已保存")
        })
    }
    function list() {
        const mine = aid
        asked = busy = true; trouble = ""
        Account.get("/x/note/publish/list/archive", { oid: aid, oid_type: 0, pn: next, ps: 10 }, (data, error) => {
            if (mine !== aid) return
            busy = false
            if (error) { trouble = error; asked = false; return }
            const got = Array.from(data?.list ?? []).map(n => ({ cv: String(n.cvid), title: n.title ?? "", brief: n.summary ?? "", by: n.author?.name ?? "", face: n.author?.face ?? "", when: n.pubtime ?? "" }))
            others = others.concat(got)
            next++
            more = others.length < (data?.page?.total ?? 0) && got.length > 0
        })
    }
    function stamp() { const t = Math.floor(page?.view.position ?? 0), two = n => String(n).padStart(2, "0"); return (t >= 3600 ? Math.floor(t / 3600) + ":" : "") + two(Math.floor(t / 60) % 60) + ":" + two(t % 60) }
    function state() { return { note: true, open: open, at: at, id: noteId, text: words.text, rich: rich, loaded: loaded, busy: busy, dirty: dirty, others: others.map(n => n.title), trouble: trouble } }

    Shade { corner: 24; blur: 48; offset: Qt.vector2d(0, 18); color: "#55000000" }
    Plate { anchors.fill: parent; radius: 24; color: Theme.bg }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }
    Row {
        x: 22; y: 20; spacing: 20
        Repeater {
            model: ["我的笔记", "公开笔记"]
            Label { id: tab; required property int index; required property string modelData; objectName: "noteTab-" + index; height: 24; text: modelData; bold: true; px: 15; color: panel.at === index ? Theme.ink : Theme.muted; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: panel.pick(tab.index) } }
        }
    }
    Bounce { objectName: "noteClose"; x: parent.width - 44; y: 16; width: 30; height: 30; grow: 1.03; tip: "关闭"; onClicked: panel.close_(); Icon { anchors.centerIn: parent; size: 16; name: "close"; color: parent.hovered ? Theme.accent : Theme.muted } }
    Label { anchors.horizontalCenter: parent.horizontalCenter; y: 84; visible: !!text; width: parent.width - 44; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: panel.trouble || (panel.busy && (panel.at ? !panel.others.length : !panel.loaded) ? "正在加载…" : panel.at && panel.asked && !panel.others.length ? "还没有人公开笔记" : ""); px: 12.5; color: Theme.muted }
    // ---- 我的
    Item {
        visible: panel.at === 0 && panel.loaded
        anchors { fill: parent; topMargin: 58; leftMargin: 20; rightMargin: 20; bottomMargin: 18 }
        Plate { width: parent.width; height: parent.height - 48; radius: 16; color: Theme.field }
        Flickable {
            id: sheet_
            x: 14; y: 12; width: parent.width - 28; height: parent.height - 48 - 24
            contentHeight: words.height; clip: true; boundsBehavior: Flickable.StopAtBounds
            function keep(r) { if (contentY >= r.y) contentY = r.y; else if (contentY + height <= r.y + r.height) contentY = r.y + r.height - height }
            TextEdit {
                id: words
                objectName: "noteWords"
                width: sheet_.width; height: Math.max(sheet_.height, contentHeight)
                readOnly: panel.rich
                wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; selectByMouse: true
                color: Theme.ink; selectionColor: Qt.alpha(Theme.accent, .45); selectedTextColor: Theme.ink
                font { family: Theme.font; pixelSize: 14 }
                onCursorRectangleChanged: sheet_.keep(cursorRectangle)
                Label { visible: !words.text && !words.activeFocus; text: "边看边记，只有你自己能看到"; px: 14; color: Theme.muted }
            }
        }
        Link { objectName: "noteStamp"; visible: !panel.rich; anchors { left: parent.left; bottom: parent.bottom; bottomMargin: 8 } text: "插入现在的时间"; onClicked: { words.insert(words.cursorPosition, panel.stamp() + " "); words.forceActiveFocus() } }
        Link { visible: panel.rich; anchors { left: parent.left; bottom: parent.bottom; bottomMargin: 8 } text: "里面有图片或时间标签，去网页改"; onClicked: App.openUrl("https://www.bilibili.com/video/av" + panel.aid) }
        PillButton { objectName: "noteSave"; visible: !panel.rich; anchors { right: parent.right; bottom: parent.bottom } primary: true; enabled: panel.dirty && !panel.busy; text: panel.busy ? "正在保存…" : panel.dirty ? "保存" : "已保存"; onClicked: panel.save() }
    }
    // ---- 公开的
    Smooth {
        visible: panel.at === 1
        anchors { fill: parent; topMargin: 58; bottomMargin: 16 }
        contentHeight: notes.height + 12
        Column {
            id: notes
            x: 20; width: parent.width - 40; spacing: 10
            Repeater {
                model: panel.others
                Item {
                    id: one
                    required property var modelData
                    required property int index
                    objectName: "note-" + index
                    width: notes.width; height: brief.y + brief.height + 12
                    Plate { anchors.fill: parent; radius: 14; color: hot.hovered ? Theme.edge : Theme.field }
                    Picture { x: 12; y: 12; width: 22; height: 22; circle: true; address: Account.thumb(one.modelData.face, 44, 44) }
                    Label { raw: true; x: 42; y: 12; width: parent.width - 150; height: 22; elide: Text.ElideRight; text: one.modelData.by; px: 12; color: Theme.muted }
                    Label { anchors { right: parent.right; rightMargin: 12 } y: 12; height: 22; text: one.modelData.when.slice(0, 10); px: 11; color: Theme.muted }
                    Label { id: head_; raw: true; x: 12; y: 42; width: parent.width - 24; wrapMode: Text.Wrap; lines: 2; elide: Text.ElideRight; text: one.modelData.title; px: 14; bold: true; line: 20; color: Theme.ink }
                    Label { id: brief; raw: true; x: 12; y: head_.y + head_.height + 4; width: parent.width - 24; wrapMode: Text.Wrap; lines: 3; elide: Text.ElideRight; text: one.modelData.brief; px: 12.5; line: 19; color: Theme.muted }
                    HoverHandler { id: hot; cursorShape: Qt.PointingHandCursor }
                    Tap { onTapped: panel.read(one.modelData.cv) }
                }
            }
            Link { visible: panel.more; anchors.horizontalCenter: parent.horizontalCenter; text: panel.busy ? "正在加载…" : "加载更多"; onClicked: if (!panel.busy) panel.list() }
        }
    }
}
