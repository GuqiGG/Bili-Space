import QtQuick
import BiliSpace
import BiliSpace.Core

// 封面上放一小段正片：第几集、从几秒到几秒都是 B站给的。放不了就安静地留着封面
Item {
    id: teaser
    // { ep, from, to }
    property var clip: null
    property bool on: false
    property bool loud: false
    property real corner: 0
    property real topLeft: corner
    property real topRight: corner
    property real bottomLeft: corner
    property real bottomRight: corner
    readonly property bool playing: want && view.ready && !view.ended
    readonly property bool want: on && !!clip?.ep && (App.testing || Qt.application.state === Qt.ApplicationActive)
    property int turn: 0
    signal done
    signal failed
    onWantChanged: wake()
    property var desk
    property string noted
    function note(ep) { if (!desk || ep === noted) return; desk.teasing = Array.from(desk.teasing).filter(e => e !== noted).concat(ep ? [ep] : []); noted = ep }
    onPlayingChanged: note(playing ? clip.ep : "")
    Component.onDestruction: note("")
    onClipChanged: if (want) wake()
    Component.onCompleted: if (want) wake()
    function wake() {
        const now = ++turn
        view.close()
        if (!want) return
        const one = clip
        Account.get("/pgc/player/web/v2/playurl", { ep_id: one.ep, qn: 64, fnval: 4048, fnver: 0, fourk: 0, from_client: "BROWSER" }, (data, error) => {
            if (!teaser || now !== teaser.turn) return
            const video = data?.video_info, dash = video?.dash
            if (error || !video || video.is_drm || data.play_check?.play_detail === "PLAY_NONE") return teaser.failed()
            const url = v => v.baseUrl || v.base_url, can = view.codecs(), kind = c => /^av01/.test(c) ? "av1" : /^(hev1|hvc1|dvh)/.test(c) ? "hevc" : "avc"
            let picture = "", sound = ""
            if (dash) {
                const films = Array.from(dash.video ?? []).filter(v => v.id <= 64 && can.includes(kind(v.codecs))).sort((a, b) => b.id - a.id)
                if (films.length) picture = url(films[0])
                sound = dash.audio?.length ? url(Array.from(dash.audio).sort((a, b) => a.bandwidth - b.bandwidth)[0]) : ""
            } else picture = video.durl?.[0]?.url ?? ""
            if (!picture) return teaser.failed()
            view.paused = false
            view.open(picture, sound, one.from)
        })
    }
    VideoView {
        id: view
        width: parent.width; height: parent.height
        muted: !teaser.loud
        layered: true
        onEndedChanged: if (ended && teaser.want) teaser.done()
        onPositionChanged: if (teaser.want && ready && teaser.clip.to > teaser.clip.from && position >= teaser.clip.to) { paused = true; teaser.done() }
        onFailed: teaser.failed()
    }
    // 四个角跟着封面
    ShaderEffectSource { id: sheet; sourceItem: view; hideSource: true; live: teaser.playing; visible: false; width: view.width; height: view.height }
    ShaderEffect {
        anchors.fill: parent
        opacity: teaser.playing ? 1 : 0; visible: opacity > 0
        Behavior on opacity { enabled: !Theme.still; NumberAnimation { duration: 300 } }
        readonly property var source: sheet
        readonly property real round_: 0
        readonly property real power: 2
        readonly property size size: Qt.size(width, height)
        readonly property vector4d radii: Qt.vector4d(teaser.topLeft, teaser.topRight, teaser.bottomRight, teaser.bottomLeft)
        readonly property size crop: Qt.size(1, 1)
        fragmentShader: "qrc:/qt/qml/BiliSpace/shaders/picture.frag.qsb"
    }
}
