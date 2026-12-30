import QtQuick
import BiliSpace
import BiliSpace.Core

// 「下载」点开的菜单：选清晰度，有字幕的还能单独存字幕
PopCard {
    id: menu
    property string bvid
    property string cid
    property string aid
    property string heading
    // 番剧的那一集
    property string ep
    property int part: 1
    property real seconds: 0
    property var choices: []
    property var subtitles: []
    property string note
    property bool busy: false
    property int turn: 0
    signal say(string text)
    signal tasks
    width: 236
    height: Math.min(body.height + 12, 460)
    corner: 14
    small: .96
    originX: 30; originY: 0
    Keys.onEscapePressed: open = false

    function begin() {
        const now = ++turn
        choices = []; subtitles = []; note = ""; busy = true; open = true
        forceActiveFocus()
        Account.get(ep ? "/pgc/player/web/v2/playurl" : "/x/player/playurl", Object.assign({ bvid: bvid, cid: cid, qn: 127, fnver: 0, fnval: 4048, fourk: 1 }, ep ? { ep_id: ep, from_client: "BROWSER" } : {}), (data, error) => {
            if (now !== turn) return
            busy = false
            const film = ep ? data?.video_info : data, check = data?.play_check?.play_detail
            // 只下这个账号能完整看、没加密的
            if (ep && !error && (film?.is_drm || film?.is_preview === 1 || !film || check === "PLAY_NONE" || check === "PLAY_PREVIEW")) { note = film?.is_drm ? "这一集加了版权保护，不能下载" : "要能完整观看才能下载"; return }
            choices = error ? [] : Array.from(Downloads.choices(film, seconds))
            if (!choices.length) note = error || "没有能下载的清晰度"
        })
        // 字幕拿不到不影响下视频
        Account.get("/x/player/wbi/v2", { aid: aid, cid: cid }, (data, error) => {
            if (now !== turn || error || !data) return
            subtitles = Array.from(data.subtitle?.subtitles ?? []).filter(s => s.subtitle_url).map(s => ({ name: s.lan_doc, url: s.subtitle_url.startsWith("//") ? "https:" + s.subtitle_url : s.subtitle_url }))
            if (!subtitles.length && data.need_login_subtitle) note = note || "登录后可以下载字幕"
        })
    }
    function weigh(bytes) { return !(bytes > 0) ? "" : bytes >= 1073741824 ? "约 " + (bytes / 1073741824).toFixed(1) + " GB" : "约 " + Math.max(1, Math.round(bytes / 1048576)) + " MB" }
    function pick(id) {
        open = false
        const n = Downloads.add([{ bvid: bvid, cid: cid, p: part, title: heading, quality: id, ep: ep }])
        if (n) say("已加入下载任务"); else if (Downloads.folder) say("这个已经在下载任务里了")
    }
    // 秒 → 00:01:02,345
    function stamp(s) { const ms = Math.max(0, Math.round(s * 1000)), two = n => String(n).padStart(2, "0"); return two(Math.floor(ms / 3600000)) + ":" + two(Math.floor(ms / 60000) % 60) + ":" + two(Math.floor(ms / 1000) % 60) + "," + String(ms % 1000).padStart(3, "0") }
    function write(track, kind) {
        open = false
        const ask = new XMLHttpRequest
        ask.onreadystatechange = () => {
            if (ask.readyState !== XMLHttpRequest.DONE) return
            let lines = []
            try { lines = JSON.parse(ask.responseText).body ?? [] } catch (e) {}
            if (!lines.length) return say("这条字幕是空的")
            const text = kind === "srt" ? lines.map((l, i) => (i + 1) + "\n" + stamp(l.from) + " --> " + stamp(l.to) + "\n" + l.content + "\n").join("\n") : lines.map(l => l.content).join("\n")
            const name = Downloads.saveText(heading + " " + track.name + "." + kind, text)
            if (name) say("字幕存好了：" + name)
        }
        ask.open("GET", track.url)
        ask.send()
    }

    component Row_: Item {
        property string name
        property string side
        signal picked
        width: menu.width - 12; height: 36
        Plate { anchors.fill: parent; radius: 9; color: on.hovered ? Qt.alpha(Theme.ink, .08) : "transparent" }
        Label { x: 11; anchors.verticalCenter: parent.verticalCenter; raw: true; text: parent.name; px: 13 }
        Label { anchors { right: parent.right; rightMargin: 11; verticalCenter: parent.verticalCenter } text: parent.side; px: 11.5; color: Theme.muted }
        HoverHandler { id: on; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: parent.picked() }
    }
    component Head: Label { leftPadding: 11; topPadding: 6; bottomPadding: 4; px: 11.5; color: Theme.muted }
    Smooth {
        x: 6; y: 6
        width: menu.width - 12; height: menu.height - 12
        contentHeight: body.height
        Column {
            id: body
            width: parent.width
            Head { visible: menu.busy; text: "正在解析下载信息…" }
            Head { visible: menu.choices.length > 0; text: "选择下载清晰度" }
            Repeater {
                model: menu.choices
                Row_ { required property var modelData; objectName: "save-" + modelData.id; name: modelData.name; side: menu.weigh(modelData.size); onPicked: menu.pick(modelData.id) }
            }
            Head { visible: menu.subtitles.length > 0 || !!menu.note; text: menu.subtitles.length ? "字幕" : menu.note }
            Repeater {
                model: menu.subtitles
                Item {
                    id: track
                    required property var modelData
                    required property int index
                    width: menu.width - 12; height: 36
                    Label { x: 11; width: parent.width - 116; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: track.modelData.name; px: 13 }
                    Row {
                        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        spacing: 4
                        Repeater {
                            model: ["srt", "txt"]
                            Item {
                                id: form
                                required property string modelData
                                objectName: "sub-" + track.index + "-" + modelData
                                width: 44; height: 26
                                Plate { anchors.fill: parent; radius: 8; color: over.hovered ? Theme.accent : Theme.field }
                                Label { anchors.centerIn: parent; text: form.modelData.toUpperCase(); px: 11; bold: true; color: over.hovered ? "white" : Theme.ink }
                                HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                                Tap { onTapped: menu.write(track.modelData, form.modelData) }
                            }
                        }
                    }
                }
            }
            Rectangle { x: 11; width: parent.width - 22; height: 1; color: Theme.line }
            Row_ { objectName: "saveTasks"; name: "下载任务"; side: Downloads.items.filter(i => !["completed", "cancelled"].includes(i.state)).length || ""; onPicked: { menu.open = false; menu.tasks() } }
        }
    }
    function state() { return { save: true, open: open, busy: busy, note: note, choices: choices.map(c => ({ id: c.id, name: c.name, size: weigh(c.size) })), subtitles: subtitles.map(s => s.name) } }
}
