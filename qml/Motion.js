.pragma library
// CSS 关键帧动画的算法：给时间，算出当前的位移、缩放、旋转、透明度和模糊

function bezier(p, x) {
    if (!p || x <= 0 || x >= 1) return Math.max(0, Math.min(1, x))
    const at = (a, b, t) => ((1 - 3 * b + 3 * a) * t + (3 * b - 6 * a)) * t * t + 3 * a * t
    let lo = 0, hi = 1, t = x
    for (let i = 0; i < 24; i++) {
        const v = at(p[0], p[2], t)
        if (Math.abs(v - x) < 1e-5) break
        if (v < x) lo = t; else hi = t
        t = (lo + hi) / 2
    }
    return at(p[1], p[3], t)
}

const REST = { x: 0, y: 0, r: 0, sx: 1, sy: 1, o: 1, b: 0 }

// frames: [{at, x, y, r, sx, sy, o, b, ease}]，缺的值按前后补
function frame(frames, t) {
    if (t <= 0) return Object.assign({}, REST, frames[0])
    let i = 0
    while (i < frames.length - 2 && frames[i + 1].at <= t) i++
    const a = frames[i], b = frames[i + 1], k = bezier(a.ease, Math.min(1, (t - a.at) / (b.at - a.at))), out = {}
    for (const key in REST) {
        const from = a[key] === undefined ? REST[key] : a[key], to = b[key] === undefined ? REST[key] : b[key]
        out[key] = from + (to - from) * k
    }
    return out
}

function swallow(dx, dy) {
    const wind = dx < 0 ? 6 : -6
    return { ms: 300, frames: [
        { at: 0, ease: [.3, 0, .5, 1] },
        { at: .28, x: wind, sx: 1.06, sy: .94, ease: [.6, 0, .9, .5] },
        { at: .72, x: dx * .55, y: dy * .55, sx: 1.45, sy: .72, o: .9, b: 1 },
        { at: 1, x: dx, y: dy, sx: .25, sy: .45, o: 0, b: 4 }] }
}

// 收起分区时，偶尔有一个字卡住：绷着、弹反方向、在外面晃两下，再冲回来
function stuck(dx, dy) {
    const s = dx <= 0 ? 1 : -1, out = s * 150
    return { ms: 2300, frames: [
        { at: 0 }, { at: .08 }, { at: .12, x: -s * 2, r: -s * 4 }, { at: .16, x: s * 2, r: s * 3 }, { at: .2, x: -s * 3, r: -s * 5 }, { at: .24, x: s, r: s * 2 },
        { at: .28, x: -s * 4, r: -s * 6, ease: [.3, 0, .7, 1] },
        { at: .46, x: dx * .14, y: dy * .14, sx: 1.75, sy: .62, ease: [.15, 0, .2, 1] },
        { at: .52, x: out * .35, y: -2, r: -s * 14, sx: .86, sy: 1.18, ease: [.1, .7, .3, 1] },
        { at: .64, x: out, y: -6, r: -s * 26, sx: .9, sy: .9, ease: [.42, 0, .58, 1] },
        { at: .72, x: out * .96, y: -2, r: -s * 18, sx: .92, sy: .92, ease: [.42, 0, .58, 1] },
        { at: .78, x: out, y: -5, r: -s * 22, sx: .9, sy: .9, ease: [.3, 1.6, .6, 1] },
        { at: .83, x: out * .97, y: -3, r: s * 10, sx: 1.12, sy: .9, ease: [.6, 0, .9, .4] },
        { at: .93, x: (out + dx) / 2, y: dy / 2, sx: 1.7, sy: .68, o: .85, b: 1.5 },
        { at: 1, x: dx, y: dy, sx: .25, sy: .45, o: 0, b: 4 }] }
}
