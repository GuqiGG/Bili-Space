pragma Singleton
import QtQuick
import BiliSpace.Core

// 颜色、曲线和缩放。数值都是从现在的客户端量出来的，不要凭感觉改。
QtObject {
    id: theme

    property real windowWidth: 1240
    property var systemScheme: Application.styleHints.colorScheme
    readonly property bool dark: Prefs.theme === "dark" || (Prefs.theme === "system" && systemScheme === Qt.Dark)
    readonly property bool still: App.reduceMotion
    // 正在拖窗口大小、缩放界面、进出全屏：这时候图片先不换尺寸，动画先不做，停下来再说
    property bool sizing: false
    // 按着窗口边拖的时候列数先不变，松手或者停一下再换，不然每换一次要重建一批卡片，会顿
    property bool holding: false
    readonly property bool bounce: Prefs.experimentalBounce && !still

    // 插件改的颜色
    readonly property var skin: Plugins.skin
    readonly property color accent: skin.accent ?? Prefs.accent
    readonly property color bg: skin.bg ?? (dark ? "#202023" : "#f8f8fa")
    readonly property color panel: skin.panel ?? (dark ? "#27272b" : "#ffffff")
    readonly property color ink: skin.ink ?? (dark ? "#f5f5f7" : "#25252a")
    readonly property color muted: skin.muted ?? (dark ? "#adadb7" : "#696973")
    readonly property color line: skin.line ?? (dark ? "#12ffffff" : "#12000000")
    readonly property color field: skin.field ?? (dark ? "#333338" : "#ededf1")
    readonly property color page: skin.page ?? (dark ? "#161618" : "#fafafa")
    // B站页面里用的几种颜色
    readonly property color text1: skin.text1 ?? (dark ? "#eeeef0" : "#202024")
    readonly property color text2: skin.text2 ?? (dark ? "#b0b0b8" : "#67676e")
    readonly property color text3: skin.text3 ?? (dark ? "#8a8a94" : "#9499a0")
    readonly property color bone: skin.bone ?? (dark ? "#29292e" : "#f1f2f3")
    readonly property color edge: skin.edge ?? (dark ? "#303034" : "#e3e5e7")
    readonly property color blue: skin.blue ?? (dark ? "#0087bd" : "#00aeec")
    readonly property color card: mix(panel, bg, .7)
    readonly property color cardLine: Qt.alpha(line, line.a * .6)

    // 小窗口里顶栏会大一点：1240 宽约 1.2 倍，2560 宽约 1.05 倍
    readonly property real ui: Math.round(Math.min(1.28, Math.max(1, 1 + .2 * Math.pow(1240 / Math.max(320, windowWidth), 2))) * 50) / 50
    readonly property real zoom: Prefs.settingsZoom / 100
    // 测试版磨砂：按钮、卡片、顶栏的底色带一点强调色
    readonly property bool frost: Prefs.experimentalFrost
    readonly property color glass: Qt.alpha(mix(accent, dark ? "#232328" : "#ffffff", .09), dark ? .76 : .78)
    readonly property color pad: frost ? glass : bg

    readonly property real boldGain: .02
    readonly property string font: Prefs.font && App.displayFont ? App.displayFont : "Microsoft YaHei UI"

    // C++ 写的文字、图标、图片要用到的几样
    readonly property list<Binding> told: [
        Binding { target: Look; property: "ink"; value: theme.ink },
        Binding { target: Look; property: "font"; value: theme.font },
        Binding { target: Look; property: "gain"; value: theme.boldGain },
        Binding { target: Look; property: "sizing"; value: theme.sizing },
        Binding { target: Look; property: "still"; value: theme.still }
    ]

    // 欠阻尼弹簧：step 从 0 冲过头再回到 1，kick 从 0 摆出去再回到 0（峰值 1）
    function springCurve(stiffness, damping) {
        const steps = 60, w = Math.sqrt(stiffness), z = Math.min(.95, damping / (2 * w)), wd = w * Math.sqrt(1 - z * z)
        const decay = t => Math.exp(-z * w * t)
        let end = .1
        while (end < 4 && decay(end) > .003) end += .02
        const step = [], kick = []
        let peak = 0
        for (let i = 0; i <= steps; i++) {
            const t = i / steps * end
            step.push(i === steps ? 1 : 1 - decay(t) * (Math.cos(wd * t) + z * w / wd * Math.sin(wd * t)))
            kick.push(decay(t) * Math.sin(wd * t))
            peak = Math.max(peak, Math.abs(kick[i]))
        }
        return { duration: Math.round(end * 1000), step: step, kick: kick.map((v, i) => i === steps ? 0 : v / (peak || 1)) }
    }
    function sample(points, at) {
        const x = Math.max(0, Math.min(1, at)) * (points.length - 1), i = Math.floor(x)
        return i >= points.length - 1 ? points[points.length - 1] : points[i] + (points[i + 1] - points[i]) * (x - i)
    }
    // 一个空格有多宽（字号为 1 时），标题前面给「直播中」留位置用
    property TextMetrics ruler: TextMetrics { font.family: theme.font; font.pixelSize: 100; font.weight: Font.DemiBold; text: "\u00a0" }
    readonly property real blank: Math.max(.1, ruler.advanceWidth / 100 - boldGain)
    // 输入框、下拉框、小卡片下面那层淡影
    readonly property color lift: dark ? "#33000000" : "#0c202027"
    readonly property real liftBlur: dark ? 10 : 12
    // 原版在很多底色上盖了一层约 1% 的白
    function sheen(c) { return mix("#ffffff", c, dark ? .012 : .016) }
    // CSS 的 color-mix(in srgb, a k, b)
    function mix(a, b, k) {
        a = Qt.color(a)
        b = Qt.color(b)
        const alpha = a.a * k + b.a * (1 - k)
        if (!alpha) return Qt.rgba(0, 0, 0, 0)
        return Qt.rgba((a.r * a.a * k + b.r * b.a * (1 - k)) / alpha, (a.g * a.a * k + b.g * b.a * (1 - k)) / alpha, (a.b * a.a * k + b.b * b.a * (1 - k)) / alpha, alpha)
    }
}
