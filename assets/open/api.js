// 插件看到的 api。host 是软件给的底层对象，插件自己拿不到它；来回都是 JSON 文字
(function (host, headText, version, id) {
    "use strict"
    const head = JSON.parse(headText)
    const events = {}, calls = new Map(), answers = new Map()
    let next = 0
    const keep = fn => { calls.set(++next, fn); return next }
    const text = value => value === undefined ? "null" : JSON.stringify(value)
    const run = (name, args) => { const back = JSON.parse(host.run(name, text(args ?? {}))); if (back.error) throw new Error(back.error); return back.data }
    const wait = send => new Promise((good, bad) => { const ticket = ++next; answers.set(ticket, [good, bad]); send(ticket) })
    const ask = (name, args) => wait(ticket => host.ask(name, text(args ?? {}), ticket))
    const need = (fn, what) => { if (typeof fn !== "function") throw new TypeError(what + " 要给一个函数") }
    const timer = (fn, ms, again) => { need(fn, "定时器"); const call = keep(fn), t = host.timer(Number(ms) || 0, again, call); return Object.assign(() => { host.stopTimer(t); calls.delete(call) }, { t: t, call: call }) }
    const timers = new Map()
    // 软件里能改的几步。插件写 api.wrap("home", (original, cards) => original(cards).filter(…))
    const steps = { home: "首页卡片列表", related: "视频页右边的推荐列表", comments: "评论列表", danmaku: "弹幕列表", open: "要打开的地址，回 null 就不打开", play: "要放的视频，回 null 就不放", search: "搜索的词，回 null 就不搜" }
    const wraps = {}
    const later = again => (fn, ms, ...rest) => { const off = timer(() => { if (!again) timers.delete(off.t); fn(...rest) }, ms, again); timers.set(off.t, off); return off.t }
    const clear = t => { const off = timers.get(t); if (off) off(); timers.delete(t) }
    const say = (...all) => host.log(all.map(one => typeof one === "string" ? one : one instanceof Error || one === undefined || typeof one === "function" ? String(one) : JSON.stringify(one)).join(" "))
    const put = (kind, what, fn) => { need(fn, kind); const call = keep(fn), made = host.put(kind, text(Object.assign({}, what, { call: call }))); return () => { host.drop(made); calls.delete(call) } }
    // 弹窗和面板里的按钮：函数换成编号，按下时再找回来
    const swap = (list, made) => (list ?? []).map(item => { const plain = Object.assign({}, item); if (typeof item.onClick === "function") { plain.call = keep(item.onClick); made.push(plain.call) } delete plain.onClick; return plain })
    const forget = made => { for (const call of made.splice(0)) calls.delete(call) }
    const shelf = () => { const raw = JSON.parse(host.readFile("storage.json")); try { return raw ? JSON.parse(raw) : {} } catch (e) { return {} } }

    const api = {
        id: id, manifest: head, version: version,
        // 旧版在顶栏和每个页面里各跑一份，这里只跑一份
        view: "native",
        log: say,
        toast: words => run("app.toast", { text: String(words) }),
        open: where => run("app.open", typeof where === "string" ? { url: where } : where),
        navigate: url => run("app.open", { url: url }),
        search: (words, tab) => run("app.search", { text: words, tab: tab }),
        go: page => run("app.go", { page: page }),
        state: () => run("app.state"),
        page: () => run("app.state").page,
        route: () => run("app.state").url,
        theme: colors => host.theme(text(colors ?? {})),
        prefs: () => run("prefs.get"),
        setPrefs: patch => run("prefs.set", patch),
        on(name, fn) { need(fn, "api.on"); if (!events[name]) events[name] = new Set(); events[name].add(fn); return () => events[name].delete(fn) },
        send(name, data) { fire("message", text({ name: name, data: data ?? null, view: "native" })) },
        // 这个引擎没有 async / await。写成 api.flow(function* () { const x = yield api.biliApi(…) })，效果一样
        flow: work => new Promise((good, bad) => {
            const line = work()
            const step = (how, value) => { let now; try { now = line[how](value) } catch (e) { return bad(e) } if (now.done) good(now.value); else Promise.resolve(now.value).then(v => step("next", v), e => step("throw", e)) }
            step("next")
        }),
        steps: steps,
        wrap(name, fn) {
            need(fn, "api.wrap")
            if (!steps[name]) throw new Error("没有「" + name + "」这一步，能改的有：" + Object.keys(steps).join(" "))
            if (!wraps[name]) wraps[name] = []
            wraps[name].push(fn)
            host.wrap(name, true)
            return () => { wraps[name] = wraps[name].filter(f => f !== fn); if (!wraps[name].length) host.wrap(name, false) }
        },
        unwrap(name) { delete wraps[name]; host.wrap(name, false) },
        after: (ms, fn) => timer(fn, ms, false),
        every: (ms, fn) => timer(fn, ms, true),
        hotkey: (keys, fn) => put("hotkey", { keys: keys }, fn),
        biliApi: (path, query) => ask("bili.get", { path: path, query: query ?? {} }),
        http: (url, options) => { const how = Object.assign({}, options); return wait(ticket => host.http(url, text(how), ticket)) },
        settings: {
            define: list => host.define(text(list)),
            get: key => JSON.parse(host.settings())[key],
            set: (key, value) => host.setSetting(key, text(value)),
            all: () => JSON.parse(host.settings())
        },
        storage: {
            get: key => shelf()[key],
            set(key, value) { const all = shelf(); all[key] = value; return host.writeFile("storage.json", JSON.stringify(all)) },
            remove(key) { const all = shelf(); delete all[key]; return host.writeFile("storage.json", JSON.stringify(all)) }
        },
        files: { read: name => JSON.parse(host.readFile(name)), write: (name, words) => host.writeFile(name, String(words)), remove: name => host.removeFile(name), list: () => JSON.parse(host.files()) },
        window: {
            minimize: () => run("window.minimize"), maximize: () => run("window.maximize"), fullscreen: on => run("window.fullscreen", { on: on }), pip: on => run("window.pip", { on: on }),
            close: () => run("window.close"), back: () => run("app.back"), forward: () => run("app.forward")
        },
        player: {
            state: () => run("player.state"), play: () => run("player.play"), pause: () => run("player.pause"), toggle: () => run("player.toggle"), next: () => run("player.next"), previous: () => run("player.previous"),
            seek: to => run("player.seek", { to: to }), skip: by => run("player.seek", { by: by }), rate: value => run("player.rate", { value: value }), volume: value => run("player.volume", { value: value }),
            mute: on => run("player.mute", { on: on }), danmaku: on => run("player.danmaku", { on: on }), quality: q => run("player.quality", { id: q })
        },
        video: { info: () => run("video.info"), danmaku: () => run("video.danmaku"), subtitles: () => ask("video.subtitles") },
        ui: {
            // 直接往界面里加 QML 组件，要 @grant interface。组件里能用 window，说话用 Plugins.send(插件的 id, 名字, 数据)
            qml(source) { if (!host.component(String(source))) throw new Error("插件要先在开头写 // @grant interface") },
            button: what => put("button", { text: what.text, title: what.title, icon: what.icon }, what.onClick),
            dialog(what) { const made = []; host.dialog(text({ title: what.title, text: what.text, lines: what.lines, buttons: swap((what.buttons ?? []).slice(0, 4), made) })) },
            panel(what) {
                const made = [], show = more => { Object.assign(what, more); forget(made); host.panel(text({ title: what.title, width: what.width, items: swap(what.items ?? (what.text ? [{ type: "text", text: what.text }] : []), made), close: what.onClose ? (made.push(keep(what.onClose)), made[made.length - 1]) : 0 })) }
                show({})
                return { set: more => show(typeof more === "string" ? { items: [{ type: "text", text: more }] } : Array.isArray(more) ? { items: more } : more), close: () => { host.closePanel(); forget(made) } }
            }
        }
    }
    // 旧版里只有网页才有的东西，说清楚，不让人对着「不是函数」发愣
    for (const name of ["css", "shellCss", "shell", "watch", "client", "getVideo", "listen"]) api[name] = () => { throw new Error("重制版没有网页，用不了 api." + name) }
    api.ui.root = api.shell

    function fire(name, dataText) {
        const data = JSON.parse(dataText)
        if (name === "answer") {
            const waiting = answers.get(data.id)
            answers.delete(data.id)
            if (waiting) data.error ? waiting[1](new Error(data.error)) : waiting[0](data.data)
            return
        }
        if (name === "call") { const fn = calls.get(data.id); if (fn && data.keep === false) calls.delete(data.id); if (fn) watched(fn(data.value)); return }
        // 一个出错，后面的照样叫到
        let wrong = null
        for (const fn of Array.from(events[name] ?? [])) try { watched(fn(data)) } catch (e) { wrong = wrong ?? e }
        if (wrong) throw wrong
    }
    function through(name, valueText) {
        let step = value => value
        for (const fn of wraps[name] ?? []) { const inner = step; step = value => fn(inner, value) }
        return text(step(JSON.parse(valueText)))
    }
    // 异步函数里的错误也要记下来
    function watched(result) { if (result && typeof result.then === "function") result.then(undefined, e => say("出错：" + e)) }
    return { api: api, fire: fire, through: through, setTimeout: later(false), setInterval: later(true), clear: clear, console: { log: say, info: say, warn: say, error: say } }
})
