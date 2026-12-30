import QtQuick
import BiliSpace
import BiliSpace.Core

// 字幕。tracks 是接口给的几种语言，选了哪种就去要那一份，跟着进度换句子
Item {
    id: captions
    property VideoView view
    property var tracks: []
    property string aid
    property string cid
    property string lan
    property var lines: []
    property real u: 1
    // 离底边多远，控制栏出来时要让开
    property real lift: 0
    property int turn: 0
    readonly property int at: {
        const now = (view?.position ?? 0) + .05
        let low = 0, high = lines.length - 1, found = -1
        while (low <= high) { const mid = (low + high) >> 1; if (lines[mid].from <= now) { found = mid; low = mid + 1 } else high = mid - 1 }
        return found >= 0 && now < lines[found].to ? found : -1
    }
    signal say(string text)
    // 接口的原样 → 列表。人工的排在机器生成的前面；上次开着的话自动选同一种语言
    function take(list) {
        tracks = Array.from(list ?? []).map(t => ({ lan: t.lan, name: t.lan_doc, url: t.subtitle_url || "", ai: t.type === 1 || String(t.lan).startsWith("ai-"), turned: t.ai_type > 0 })).sort((a, b) => a.ai - b.ai)
        if (Prefs.subtitleOn && tracks.length) pick((tracks.find(t => t.lan === Prefs.subtitleLan) ?? tracks.find(t => t.lan.replace("ai-", "").slice(0, 2) === Prefs.subtitleLan.replace("ai-", "").slice(0, 2)) ?? tracks[0]).lan, true)
    }
    function clear() { turn++; tracks = []; lines = []; lan = "" }
    function pick(want, quiet) {
        const now = ++turn
        lan = want; lines = []
        if (!quiet) { Prefs.subtitleOn = !!want; if (want) Prefs.subtitleLan = want }
        const one = tracks.find(t => t.lan === want)
        if (!one) return
        const fetch = url => {
            const ask = new XMLHttpRequest
            ask.onreadystatechange = () => {
                if (ask.readyState !== XMLHttpRequest.DONE || now !== captions.turn) return
                try { captions.lines = JSON.parse(ask.responseText).body.map(l => ({ from: l.from, to: l.to, text: l.content })).filter(l => l.text) } catch (e) { captions.lan = ""; captions.say("字幕加载失败") }
            }
            ask.open("GET", url.startsWith("//") ? "https:" + url : url.replace(/^http:(?!\/\/127)/, "https:"))
            ask.send()
        }
        if (one.url) return fetch(one.url)
        // 机器生成的字幕，地址要另外要一次
        Account.get("/x/player/v2/ai/subtitle/search/stat", { aid: aid, cid: cid }, (data, error) => { if (now !== captions.turn) return; if (data?.subtitle_url) fetch(data.subtitle_url); else { captions.lan = ""; captions.say("字幕加载失败") } })
    }
    function flip() { if (lan) pick(""); else if (tracks.length) pick((tracks.find(t => t.lan === Prefs.subtitleLan) ?? tracks[0]).lan) }
    readonly property var choices: tracks.length ? [["", "关闭字幕"]].concat(tracks.map(t => [t.lan, t.name])) : [["", "暂无字幕"]]

    anchors.fill: parent
    Rectangle {
        visible: captions.at >= 0
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Math.max(parent.height * .06, captions.lift + 8) }
        Behavior on anchors.bottomMargin { enabled: !Theme.still; NumberAnimation { duration: 200; easing: Curves.quick } }
        width: words.width + 20 + (seal.visible ? seal.width : 0); height: words.height + 8; radius: 4
        color: "#99000000"
        Label {
            id: words
            objectName: "caption"
            raw: true
            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
            width: Math.min(implicitWidth, captions.width * .86)
            wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter
            px: Math.max(14, Math.min(44, captions.height * .044)); line: px * 1.35
            text: captions.at >= 0 ? captions.lines[captions.at].text : ""; color: "white"; bold: true
        }
        // 机器听出来的字幕右上角有个小小的「AI」，机器翻译的是「译」
        Label {
            id: seal
            objectName: "captionSeal"
            raw: true
            readonly property var track: captions.tracks.find(t => t.lan === captions.lan)
            visible: track?.ai ?? false
            anchors { right: parent.right; rightMargin: 5; top: words.top; topMargin: words.px * .12 }
            px: Math.max(9, words.px * .4); line: px * 1.1; bold: true
            text: track?.turned ? "\u8bd1" : "AI"; color: "#80ffffff"
        }
    }
    // 设置里的「易访问的字幕入口」：一直露着，能用键盘选
    Rectangle {
        visible: Prefs.accessibleCc
        x: 12; y: 52
        width: 44 + chooser.width; height: 36; radius: 8; color: "#ed171719"
        Label { x: 10; height: 36; text: "CC"; px: 14; bold: true; color: "white" }
        Select { id: chooser; objectName: "ccSelect"; x: 38; y: 3; name: "字幕（CC）"; options: captions.choices; value: captions.lan; enabled: captions.tracks.length > 0; onPicked: v => captions.pick(v) }
    }
}
