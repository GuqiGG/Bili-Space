import QtQuick
import BiliSpace
import BiliSpace.Core

// 动态的内容：话题、文字、图片、视频、专栏、直播、投票、预约、转发的原动态
Column {
    id: body
    property var raw
    property var desk
    property var host: null
    property bool tiled: false
    property var memo: ({})
    // 转发里面的那条，没有自己的头像栏
    property bool inner: false
    readonly property color link: "#00699d"
    readonly property var dyn: raw?.modules?.module_dynamic ?? {}
    readonly property var major: dyn.major ?? null
    readonly property string kind: major?.type ?? ""
    readonly property var opus: kind === "MAJOR_TYPE_OPUS" ? major.opus : null
    readonly property var pictures: opus?.pics ? opus.pics.map(p => ({ url: p.url, w: p.width, h: p.height })) : kind === "MAJOR_TYPE_DRAW" ? (major.draw?.items ?? []).map(p => ({ url: p.src, w: p.width, h: p.height })) : []
    readonly property var nodes: opus?.summary?.rich_text_nodes ?? dyn.desc?.rich_text_nodes ?? []
    readonly property string page: "https://t.bilibili.com/" + (raw?.id_str ?? "")
    // 统一成一张卡片：封面、标题、说明、两个数字、角标、时长、打开什么
    readonly property var card: {
        const m = major
        switch (kind) {
        case "MAJOR_TYPE_ARCHIVE": return make(m.archive, { bvid: m.archive.bvid, aid: m.archive.aid, film: true })
        case "MAJOR_TYPE_UGC_SEASON": return make(m.ugc_season, { bvid: m.ugc_season.bvid, aid: m.ugc_season.aid, film: true })
        case "MAJOR_TYPE_PGC": return make(m.pgc, { url: m.pgc.jump_url })
        case "MAJOR_TYPE_ARTICLE": return make({ cover: m.article.covers?.[0], title: m.article.title, desc: m.article.desc, stat: null, badge: { text: "专栏" } }, { url: m.article.jump_url, label: m.article.label })
        case "MAJOR_TYPE_COMMON": return make({ cover: m.common.cover, title: m.common.title, desc: m.common.desc, badge: m.common.badge }, { url: m.common.jump_url, small: true })
        case "MAJOR_TYPE_MUSIC": return make({ cover: m.music.cover, title: m.music.title, desc: m.music.label, badge: { text: "音频" } }, { url: m.music.jump_url, small: true })
        case "MAJOR_TYPE_COURSES": return make({ cover: m.courses.cover, title: m.courses.title, desc: m.courses.sub_title, badge: m.courses.badge }, { url: m.courses.jump_url })
        case "MAJOR_TYPE_LIVE": return make({ cover: m.live.cover, title: m.live.title, desc: m.live.desc_first, badge: m.live.badge }, { url: m.live.jump_url })
        case "MAJOR_TYPE_LIVE_RCMD": { let play = null; try { play = JSON.parse(m.live_rcmd.content).live_play_info } catch (e) {} return play ? make({ cover: play.cover, title: play.title, desc: play.area_name, badge: { text: play.live_status === 1 ? "直播中" : "直播已结束" } }, { url: "https://live.bilibili.com/" + play.room_id }) : null }
        }
        return null
    }
    function make(from, more) { return Object.assign({ cover: from.cover ?? "", title: Words.plain(from.title ?? ""), desc: from.desc ?? "", length: from.duration_text ?? "", badge: from.badge?.text === "投稿视频" ? "" : from.badge?.text ?? "", play: from.stat?.play ?? "", danmaku: from.stat?.danmaku ?? "" }, more) }
    function go(url) { if (url) desk.web(url.startsWith("//") ? "https:" + url : url) }
    function open(to) { if (to.bvid) desk.play({ bvid: to.bvid, aid: to.aid, title: to.title ?? "", cover: to.cover ?? "" }); else go(to.url) }
    function html(list, grow) {
        const safe = t => String(t ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\n/g, "<br>")
        const link = (href, t) => "<a href=\"" + safe(href).replace(/"/g, "&quot;") + "\" style=\"color:#00699d;text-decoration:none\">" + safe(t) + "</a>"
        return list.map(n => {
            switch (n.type) {
            case "RICH_TEXT_NODE_TYPE_EMOJI": { const size = n.emoji?.size === 2 ? 48 : 20; return n.emoji?.icon_url ? "<img src=\"" + safe(Account.picture(n.emoji.icon_url)) + "\" width=\"" + grow(size) + "\" height=\"" + grow(size) + "\" align=\"middle\">" : safe(n.text) }
            case "RICH_TEXT_NODE_TYPE_AT": return link("mid:" + n.rid, n.text)
            case "RICH_TEXT_NODE_TYPE_BV": case "RICH_TEXT_NODE_TYPE_AV": return link("bv:" + n.rid, n.text)
            case "RICH_TEXT_NODE_TYPE_VOTE": return link("vote:" + n.rid, n.text)
            case "RICH_TEXT_NODE_TYPE_TOPIC": case "RICH_TEXT_NODE_TYPE_WEB": case "RICH_TEXT_NODE_TYPE_LOTTERY": case "RICH_TEXT_NODE_TYPE_GOODS": case "RICH_TEXT_NODE_TYPE_CV": return link(n.jump_url ? n.jump_url.startsWith("//") ? "https:" + n.jump_url : n.jump_url : body.page, n.text)
            }
            return safe(n.text)
        }).join("")
    }
    function follow(href) { if (href.startsWith("mid:")) desk.space(href.slice(4)); else if (href.startsWith("bv:")) desk.play({ bvid: href.slice(3), title: "" }); else if (href.startsWith("vote:")) desk.vote(href.slice(5), host); else desk.web(href) }
    spacing: inner ? 8 : 12
    // ---- 话题
    Item {
        visible: !!body.dyn.topic?.name
        width: parent.width; height: 24
        Icon { y: 4; size: 16; name: "topic"; color: body.link }
        Label { x: 20; height: 24; width: Math.min(implicitWidth, parent.width - 20); elide: Text.ElideRight; raw: true; text: body.dyn.topic?.name ?? ""; px: 15; color: subject.hovered ? "#00aeec" : body.link; HoverHandler { id: subject; cursorShape: Qt.PointingHandCursor } Tap { onTapped: body.go(body.dyn.topic.jump_url) } }
    }
    Label { visible: !!body.opus?.title; height: implicitHeight - (body.nodes.length ? 8 : 0); width: parent.width; wrapMode: Text.Wrap; lines: body.tiled ? 1 : 2; elide: Text.ElideRight; raw: true; text: body.opus?.title ?? ""; px: body.tiled ? 15 : 17; line: 25; bold: true; color: Theme.text1; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: body.go(body.opus.jump_url) } }
    // 太长的先收起来；B站自己截断过的给「全文」
    Item {
        id: words
        property bool open: body.memo.open === true && !body.inner
        readonly property int most: body.tiled && !body.opus ? 4 : 6
        readonly property bool tall: text.rows > most + 1
        readonly property bool cut: body.opus?.summary?.has_more === true
        readonly property real full: text.implicitHeight
        visible: body.nodes.length > 0
        width: parent.width; height: (tall && !open ? most * 25 : full) + (tall || cut ? 25 : 0)
        Item { width: parent.width; height: words.tall && !words.open ? words.most * 25 : words.full; clip: true; RichLabel { id: text; width: parent.width; px: 15; line: 25; loose: body.nodes.some(n => n.emoji?.size === 2); html: body.html(body.nodes, v => text.grow(v)); onLink: href => body.follow(href) } }
        Label { objectName: "momentMore"; visible: words.tall || words.cut; y: parent.height - 25; height: 25; text: words.cut && (words.open || !words.tall) ? "全文" : words.open ? "收起" : "展开"; px: 15; color: body.link; HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { onTapped: if (words.cut && (words.open || !words.tall)) body.go(body.opus.jump_url); else { words.open = !words.open; if (!body.inner) body.memo.open = words.open } } }
    }
    // ---- 图片：一张时按原来的长宽，多张排成格子
    Item {
        id: album
        readonly property int total: body.pictures.length
        // 卡片里只放两行，再多写个加几
        readonly property int count: Math.min(body.tiled ? 6 : 9, total)
        readonly property bool single: total === 1
        readonly property int columns: total === 2 || total === 4 ? 2 : 3
        readonly property real shape: single ? body.pictures[0].w / Math.max(1, body.pictures[0].h) : 1
        readonly property bool long_: single && shape < .45
        readonly property real ratio: Math.max(.5, Math.min(3, shape))
        // 单张最高 280、最宽 400
        readonly property real tall: single ? Math.min(280, Math.min(400, width) / ratio) : 0
        readonly property real cell: single ? tall * ratio : Math.min(132, (width - (columns - 1) * 4) / columns)
        visible: total > 0
        width: parent.width; height: single ? tall : Math.ceil(count / columns) * (cell + 4) - 4
        Repeater {
            model: album.count
            Item {
                id: photo
                required property int index
                objectName: "photo-" + index
                x: index % album.columns * (album.cell + 4); y: Math.floor(index / album.columns) * (album.cell + 4)
                width: album.cell; height: album.single ? album.tall : album.cell
                Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.bone }
                Picture { anchors.fill: parent; radius: 6; plain: true; address: body.pictures[photo.index]?.url ?? "" }
                Item { visible: album.long_; x: parent.width - 38; y: parent.height - 25; width: 32; height: 19; Rectangle { anchors.fill: parent; radius: 2; color: "#80000000" } Label { anchors.centerIn: parent; text: "长图"; px: 12; color: "white" } }
                Item { visible: photo.index === album.count - 1 && album.total > album.count; anchors.fill: parent; Plate { anchors.fill: parent; radius: 6; plain: true; color: "#80000000" } Label { anchors.centerIn: parent; text: "+" + (album.total - album.count); px: 24; bold: true; color: "white" } }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Tap { onTapped: body.desk.look(body.pictures.map(p => p.url), photo.index) }
            }
        }
    }
    // ---- 视频、番剧、专栏这些。动态页的卡片里，视频是上图下字
    Item {
        id: film
        visible: !!body.card
        readonly property bool small: body.card?.small === true
        readonly property bool stack: body.tiled && body.card?.film === true
        readonly property bool dense: body.tiled && !stack
        readonly property real coverW: stack ? width : small ? 78 : dense ? Math.min(200, width * .48) : Math.min(236, width * .45)
        readonly property real coverH: stack ? width * 9 / 16 : small ? 78 : dense ? 112 : 132
        objectName: "momentFilm"
        width: parent.width; height: coverH + (stack ? 58.6 : 0)
        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.page; borderWidth: .8; borderColor: Theme.dark ? "#303034" : "#e3e5e7" }
        Picture { width: film.coverW; height: film.coverH; plain: true; topLeft: 6; topRight: film.stack ? 6 : 0; bottomLeft: film.stack ? 0 : 6; address: body.card?.cover ?? "" }
        Rectangle { visible: !!body.card?.length; y: film.coverH - 46; width: film.coverW; height: 46; bottomLeftRadius: film.stack ? 0 : 6; gradient: Gradient { GradientStop { position: 0; color: "#00000000" } GradientStop { position: 1; color: "#80000000" } } }
        Label { visible: !!body.card?.length; x: film.coverW - 8 - implicitWidth; y: film.coverH - 29; height: 18; text: body.card?.length ?? ""; px: 13; color: "white" }
        Item { visible: !!body.card?.badge && !film.small; x: film.coverW - width - 6; y: 6; width: tag.implicitWidth + 8; height: 19; Rectangle { anchors.fill: parent; radius: 2; color: "#ff6699" } Label { id: tag; anchors.centerIn: parent; raw: true; text: body.card?.badge ?? ""; px: 12; color: "white" } }
        Item {
            x: film.stack ? 4 : film.coverW + (film.dense ? 12 : 16); y: film.stack ? film.coverH : 0
            width: parent.width - x - (film.stack ? 4 : film.dense ? 12 : 16); height: parent.height - y
            Label { id: named; y: film.stack ? 10.8 : film.dense ? 10 : 12; width: parent.width; wrapMode: Text.Wrap; lines: film.small || film.stack ? 1 : 2; elide: Text.ElideRight; raw: true; text: body.card?.title ?? ""; px: 15; line: film.dense && !film.small ? 25 : 21; color: over.hovered ? "#00aeec" : Theme.text1 }
            Label { visible: !film.stack && (!film.dense || film.small || named.height < 30); y: named.y + named.height + (film.dense ? 2 : 6); width: parent.width; wrapMode: Text.Wrap; lines: film.small || film.dense ? 1 : 2; elide: Text.ElideRight; text: (body.card?.desc ?? "").replace(/\n+/g, " "); px: 13; line: 18; color: Theme.text3 }
            Row { visible: !!body.card?.play || !!body.card?.label; y: film.stack ? 37.6 : parent.height - (film.dense ? 27 : 29); spacing: 4; Glyph { visible: !!body.card?.play; name: "viewsRow"; size: 16; color: Theme.text3; y: 1 } Label { height: 18; width: Math.max(implicitWidth, 64); text: body.card?.play || body.card?.label || ""; px: 13; color: Theme.text3 } Glyph { visible: !!body.card?.danmaku; name: "danmakuRow"; size: 16; color: Theme.text3; y: 1 } Label { height: 18; text: body.card?.danmaku ?? ""; px: 13; color: Theme.text3 } }
        }
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        Tap { onTapped: body.open(body.card) }
        // 稍后再看：和首页一样，鼠标放上去才出来
        Loader {
            x: film.coverW - (item?.width ?? 0) - 8; y: body.card?.badge ? 32 : 8
            active: over.hovered && !!body.card?.aid && !film.small
            sourceComponent: Item {
                objectName: "momentLater"
                readonly property bool on: body.desk.laters?.[String(body.card?.aid)] === true
                width: warm.hovered && film.coverW >= 180 ? words_.implicitWidth + 32 : 28; height: 28
                Plate { anchors.fill: parent; radius: 6; plain: true; color: "#cc212121" }
                Glyph { x: 3; y: 3; name: parent.on ? "check" : "watchNext"; size: 22 }
                Label { id: words_; visible: parent.width > 28; x: 29; anchors.verticalCenter: parent.verticalCenter; text: parent.on ? "已添加稍后再看" : "添加至稍后再看"; color: "white"; px: 14 }
                HoverHandler { id: warm; cursorShape: Qt.PointingHandCursor }
                Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: body.desk.keep(body.card.aid) }
            }
        }
    }
    // ---- 源动态没了，或者要充电才能看
    Item {
        visible: body.kind === "MAJOR_TYPE_NONE" || body.kind === "MAJOR_TYPE_BLOCKED"
        readonly property var why: body.major?.blocked
        width: parent.width; height: 48
        Plate { anchors.fill: parent; radius: 6; plain: true; color: Theme.bone }
        Label { x: 16; width: parent.width - 32; height: 48; elide: Text.ElideRight; text: body.major?.none?.tips || (parent.why?.hint_message ?? "").replace(/\n+/g, " ") || "这条动态看不了"; px: 14; color: Theme.text3 }
        HoverHandler { enabled: !!parent.why; cursorShape: Qt.PointingHandCursor }
        Tap { enabled: !!parent.why; onTapped: body.go(parent.why.button?.jump_url || body.page) }
    }
    // ---- 转发的原动态
    Item {
        id: quoted
        readonly property var orig: !body.inner ? body.raw?.orig ?? null : null
        readonly property var who: orig?.modules?.module_author ?? {}
        readonly property bool lost: orig?.modules?.module_dynamic?.major?.type === "MAJOR_TYPE_NONE"
        readonly property bool followed: body.host?.bonds[String(who.mid)] ?? who.following !== false
        visible: !!orig
        width: parent.width; height: visible ? (lost ? 0 : 20 + 20 + 8) + (nest.item?.height ?? 0) + (lost ? 0 : 20) : 0
        Plate { visible: !quoted.lost; anchors.fill: parent; radius: 6; plain: true; color: Theme.dark ? "#202023" : "#f1f1f3" }
        Item {
            visible: !quoted.lost
            x: 20; y: 20; width: parent.width - 40; height: 20
            Picture { width: 20; height: 20; circle: true; address: quoted.who.face ?? "" }
            Label { id: quotedName; x: 24; y: -2.5; height: 25; width: Math.min(implicitWidth, parent.width - 24 - 60); elide: Text.ElideRight; text: (quoted.who.name ?? "") + (quoted.who.pub_action ? " " + quoted.who.pub_action : ""); px: 15; color: back.hovered ? "#00aeec" : Theme.text2 }
            HoverHandler { id: back; cursorShape: Qt.PointingHandCursor }
            Tap { onTapped: body.desk.space(String(quoted.who.mid)) }
            Row { objectName: "quotedFollow"; visible: !quoted.followed && String(quoted.who.mid) !== String(Account.me.mid ?? ""); anchors.right: parent.right; y: 1; Icon { y: 1; size: 16; name: "plus"; color: "#00aeec" } Label { height: 18; text: "关注"; px: 13; bold: true; color: "#00aeec" } HoverHandler { cursorShape: Qt.PointingHandCursor } Tap { gesturePolicy: Tap.ReleaseWithinBounds; onTapped: body.desk.follow(String(quoted.who.mid), false) } }
        }
        Loader { id: nest; x: quoted.lost ? 0 : 20; y: quoted.lost ? 0 : 48; width: parent.width - x * 2; active: !!quoted.orig; Component.onCompleted: setSource("MomentBody.qml", { raw: Qt.binding(() => quoted.orig), desk: body.desk, inner: true, tiled: Qt.binding(() => body.tiled), host: Qt.binding(() => body.host) }) }
    }
    // ---- 直播预约、投票这类附加卡片
    Item {
        id: extra
        readonly property var add: body.dyn.additional ?? null
        readonly property bool vote: add?.type === "ADDITIONAL_TYPE_VOTE"
        readonly property bool reserve: add?.type === "ADDITIONAL_TYPE_RESERVE"
        // 1 没预约，2 预约了
        property int state_: body.memo["reserve" + (add?.reserve?.rid ?? "")] ?? add?.reserve?.button?.status ?? 1
        property string words_
        readonly property var info: {
            const a = add
            if (!a) return null
            switch (a.type) {
            case "ADDITIONAL_TYPE_RESERVE": { const b = a.reserve.button ?? {}, jump = b.type === 1; return { title: a.reserve.title, line: [a.reserve.desc1?.text, words_ || a.reserve.desc2?.text].filter(t => t).join("   "), go: jump ? b.jump_style?.text || "观看" : state_ === 2 ? b.check?.text || "已预约" : b.uncheck?.text || "预约", off: !jump && (b.uncheck?.disable === 1 || state_ === 2), dead: !jump && b.uncheck?.disable === 1, url: jump ? b.jump_url || a.reserve.jump_url : "" } }
            case "ADDITIONAL_TYPE_UGC": return { title: a.ugc.title, line: a.ugc.desc_second, go: "观看", url: a.ugc.jump_url }
            case "ADDITIONAL_TYPE_COMMON": return { title: a.common.title, line: [a.common.desc1, a.common.desc2].filter(t => t).join("  "), go: a.common.button?.jump_style?.text || a.common.button?.uncheck?.text || "查看", url: a.common.jump_url }
            case "ADDITIONAL_TYPE_VOTE": return { title: a.vote.desc, line: body.desk.amount(a.vote.join_num) + "人参与", go: a.vote.button?.uncheck?.text || "参与" }
            case "ADDITIONAL_TYPE_GOODS": { const g = a.goods.items?.[0]; return g ? { title: g.name, line: g.price ? "￥" + g.price : a.goods.head_text ?? "", go: "去看看", url: g.jump_url || a.goods.jump_url } : null }
            }
            return null
        }
        function press() {
            if (vote) return body.desk.vote(add.vote.vote_id, body.host)
            if (!reserve || info.url) return body.go(info.url || body.page)
            if (info.dead || !body.desk.able()) return
            const was = state_, r = add.reserve
            Account.postJson("/x/dynamic/feed/reserve/click", { reserve_id: r.rid, cur_btn_status: was, dynamic_id_str: body.raw?.id_str ?? "", reserve_total: r.reserve_total ?? 0, spmid: "" }, (data, error) => {
                if (!extra) return
                if (error) return body.desk.say(error)
                state_ = body.memo["reserve" + r.rid] = data?.final_btn_status ?? (was === 2 ? 1 : 2)
                if (data?.desc_update) words_ = data.desc_update
                body.desk.say(data?.toast || (state_ === 2 ? "预约成功" : "取消预约成功"))
            })
        }
        visible: !!info
        width: parent.width; height: 80
        Plate { anchors.fill: parent; radius: 6; plain: true; color: extra.vote ? Theme.dark ? "#cc29292e" : "#f6f7f8" : body.inner || body.tiled ? Theme.page : Theme.dark ? "#b329292e" : "#f6f7f8" }
        Item { visible: extra.vote; x: 8; y: 8; width: 62; height: 64; Plate { anchors.fill: parent; radius: 4; plain: true; color: Theme.page } Icon { anchors.centerIn: parent; size: 28; name: "bars"; color: Theme.text3 } }
        Label { x: extra.vote ? 82 : 16; y: 19; width: parent.width - x - 104; height: 20; elide: Text.ElideRight; raw: true; text: extra.info?.title ?? ""; px: 14; color: Theme.text1 }
        Label { x: extra.vote ? 82 : 16; y: 43; width: parent.width - x - 104; height: 17; elide: Text.ElideRight; text: extra.info?.line ?? ""; px: 12; color: Theme.text3 }
        Item {
            objectName: extra.vote ? "momentVote" : "momentExtra"
            x: parent.width - 88; y: 25; width: 72; height: 30
            Plate { anchors.fill: parent; radius: 6; plain: true; color: extra.info?.off ? Theme.dark ? "#333338" : "#e3e5e7" : press_.hovered ? "#40c5f1" : "#00aeec" }
            Row { anchors.centerIn: parent; spacing: 2; Icon { visible: extra.reserve && !extra.info?.off && !extra.info?.url; size: 16; name: "bell"; color: "white"; anchors.verticalCenter: parent.verticalCenter } Label { text: extra.info?.go ?? ""; px: 13; color: extra.info?.off ? Theme.text3 : "white" } }
            HoverHandler { id: press_; cursorShape: extra.info?.dead ? Qt.ArrowCursor : Qt.PointingHandCursor }
            Tap { onTapped: extra.press() }
        }
    }
}
