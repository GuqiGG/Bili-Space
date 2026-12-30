#include "verify.h"

#include <QColor>
#include <QDir>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QSGSimpleTextureNode>

#include "account.h"
#include "framewindow.h"

// 我们自己那一页的地址。不会真的上网去找，由下面的 WebResourceRequested 直接给内容
static const QUrl here(QStringLiteral("https://bili-space.invalid/"));

static QByteArray page(const QVariantMap &captcha, const QColor &back) {
    const auto type = captcha["type"].toString();
    const auto gee = captcha["geetest"].toMap();
    const bool four = type == "geetest4";
    const auto local = Api::mirror.isEmpty() ? QString() : Api::mirror.toString(QUrl::StripTrailingSlash);
    const auto loader = !local.isEmpty() ? local + "/gt.js" : four ? QStringLiteral("https://static.geetest.com/v4/gt4.js") : QStringLiteral("https://static.geetest.com/static/tools/gt.js");
    const auto picture = (local.isEmpty() ? QStringLiteral("https://api.bilibili.com") : local) + "/x/recaptcha/img";
    const QJsonObject given{{"type", type}, {"gt", gee["gt"].toString()}, {"challenge", gee["challenge"].toString()}, {"token", captcha["token"].toString()}, {"loader", loader}, {"picture", picture}};
    // 「<」换掉，参数里就算有 </script> 也跑不出去
    const auto json = QJsonDocument(given).toJson(QJsonDocument::Compact).replace('<', "\\u003c");
    const bool dark = back.lightnessF() < .5;
    return QByteArray(R"(<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width"><style>
html,body{margin:0;height:100%;overflow:hidden;background:BACK;color:INK;font:13px "Microsoft YaHei UI",sans-serif}
.geetest_popup_ghost,.geetest_panel_ghost,.geetest_ghost{opacity:0!important}
form{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:14px;height:100%}
img{height:60px;border-radius:10px;cursor:pointer}input{width:180px;height:38px;border:0;border-radius:12px;padding:0 12px;background:#8883;color:inherit;font:inherit;outline:0;box-sizing:border-box}
button{width:180px;height:36px;border:0;border-radius:12px;background:#fb7299;color:#fff;font:inherit;cursor:pointer}</style></head><body><script>
const given=GIVEN, tell=(kind,more)=>chrome.webview.postMessage(Object.assign({kind},more));
const wrong=e=>tell('error',{text:String(e&&(e.msg||e.user_error)||'')});
function three(){initGeetest({gt:given.gt,challenge:given.challenge,offline:false,new_captcha:true,product:'bind',https:true,width:'100%',lang:'zh-cn'},c=>{
 c.onReady(()=>{c.verify();tell('ready')}).onSuccess(()=>{const v=c.getValidate();tell('passed',{proof:{validate:v.geetest_validate,seccode:v.geetest_seccode,challenge:v.geetest_challenge}})}).onClose(()=>tell('closed')).onError(wrong)})}
function four(){initGeetest4({captchaId:given.gt,product:'bind',language:'zho'},c=>{
 c.onReady(()=>{c.showCaptcha();tell('ready')}).onSuccess(()=>{const v=c.getValidate();tell('passed',{proof:{lot_number:v.lot_number,captcha_output:v.captcha_output,pass_token:v.pass_token,gen_time:v.gen_time}})}).onClose(()=>tell('closed')).onError(wrong)})}
function words(){const f=document.createElement('form'),i=new Image,t=document.createElement('input'),b=document.createElement('button');
 const again=()=>i.src=given.picture+'?_='+Math.random()+'&token='+encodeURIComponent(given.token);
 i.onclick=again;i.title='换一张';t.placeholder='输入图片中的内容';t.maxLength=5;b.textContent='确定';f.append(i,t,b);document.body.append(f);again();t.focus();
 f.onsubmit=e=>{e.preventDefault();if(t.value.trim())tell('passed',{proof:{captcha:t.value.trim()}})};tell('ready')}
if(given.type==='geetest'||given.type==='geetest4'){const s=document.createElement('script');s.src=given.loader;s.onload=()=>{try{given.type==='geetest'?three():four()}catch(e){wrong(e)}};s.onerror=()=>wrong();document.head.append(s)}
else words();
</script></body></html>)").replace("BACK", back.name().toLatin1()).replace("INK", dark ? "#f5f5f7" : "#25252a").replace("GIVEN", json);
}

static bool under(const QString &host, std::initializer_list<const char *> names) {
    for (const auto *name : names) if (host == QLatin1String(name) || host.endsWith('.' + QLatin1String(name))) return true;
    return false;
}

bool VerifyBox::allowed(const QUrl &url) const {
    if (m_way == Check) return url.host() == here.host();
    if (!Api::mirror.isEmpty()) return url.host() == Api::mirror.host() && url.port() == Api::mirror.port();
    if (url.scheme() != "https") return false;
    if (m_way == Phone) return url.host() == "passport.bilibili.com";
    if (m_way == Site) return under(url.host(), {"bilibili.com"});
    // Google 登录完会在各国的地址之间跳一圈
    static const QRegularExpression google(QStringLiteral("^accounts\\.google\\.(?:com|co)(?:\\.[a-z]{2})?$|^accounts\\.google\\.[a-z]{2}$"));
    return url.host() == "passport.bilibili.com" || under(url.host(), {"open.weixin.qq.com", "graph.qq.com", "ptlogin2.qq.com", "weibo.com", "weibo.cn", "login.sina.com.cn", "accounts.youtube.com", "facebook.com"}) || google.match(url.host()).hasMatch();
}

// 软件自己有的页面，和 Main.qml 里的 outside 对应
static bool native(const QUrl &url) {
    static const QRegularExpression own(R"(^https?://(?:(?:www|m)\.bilibili\.com/(?:video/|bangumi/(?:play|media)/|opus/\d|read/(?:mobile/)?cv\d)|space\.bilibili\.com/\d+/?(?:[?#]|$)|live\.bilibili\.com/\d+|(?:www\.)?bilibili\.com/?(?:[?#]|$)))");
    static const QRegularExpression local(R"(^/(?:video/|bangumi/play/|opus/\d))");
    return Api::mirror.isEmpty() ? own.match(url.toString()).hasMatch() : local.match(url.path()).hasMatch();
}

void VerifyBox::told(const QJsonObject &message) {
    const auto kind = message["kind"].toString();
    if (kind == "ready") return show();
    if (kind == "passed") {
        const auto proof = message["proof"].toObject().toVariantMap();
        stop();
        emit passed(proof);
    } else if (kind == "closed") {
        stop();
        emit cancelled();
    } else if (kind == "error") {
        const auto text = message["text"].toString();
        stop();
        emit failed(text.isEmpty() ? QStringLiteral("验证没加载出来，检查一下网络再试") : text);
    }
}

void VerifyBox::ask(const QVariantMap &captcha, const QColor &back) {
    m_way = Check;
    m_again = false;
    begin(here, page(captcha, back), back);
}

void VerifyBox::visit(const QString &address, const QColor &back) {
    m_way = Phone;
    m_again = false;
    QUrl url(address.startsWith("//") ? "https:" + address : address);
    if (!allowed(url)) return emit failed(QStringLiteral("跳转地址异常"));
    begin(url, {}, back);
}

void VerifyBox::third(const QString &kind, const QColor &back) {
    m_way = Third;
    m_kind = kind;
    m_again = m_pressed = false;
    begin(Api::mirror.isEmpty() ? QUrl(kind == "google" || kind == "facebook" ? "https://passport.bilibili.com/login?site=OVERSEAS" : "https://passport.bilibili.com/login") : Api::mirror.resolved(QUrl("/login")), {}, back);
}

void VerifyBox::browse(const QString &address, const QColor &back) {
    m_way = Site;
    m_again = false;
    m_first = true;
    QUrl url(address.startsWith("//") ? "https:" + address : address);
    if (url.scheme() == "http" && Api::mirror.isEmpty()) url.setScheme("https");
    // 测试时不碰真的网站
    if (!Api::mirror.isEmpty() && url.host() != Api::mirror.host()) url = Api::mirror.resolved(QUrl("/site/" + url.host() + url.path()));
    if (!allowed(url)) return emit failed(QStringLiteral("这个网址不能在软件里打开"));
    m_title.clear();
    m_at = url.toString(QUrl::FullyEncoded);
    m_canBack = false;
    m_loading = true;
    begin(url, {}, back);
    emit pageChanged();
}

// 有浮层打开时顶着的那张图
QSGNode *VerifyBox::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    if (m_still.isNull() || !window()) { delete old; return nullptr; }
    auto *node = static_cast<QSGSimpleTextureNode *>(old);
    if (!node) { node = new QSGSimpleTextureNode; node->setOwnsTexture(true); m_fresh = true; }
    if (std::exchange(m_fresh, false)) node->setTexture(window()->createTextureFromImage(m_still));
    node->setRect(boundingRect());
    return node;
}

static bool paints(const QQuickItem *item, const QRectF &area) {
    // 切窗口圆角的那层一直都在；插件长在界面上的组件也可能一直都在。不能因为它们就不给网页
    if (!item->isVisible() || item->opacity() < .02 || item->objectName() == "grafts" || item->inherits("CornerCut")) return false;
    const bool touches = item->mapRectToScene(item->boundingRect()).intersects(area);
    if (item->flags().testFlag(QQuickItem::ItemHasContents) && touches) return true;
    if (item->clip() && !touches) return false;
    for (const auto *child : item->childItems()) if (paints(child, area)) return true;
    return false;
}

bool VerifyBox::covered() const {
    // 顶栏的影子会落进来一点，不算
    const auto area = mapRectToScene(boundingRect().adjusted(4, 30, -4, -4));
    for (const QQuickItem *at = this; const auto *up = at->parentItem(); at = up) {
        const auto all = up->childItems();
        const auto mine = all.indexOf(const_cast<QQuickItem *>(at));
        for (qsizetype i = 0; i < all.size(); ++i)
            if (i != mine && (all[i]->z() > at->z() || (all[i]->z() == at->z() && i > mine)) && paints(all[i], area)) return true;
    }
    return false;
}

#ifdef Q_OS_WIN
#include <windows.h>
#include <shlwapi.h>
#include <wrl.h>

#include <WebView2.h>

using Microsoft::WRL::Callback;
using Microsoft::WRL::ComPtr;

struct VerifyBox::Web {
    HWND box = nullptr;
    HBRUSH brush = nullptr;
    QRect spot;
    qreal zoom = 0;
    bool out = false;
    QColor back;
    ComPtr<ICoreWebView2Environment> world;
    ComPtr<ICoreWebView2Controller> frame;
    ComPtr<ICoreWebView2> view;
    ~Web() {
        if (frame) frame->Close();
        if (box) DestroyWindow(box);
        if (brush) DeleteObject(brush);
    }
};

static QString take(LPWSTR text) {
    const auto copy = QString::fromWCharArray(text ? text : L"");
    CoTaskMemFree(text);
    return copy;
}
static int uses = 0;
static const wchar_t *wide(const QString &text) { return reinterpret_cast<const wchar_t *>(text.utf16()); }

VerifyBox::VerifyBox(QQuickItem *parent) : QQuickItem(parent) {
    setFlag(ItemHasContents);
    m_look.setInterval(600);
    connect(&m_look, &QTimer::timeout, this, &VerifyBox::look);
    m_slow.setSingleShot(true);
    connect(&m_slow, &QTimer::timeout, this, [this] {
        // 平时一秒多就出来。偶尔浏览器进程没起来，重开一次多半就好
        if (m_way != Site && !std::exchange(m_again, true)) return begin(QUrl(m_address), QByteArray(m_html), QColor(m_back));
        const bool site = m_way == Site;
        stop();
        emit failed(site ? QStringLiteral("网页没加载出来，检查一下网络再试") : QStringLiteral("验证没加载出来，检查一下网络再试"));
    });
}

VerifyBox::~VerifyBox() { disconnect(m_follow); }

void VerifyBox::itemChange(ItemChange change, const ItemChangeData &data) {
    if (change == ItemSceneChange) stop();
    QQuickItem::itemChange(change, data);
}

void VerifyBox::stop() {
    ++m_turn;
    m_look.stop();
    m_slow.stop();
    disconnect(m_follow);
    if (m_web) {
        ComPtr<ICoreWebView2_2> more;
        ComPtr<ICoreWebView2CookieManager> jar;
        if (m_way == Site && m_web->view && SUCCEEDED(m_web->view.As(&more)) && SUCCEEDED(more->get_CookieManager(&jar))) jar->DeleteAllCookies();
        const bool held = m_web->box && GetFocus() && IsChild(m_web->box, GetFocus());
        // 可能正在它自己的回调里，等这一轮事件走完再拆
        ShowWindow(m_web->box, SW_HIDE);
        auto *old = m_web.release();
        QMetaObject::invokeMethod(qApp, [old] { delete old; }, Qt::QueuedConnection);
        // 等浏览器进程退干净，再删它的临时文件。这期间又打开了就先不删
        QTimer::singleShot(10000, qApp, [at = uses] { if (at == uses) QDir(folder).removeRecursively(); });
        if (held && window()) SetFocus(reinterpret_cast<HWND>(window()->winId()));
    }
    m_covered = false;
    m_still = {};
    update();
    if (std::exchange(m_filling, false)) emit fillingChanged();
    if (std::exchange(m_loading, false)) emit pageChanged();
    if (std::exchange(m_shown, false)) emit shownChanged();
    if (std::exchange(m_active, false)) emit activeChanged();
}

void VerifyBox::begin(const QUrl &address, const QByteArray &html, const QColor &back) {
    stop();
    if (!window()) return;
    m_address = address;
    m_html = html;
    m_back = back;
    m_web = std::make_unique<Web>();
    m_web->back = back;
    m_web->brush = CreateSolidBrush(RGB(back.red(), back.green(), back.blue()));
    static const bool known = [] {
        WNDCLASSW kind{};
        kind.lpfnWndProc = [](HWND box, UINT message, WPARAM w, LPARAM l) -> LRESULT {
            if (message == WM_ERASEBKGND) {
                RECT all;
                GetClientRect(box, &all);
                FillRect(reinterpret_cast<HDC>(w), &all, reinterpret_cast<HBRUSH>(GetWindowLongPtrW(box, GWLP_USERDATA)));
                return 1;
            }
            return DefWindowProcW(box, message, w, l);
        };
        kind.hInstance = GetModuleHandleW(nullptr);
        kind.lpszClassName = L"BiliSpaceVerify";
        return RegisterClassW(&kind) != 0;
    }();
    if (known) m_web->box = CreateWindowExW(0, L"BiliSpaceVerify", L"", WS_CHILD | WS_CLIPCHILDREN | WS_CLIPSIBLINGS, 0, 0, 10, 10, reinterpret_cast<HWND>(window()->winId()), nullptr, GetModuleHandleW(nullptr), nullptr);
    const auto lost = [this] {
        const bool site = m_way == Site;
        stop();
        emit failed(site ? QStringLiteral("这台电脑缺少 WebView2，网页打不开") : QStringLiteral("这台电脑缺少 WebView2，验证打不开。可以先用扫码登录"));
    };
    if (!m_web->box) return lost();
    SetWindowLongPtrW(m_web->box, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(m_web->brush));
    m_active = true;
    emit activeChanged();
    // 界面在动、在缩放时跟着走
    m_follow = connect(window(), &QQuickWindow::afterAnimating, this, &VerifyBox::place);
    m_slow.start(m_way == Site ? 25000 : m_again || m_way == Third ? 15000 : 8000);

    // 每次用自己的文件夹。上一个浏览器进程可能还没退干净，共用一个会互相等
    ++uses;
    // 测试窗口压在最底下，被别的窗口盖住时网页默认不画，就拍不到了
    if (FrameWindow::quiet) qputenv("WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS", "--disable-features=CalculateNativeWinOcclusion");
    const auto made = CreateCoreWebView2EnvironmentWithOptions(nullptr, wide(QDir::toNativeSeparators(m_way == Site ? kept : folder + '/' + QString::number(uses))), nullptr, Callback<ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler>([this, lost, turn = m_turn, self = QPointer(this)](HRESULT result, ICoreWebView2Environment *world) -> HRESULT {
        if (!self || turn != m_turn) return S_OK;
        if (FAILED(result) || !world) { lost(); return S_OK; }
        m_web->world = world;
        const auto opened = Callback<ICoreWebView2CreateCoreWebView2ControllerCompletedHandler>([this, lost, turn, self](HRESULT result, ICoreWebView2Controller *frame) -> HRESULT {
            if (!self || turn != m_turn) { if (frame) frame->Close(); return S_OK; }
            if (FAILED(result) || !frame) { lost(); return S_OK; }
            auto &web = *m_web;
            web.frame = frame;
            frame->get_CoreWebView2(&web.view);
            ComPtr<ICoreWebView2Controller2> paint;
            if (SUCCEEDED(web.frame.As(&paint))) paint->put_DefaultBackgroundColor({255, BYTE(web.back.red()), BYTE(web.back.green()), BYTE(web.back.blue())});
            // B站的页面会跟着系统变深色，这里让它跟着软件。PreferredColorScheme 在无痕模式里不管用，用调试协议才行
            web.view->CallDevToolsProtocolMethod(L"Emulation.setEmulatedMedia", web.back.lightnessF() < .5 ? LR"({"features":[{"name":"prefers-color-scheme","value":"dark"}]})" : LR"({"features":[{"name":"prefers-color-scheme","value":"light"}]})", nullptr);
            ComPtr<ICoreWebView2Settings> rules;
            web.view->get_Settings(&rules);
            rules->put_AreDevToolsEnabled(FALSE);
            rules->put_AreDefaultContextMenusEnabled(FALSE);
            rules->put_IsStatusBarEnabled(FALSE);
            rules->put_IsZoomControlEnabled(FALSE);
            rules->put_AreHostObjectsAllowed(FALSE);
            rules->put_IsWebMessageEnabled(m_way == Check);
            if (ComPtr<ICoreWebView2Settings2> more; m_way != Site && m_way != Third && SUCCEEDED(rules.As(&more))) more->put_UserAgent(L"Mozilla/5.0 (Windows NT 10.0; Win64; x64)");
            if (ComPtr<ICoreWebView2Settings3> more; SUCCEEDED(rules.As(&more))) more->put_AreBrowserAcceleratorKeysEnabled(FALSE);
            if (ComPtr<ICoreWebView2Settings4> more; SUCCEEDED(rules.As(&more))) { more->put_IsPasswordAutosaveEnabled(FALSE); more->put_IsGeneralAutofillEnabled(FALSE); }

            EventRegistrationToken token;
            // 只在该在的地方。要去主站就是验证完了，不用真的打开，去看看登录资料到了没有
            web.view->add_NavigationStarting(Callback<ICoreWebView2NavigationStartingEventHandler>([this, turn, self](ICoreWebView2 *, ICoreWebView2NavigationStartingEventArgs *event) -> HRESULT {
                if (!self || turn != m_turn) return S_OK;
                LPWSTR to = nullptr;
                event->get_Uri(&to);
                QUrl url(take(to));
                if (allowed(url) && (m_way != Site || std::exchange(m_first, false) || !native(url))) {
                    if (m_way == Site && !std::exchange(m_loading, true)) emit pageChanged();
                    return S_OK;
                }
                event->put_Cancel(TRUE);
                if (signing()) look();
                // 测试用的假网站，换回真的地址再交出去
                if (!Api::mirror.isEmpty() && url.host() == Api::mirror.host()) url = QUrl("https://www.bilibili.com" + url.path());
                if (m_way == Site && url.scheme().startsWith("http")) QMetaObject::invokeMethod(this, [this, url] { emit outside(url.toString(QUrl::FullyEncoded)); }, Qt::QueuedConnection);
                return S_OK;
            }).Get(), &token);
            // 不开新窗口：能在这里看的就在这里看
            web.view->add_NewWindowRequested(Callback<ICoreWebView2NewWindowRequestedEventHandler>([this, turn, self](ICoreWebView2 *view, ICoreWebView2NewWindowRequestedEventArgs *event) -> HRESULT {
                event->put_Handled(TRUE);
                LPWSTR to = nullptr;
                BOOL meant = FALSE;
                event->get_Uri(&to);
                event->get_IsUserInitiated(&meant);
                const auto address = take(to);
                if (self && turn == m_turn && meant && m_way != Check && QUrl(address).scheme().startsWith("http")) view->Navigate(wide(address));
                return S_OK;
            }).Get(), &token);
            web.view->add_PermissionRequested(Callback<ICoreWebView2PermissionRequestedEventHandler>([](ICoreWebView2 *, ICoreWebView2PermissionRequestedEventArgs *event) -> HRESULT { return event->put_State(COREWEBVIEW2_PERMISSION_STATE_DENY); }).Get(), &token);
            if (ComPtr<ICoreWebView2_4> more; SUCCEEDED(web.view.As(&more)))
                more->add_DownloadStarting(Callback<ICoreWebView2DownloadStartingEventHandler>([](ICoreWebView2 *, ICoreWebView2DownloadStartingEventArgs *event) -> HRESULT { return event->put_Cancel(TRUE); }).Get(), &token);
            web.frame->add_AcceleratorKeyPressed(Callback<ICoreWebView2AcceleratorKeyPressedEventHandler>([this, turn, self](ICoreWebView2Controller *, ICoreWebView2AcceleratorKeyPressedEventArgs *event) -> HRESULT {
                UINT key = 0;
                COREWEBVIEW2_KEY_EVENT_KIND kind;
                event->get_VirtualKey(&key);
                event->get_KeyEventKind(&kind);
                if (!self || turn != m_turn) return S_OK;
                if (m_way == Site) {
                    // 焦点在网页里时，软件的快捷键照样要能用
                    const bool down = kind == COREWEBVIEW2_KEY_EVENT_KIND_KEY_DOWN || kind == COREWEBVIEW2_KEY_EVENT_KIND_SYSTEM_KEY_DOWN;
                    const bool ctrl = GetKeyState(VK_CONTROL) < 0, alt = GetKeyState(VK_MENU) < 0;
                    const bool ours = key == VK_F5 || (ctrl && !alt && ((key >= '0' && key <= '9') || QByteArrayLiteral("WTR").contains(char(key)) || key == VK_OEM_PLUS || key == VK_OEM_MINUS)) || (alt && !ctrl && (key == VK_LEFT || key == VK_RIGHT));
                    if (!down || !ours) return S_OK;
                    event->put_Handled(TRUE);
                    const auto main = reinterpret_cast<HWND>(window()->winId());
                    SetFocus(main);
                    PostMessageW(main, alt ? WM_SYSKEYDOWN : WM_KEYDOWN, key, LPARAM(1 | (MapVirtualKeyW(key, MAPVK_VK_TO_VSC) << 16) | (alt ? 1 << 29 : 0) | (key == VK_LEFT || key == VK_RIGHT ? 1 << 24 : 0)));
                    return S_OK;
                }
                if (key != VK_ESCAPE || kind != COREWEBVIEW2_KEY_EVENT_KIND_KEY_DOWN) return S_OK;
                event->put_Handled(TRUE);
                QMetaObject::invokeMethod(this, [this, turn] { if (turn == m_turn) { stop(); emit cancelled(); } }, Qt::QueuedConnection);
                return S_OK;
            }).Get(), &token);

            if (m_way != Check) {
                web.view->add_NavigationCompleted(Callback<ICoreWebView2NavigationCompletedEventHandler>([this, turn, self](ICoreWebView2 *, ICoreWebView2NavigationCompletedEventArgs *event) -> HRESULT {
                    if (!self || turn != m_turn) return S_OK;
                    BOOL fine = FALSE;
                    COREWEBVIEW2_WEB_ERROR_STATUS why = COREWEBVIEW2_WEB_ERROR_STATUS_UNKNOWN;
                    event->get_IsSuccess(&fine);
                    event->get_WebErrorStatus(&why);
                    if (m_way == Site) follow();
                    if (!fine && !m_shown && m_way == Site && why != COREWEBVIEW2_WEB_ERROR_STATUS_OPERATION_CANCELED) {
                        QMetaObject::invokeMethod(this, [this, turn] { if (turn == m_turn) { stop(); emit failed(QStringLiteral("网页没加载出来，检查一下网络再试")); } }, Qt::QueuedConnection);
                        return S_OK;
                    }
                    if (!fine) return S_OK;
                    // 登录页的图标要等脚本画出来。点不到也没关系，过一会儿把整页露出来让用户自己点
                    if (m_way == Third && !std::exchange(m_pressed, true)) {
                        m_web->view->ExecuteScript(wide(QStringLiteral("(()=>{let n=0;const go=()=>{const i=document.querySelector('.sns__icon--%1');if(i)(i.closest('.sns__item')||i).click();else if(++n<40)setTimeout(go,100)};go()})()").arg(m_kind)), nullptr);
                        QTimer::singleShot(6000, this, [this, turn] { if (turn == m_turn) show(); });
                        return S_OK;
                    }
                    show();
                    return S_OK;
                }).Get(), &token);
                if (m_way == Site) {
                    web.view->add_DocumentTitleChanged(Callback<ICoreWebView2DocumentTitleChangedEventHandler>([this, turn, self](ICoreWebView2 *, IUnknown *) -> HRESULT { if (self && turn == m_turn) follow(); return S_OK; }).Get(), &token);
                    web.view->add_HistoryChanged(Callback<ICoreWebView2HistoryChangedEventHandler>([this, turn, self](ICoreWebView2 *, IUnknown *) -> HRESULT { if (self && turn == m_turn) follow(); return S_OK; }).Get(), &token);
                    web.view->add_ContainsFullScreenElementChanged(Callback<ICoreWebView2ContainsFullScreenElementChangedEventHandler>([this, turn, self](ICoreWebView2 *view, IUnknown *) -> HRESULT {
                        BOOL on = FALSE;
                        view->get_ContainsFullScreenElement(&on);
                        if (self && turn == m_turn) QMetaObject::invokeMethod(this, [this, turn, on] { if (turn == m_turn && std::exchange(m_filling, bool(on)) != bool(on)) emit fillingChanged(); }, Qt::QueuedConnection);
                        return S_OK;
                    }).Get(), &token);
                    // 有图片在慢慢加载也先露出来
                    if (ComPtr<ICoreWebView2_2> soon; SUCCEEDED(web.view.As(&soon)))
                        soon->add_DOMContentLoaded(Callback<ICoreWebView2DOMContentLoadedEventHandler>([this, turn, self](ICoreWebView2 *, ICoreWebView2DOMContentLoadedEventArgs *) -> HRESULT { if (self && turn == m_turn) show(); return S_OK; }).Get(), &token);
                }
                // 这次登录已有的访客 Cookie 带过去，B站才认得是同一次。看网页时带的是现在的账号，只放进 B站自己的域名
                ComPtr<ICoreWebView2_2> more;
                ComPtr<ICoreWebView2CookieManager> jar;
                if (account && SUCCEEDED(web.view.As(&more)) && SUCCEEDED(more->get_CookieManager(&jar))) {
                    // 上回没来得及清的、换号之前的，都不要
                    if (m_way == Site) jar->DeleteAllCookies();
                    for (const auto &cookie : m_way == Site ? account->api().cookies() : account->visiting()) {
                        ComPtr<ICoreWebView2Cookie> one;
                        const auto name = QString::fromLatin1(cookie.name()), value = QString::fromLatin1(cookie.value()), domain = Api::mirror.isEmpty() ? QStringLiteral(".bilibili.com") : Api::mirror.host();
                        if (SUCCEEDED(jar->CreateCookie(wide(name), wide(value), wide(domain), L"/", &one))) jar->AddOrUpdateCookie(one.Get());
                    }
                }
                if (signing()) m_look.start();
            } else {
                web.view->add_WebMessageReceived(Callback<ICoreWebView2WebMessageReceivedEventHandler>([this, turn, self](ICoreWebView2 *, ICoreWebView2WebMessageReceivedEventArgs *event) -> HRESULT {
                    LPWSTR from = nullptr, text = nullptr;
                    event->get_Source(&from);
                    event->get_WebMessageAsJson(&text);
                    const auto source = take(from), said = take(text);
                    if (!self || turn != m_turn || QUrl(source).host() != here.host()) return S_OK;
                    const auto message = QJsonDocument::fromJson(said.toUtf8()).object();
                    QMetaObject::invokeMethod(this, [this, turn, message] { if (turn == m_turn) told(message); }, Qt::QueuedConnection);
                    return S_OK;
                }).Get(), &token);
                web.view->AddWebResourceRequestedFilter(wide(here.toString() + "*"), COREWEBVIEW2_WEB_RESOURCE_CONTEXT_ALL);
                web.view->add_WebResourceRequested(Callback<ICoreWebView2WebResourceRequestedEventHandler>([this, turn, self](ICoreWebView2 *, ICoreWebView2WebResourceRequestedEventArgs *event) -> HRESULT {
                    if (!self || turn != m_turn || !m_web) return S_OK;
                    ComPtr<ICoreWebView2WebResourceRequest> request;
                    LPWSTR address = nullptr;
                    event->get_Request(&request);
                    request->get_Uri(&address);
                    const bool main = QUrl(take(address)).path() == "/";
                    ComPtr<IStream> body;
                    if (main) body.Attach(SHCreateMemStream(reinterpret_cast<const BYTE *>(m_html.constData()), UINT(m_html.size())));
                    ComPtr<ICoreWebView2WebResourceResponse> response;
                    m_web->world->CreateWebResourceResponse(body.Get(), main ? 200 : 404, main ? L"OK" : L"Not Found", L"Content-Type: text/html; charset=utf-8", &response);
                    return event->put_Response(response.Get());
                }).Get(), &token);
            }
            place();
            web.view->Navigate(wide(m_address.toString(QUrl::FullyEncoded)));
            return S_OK;
        });
        // 无痕：验证过程里的东西不留在电脑上
        ComPtr<ICoreWebView2Environment10> more;
        ComPtr<ICoreWebView2ControllerOptions> options;
        if (SUCCEEDED(m_web->world.As(&more)) && SUCCEEDED(more->CreateCoreWebView2ControllerOptions(&options))) {
            options->put_IsInPrivateModeEnabled(m_way != Site);
            return more->CreateCoreWebView2ControllerWithOptions(m_web->box, options.Get(), opened.Get());
        }
        return world->CreateCoreWebView2Controller(m_web->box, opened.Get());
    }).Get());
    if (FAILED(made)) lost();
}

void VerifyBox::place() {
    if (!m_web || !window()) return;
    const auto area = mapRectToScene(boundingRect());
    const auto dpr = window()->effectiveDevicePixelRatio();
    const QRect spot(qRound(area.x() * dpr), qRound(area.y() * dpr), qRound(area.width() * dpr), qRound(area.height() * dpr));
    if (spot != m_web->spot) {
        m_web->spot = spot;
        SetWindowPos(m_web->box, HWND_TOP, spot.x(), spot.y(), spot.width(), spot.height(), SWP_NOACTIVATE);
        if (m_web->frame) m_web->frame->put_Bounds({0, 0, spot.width(), spot.height()});
    }
    if (!m_web->frame) { m_web->spot = {}; return; }
    // 屏幕的缩放它自己会算，这里只补上软件界面放大的那一点
    if (const auto zoom = width() > 0 ? area.width() / qMax(width(), m_span) : 1; !qFuzzyCompare(zoom, m_web->zoom)) {
        m_web->zoom = zoom;
        m_web->frame->put_ZoomFactor(zoom);
    }
    if (m_way == Site && m_shown && isVisible() && (!m_glance.isValid() || m_glance.elapsed() > 60)) {
        m_glance.start();
        if (const bool on = !m_filling && covered(); on != m_covered) cover(on);
    }
    const bool out = m_shown && isVisible() && m_still.isNull();
    if (out == m_web->out) return;
    m_web->out = out;
    ShowWindow(m_web->box, out ? SW_SHOWNA : SW_HIDE);
    // 它是在窗口还藏着的时候建的，会一直以为自己没露面，一个点都不画。关一下再开才认
    m_web->frame->put_IsVisible(FALSE);
    m_web->frame->put_IsVisible(out);
}

void VerifyBox::cover(bool on) {
    m_covered = on;
    emit pageChanged();
    if (!on) {
        // 先让网页出来，再撤掉图，中间不会闪一下
        if (m_still.isNull()) return;
        m_still = {};
        place();
        update();
        return;
    }
    ComPtr<IStream> out;
    if (FAILED(CreateStreamOnHGlobal(nullptr, TRUE, &out))) return;
    m_web->view->CapturePreview(COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG, out.Get(), Callback<ICoreWebView2CapturePreviewCompletedHandler>([this, out, turn = m_turn, self = QPointer(this)](HRESULT result) -> HRESULT {
        if (!self || turn != m_turn || !m_covered) return S_OK;
        HGLOBAL held = nullptr;
        QImage image;
        if (SUCCEEDED(result) && SUCCEEDED(GetHGlobalFromStream(out.Get(), &held))) {
            image.loadFromData(static_cast<const uchar *>(GlobalLock(held)), int(GlobalSize(held)));
            GlobalUnlock(held);
        }
        // 拍不到就用底色，浮层总要看得见
        if (image.isNull()) { image = QImage(4, 4, QImage::Format_RGB32); image.fill(m_back); }
        m_still = image;
        m_fresh = true;
        update();
        place();
        return S_OK;
    }).Get());
}

void VerifyBox::follow() {
    if (!m_web || !m_web->view) return;
    LPWSTR name = nullptr, at = nullptr;
    BOOL can = FALSE;
    m_web->view->get_DocumentTitle(&name);
    m_web->view->get_Source(&at);
    m_web->view->get_CanGoBack(&can);
    m_title = take(name);
    m_at = take(at);
    m_canBack = can;
    m_loading = false;
    emit pageChanged();
}

void VerifyBox::turn(int by) {
    if (!m_web || !m_web->view) return;
    if (by < 0) m_web->view->GoBack(); else m_web->view->GoForward();
}

void VerifyBox::reload() {
    if (m_web && m_web->view) m_web->view->Reload();
}

void VerifyBox::show() {
    m_slow.stop();
    if (m_shown || !m_web) return;
    m_shown = true;
    emit shownChanged();
    place();
    window()->update();
}

// 手机验证做完，B站会把登录 Cookie 放进来
void VerifyBox::look() {
    if (!m_web || !m_web->view || !signing()) return;
    ComPtr<ICoreWebView2_2> more;
    ComPtr<ICoreWebView2CookieManager> jar;
    if (FAILED(m_web->view.As(&more)) || FAILED(more->get_CookieManager(&jar))) return;
    const auto site = Api::mirror.isEmpty() ? QStringLiteral("https://www.bilibili.com") : Api::mirror.toString();
    jar->GetCookies(wide(site), Callback<ICoreWebView2GetCookiesCompletedHandler>([this, turn = m_turn, self = QPointer(this)](HRESULT result, ICoreWebView2CookieList *list) -> HRESULT {
        if (!self || turn != m_turn || FAILED(result) || !list) return S_OK;
        QList<QNetworkCookie> cookies;
        QSet<QByteArray> names;
        UINT count = 0;
        list->get_Count(&count);
        for (UINT i = 0; i < count; ++i) {
            ComPtr<ICoreWebView2Cookie> one;
            list->GetValueAtIndex(i, &one);
            LPWSTR name = nullptr, value = nullptr, domain = nullptr, path = nullptr;
            double until = -1;
            BOOL http = FALSE, safe = FALSE;
            one->get_Name(&name); one->get_Value(&value); one->get_Domain(&domain); one->get_Path(&path);
            one->get_Expires(&until); one->get_IsHttpOnly(&http); one->get_IsSecure(&safe);
            QNetworkCookie cookie(take(name).toLatin1(), take(value).toLatin1());
            cookie.setDomain(take(domain));
            cookie.setPath(take(path));
            if (until > 0) cookie.setExpirationDate(QDateTime::fromSecsSinceEpoch(qint64(until)));
            cookie.setHttpOnly(http);
            cookie.setSecure(safe);
            names << cookie.name();
            cookies << cookie;
        }
        if (!names.contains("SESSDATA") || !names.contains("DedeUserID") || !names.contains("bili_jct") || !account) return S_OK;
        QMetaObject::invokeMethod(this, [this, turn, cookies] {
            if (turn != m_turn) return;
            stop();
            account->arrive(cookies);
            emit arrived();
        }, Qt::QueuedConnection);
        return S_OK;
    }).Get());
}

bool VerifyBox::run(const QString &script) {
    if (!m_web || !m_web->view || !FrameWindow::quiet) return false;
    return SUCCEEDED(m_web->view->ExecuteScript(wide(script), Callback<ICoreWebView2ExecuteScriptCompletedHandler>([](HRESULT, LPCWSTR said) -> HRESULT {
        qInfo().noquote() << "page:" << QString::fromWCharArray(said ? said : L"");
        return S_OK;
    }).Get()));
}

bool VerifyBox::press(const QString &script) {
    if (!m_web || !m_web->view || !FrameWindow::quiet) return false;
    // 没有焦点的网页，浏览器不让全屏
    m_web->frame->MoveFocus(COREWEBVIEW2_MOVE_FOCUS_REASON_PROGRAMMATIC);
    const auto ask = QString::fromUtf8(QJsonDocument(QJsonObject{{"expression", script}, {"userGesture", true}, {"awaitPromise", true}}).toJson(QJsonDocument::Compact));
    return SUCCEEDED(m_web->view->CallDevToolsProtocolMethod(L"Runtime.evaluate", wide(ask), Callback<ICoreWebView2CallDevToolsProtocolMethodCompletedHandler>([](HRESULT, LPCWSTR said) -> HRESULT {
        qInfo().noquote() << "press:" << QString::fromWCharArray(said ? said : L"");
        return S_OK;
    }).Get()));
}

bool VerifyBox::photo(const QString &file) {
    if (!m_web || !m_web->view) return false;
    ComPtr<IStream> out;
    if (FAILED(SHCreateStreamOnFileEx(wide(QDir::toNativeSeparators(file)), STGM_CREATE | STGM_WRITE, FILE_ATTRIBUTE_NORMAL, TRUE, nullptr, &out))) return false;
    return SUCCEEDED(m_web->view->CapturePreview(COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG, out.Get(), Callback<ICoreWebView2CapturePreviewCompletedHandler>([out](HRESULT) -> HRESULT { return out->Commit(STGC_DEFAULT); }).Get()));
}
#else
// 其他系统还没接：Mac 用 WKWebView，Linux 用 WebKitGTK，做那两版时再补
struct VerifyBox::Web {};
VerifyBox::VerifyBox(QQuickItem *parent) : QQuickItem(parent) {}
VerifyBox::~VerifyBox() = default;
void VerifyBox::itemChange(ItemChange change, const ItemChangeData &data) { QQuickItem::itemChange(change, data); }
void VerifyBox::begin(const QUrl &, const QByteArray &, const QColor &) { emit failed(QStringLiteral("这个系统还不能在软件里验证，先用扫码登录")); }
void VerifyBox::stop() {}
void VerifyBox::place() {}
void VerifyBox::show() {}
void VerifyBox::look() {}
void VerifyBox::cover(bool) {}
void VerifyBox::follow() {}
void VerifyBox::turn(int) {}
void VerifyBox::reload() {}
bool VerifyBox::run(const QString &) { return false; }
bool VerifyBox::photo(const QString &) { return false; }
bool VerifyBox::press(const QString &) { return false; }
#endif
