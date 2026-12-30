pragma Singleton
import QtQuick
import BiliSpace.Core

// 正在听的音频：放哪一首、排着哪些。界面在 panels/TuneBar，换页也不停
QtObject {
    id: tunes
    property var list: []
    property int at: 0
    readonly property var song: list[at] ?? null
    property bool playing: false
    // 这一首的地址，每次都要重新要
    property string address
    property string wrong
    property int turn: 0
    function time(s) { const v = Math.max(0, Math.floor(s || 0)); return Math.floor(v / 60) + ":" + String(v % 60).padStart(2, "0") }
    function play(songs, index) { list = songs; at = index; playing = true; ask() }
    function ask() {
        const now = ++turn
        address = ""; wrong = ""
        if (song) Account.get("/audio/music-service-c/web/url", { sid: song.sid, privilege: 2, quality: 2 }, (data, error) => { if (now !== turn) return; const to = data?.cdns?.[0]; if (error || !to) wrong = error || "这首放不了"; else address = String(to).replace(/^http:/, App.testing ? "http:" : "https:") })
    }
    function step(by) { if (!list.length) return; at = (at + by + list.length) % list.length; playing = true; ask() }
    // 从网址点进来的一首
    function open(sid) { Account.get("/audio/music-service-c/web/song/info", { sid: sid }, (data, error) => { if (!error && data?.id) play([{ sid: String(data.id), title: data.title ?? "", cover: data.cover ?? "", author: data.author || data.uname || "", length: data.duration ?? 0 }], 0) }) }
    function shut() { turn++; list = []; at = 0; playing = false; address = ""; wrong = "" }
}
