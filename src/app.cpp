#include "app.h"

#include "api.h"
#include <QMimeData>
#include <QDateTime>
#include <QSaveFile>
#include <QNetworkRequest>
#include <QNetworkReply>
#include <QNetworkAccessManager>
#include "prefs.h"

#include <QClipboard>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImage>
#include <QImageReader>
#include <QRandomGenerator>
#include <QStandardPaths>

#ifdef Q_OS_WIN
#include <windows.h>
#include <dwmapi.h>
#endif

App::App(Prefs *prefs, QString displayFont, const QString &folder, bool testing, QObject *parent)
    : QObject(parent), m_prefs(prefs), m_displayFont(std::move(displayFont)), m_wallpaper(folder + "/wallpaper.jpg"), m_testing(testing) {
    m_folder = folder;
    QFile file(QStringLiteral(":/qt/qml/BiliSpace/assets/search-quips.txt"));
    if (file.open(QIODevice::ReadOnly))
        for (const auto &line : QString::fromUtf8(file.readAll()).split('\n'))
            if (const auto text = line.trimmed(); !text.isEmpty() && !text.startsWith('#')) m_quips << text;
    readMotion();
    connect(qGuiApp, &QGuiApplication::applicationStateChanged, this, &App::readMotion);
}

QVariantList App::pages() const { return m_prefs->pages(); }

void App::readMotion() {
#ifdef Q_OS_WIN
    BOOL animate = TRUE;
    SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, &animate, 0);
    if (m_reduceMotion == !animate) return;
    m_reduceMotion = !animate;
    emit reduceMotionChanged();
#endif
}

QUrl App::wallpaper() const {
    if (!QFile::exists(m_wallpaper)) return {};
    // 换了图但文件名没变，带上编号让界面重新读
    auto url = QUrl::fromLocalFile(m_wallpaper);
    url.setFragment(QString::number(m_wallpaperTurn));
    return url;
}

bool App::setWallpaper(const QUrl &file) {
    QImageReader reader(file.toLocalFile());
    reader.setAutoTransform(true);
    auto image = reader.read();
    if (image.isNull()) return false;
    if (qMax(image.width(), image.height()) > 2560) image = image.scaled(2560, 2560, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    QDir().mkpath(QFileInfo(m_wallpaper).path());
    if (!image.convertToFormat(QImage::Format_RGB32).save(m_wallpaper, "JPG", 90)) return false;
    ++m_wallpaperTurn;
    emit wallpaperChanged();
    return true;
}

void App::clearWallpaper() {
    QFile::remove(m_wallpaper);
    emit wallpaperChanged();
}

void App::openUrl(const QUrl &url) const {
    // 自动测试时只记一笔，不能真的弹出用户的浏览器
    if (testing()) { qInfo().noquote() << "打开网页" << url.toString(); return; }
    // 系统设置只开「显示」这一页
    if (url.scheme() == "https" || url.scheme() == "http" || url == QUrl("ms-settings:display")) QDesktopServices::openUrl(url);
}

void App::openDataFolder() const { QDesktopServices::openUrl(QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation))); }

bool App::testFile(const QString &name, bool make) const {
    if (!testing()) return false;
    QFile file(m_folder + '/' + QFileInfo(name).fileName());
    return make ? file.open(QIODevice::WriteOnly) : file.exists();
}

void App::openFolder(const QString &path) const {
    if (testing()) { qInfo().noquote() << "打开文件夹" << path; return; }
    QDir().mkpath(path);
    if (QFileInfo(path).isDir()) QDesktopServices::openUrl(QUrl::fromLocalFile(path));
}

void App::copy(const QString &text) {
    m_copied = text;
    // 自动测试时不碰系统的剪贴板，里面是用户自己的东西
    if (!m_testing) QGuiApplication::clipboard()->setText(text);
}

QString App::clip() const {
    if (m_testing) return {};
    const auto text = QGuiApplication::clipboard()->text();
    return text == m_copied || text.size() > 16384 ? QString() : text;
}

QString App::nextQuip() {
    if (m_quips.isEmpty()) return {};
    int next = m_lastQuip;
    while (next == m_lastQuip) {
        next = QRandomGenerator::global()->bounded(int(m_quips.size()));
        if (m_quips.size() == 1) break;
    }
    return m_quips[m_lastQuip = next];
}

void App::soften(QWindow *window) const {
#ifdef Q_OS_WIN
    const DWORD round = 2; // DWMWCP_ROUND
    if (window) DwmSetWindowAttribute(reinterpret_cast<HWND>(window->winId()), 33 /* DWMWA_WINDOW_CORNER_PREFERENCE */, &round, sizeof round);
#else
    Q_UNUSED(window)
#endif
}

// 只要 B站图片服务器上的
QNetworkReply *App::fetchImage(const QUrl &address) {
    const bool ours = address.scheme() == "https" && address.host().endsWith(".hdslb.com");
    if (!ours && (Api::mirror.isEmpty() || address.host() != Api::mirror.host())) return nullptr;
    if (!m_net) m_net = new QNetworkAccessManager(this);
    QNetworkRequest request(address);
    request.setRawHeader("Referer", "https://www.bilibili.com/");
    request.setTransferTimeout(30000);
    return m_net->get(request);
}

void App::film(const QString &address) {
    if (const auto had = m_films.constFind(address); had != m_films.cend()) {
        if (!had->isEmpty()) QMetaObject::invokeMethod(this, [this, address, file = *had] { emit filmed(address, file); }, Qt::QueuedConnection);
        return;
    }
    auto *reply = fetchImage(QUrl(address));
    if (!reply) return;
    m_films.insert(address, {});
    connect(reply, &QNetworkReply::finished, this, [this, reply, address] {
        reply->deleteLater();
        if (!m_reels) m_reels = std::make_unique<QTemporaryDir>();
        const auto data = reply->error() == QNetworkReply::NoError ? reply->readAll() : QByteArray();
        QFile file(m_reels->filePath(QString::number(QRandomGenerator::global()->generate64(), 16) + ".gif"));
        if (data.isEmpty() || !file.open(QIODevice::WriteOnly) || file.write(data) != data.size()) { m_films.remove(address); return; }
        file.close();
        emit filmed(address, m_films[address] = QUrl::fromLocalFile(file.fileName()).toString());
    });
}

void App::copyImage(const QUrl &address) {
    auto *reply = fetchImage(address);
    if (!reply) return emit copied(false);
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        reply->deleteLater();
        const auto image = QImage::fromData(reply->readAll());
        if (!image.isNull() && !m_testing) QGuiApplication::clipboard()->setImage(image);
        emit copied(!image.isNull());
    });
}

void App::keep(const QUrl &address, const QUrl &file) {
    auto *reply = file.isLocalFile() ? fetchImage(address) : nullptr;
    if (!reply) return emit kept(false);
    connect(reply, &QNetworkReply::finished, this, [this, reply, path = file.toLocalFile()] {
        reply->deleteLater();
        const auto data = reply->readAll();
        QSaveFile out(path);
        emit kept(reply->error() == QNetworkReply::NoError && !data.isEmpty() && out.open(QIODevice::WriteOnly) && out.write(data) == data.size() && out.commit());
    });
}

void App::unfold(const QUrl &url) {
    if (!m_net) m_net = new QNetworkAccessManager(this);
    auto to = url;
    to.setScheme("https");
    if (!Api::mirror.isEmpty()) { to = Api::mirror; to.setPath("/b23" + url.path()); }
    QNetworkRequest request(to);
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    request.setHeader(QNetworkRequest::UserAgentHeader, "Mozilla/5.0 (Windows NT 10.0; Win64; x64)");
    request.setTransferTimeout(6000);
    auto *reply = m_net->head(request);
    connect(reply, &QNetworkReply::finished, this, [this, reply, from = url.toString()] {
        reply->deleteLater();
        const auto next = reply->attribute(QNetworkRequest::RedirectionTargetAttribute).toUrl();
        const auto host = next.host();
        const bool ours = next.scheme() == "https" && (host == "bilibili.com" || host.endsWith(".bilibili.com"));
        emit unfolded(from, ours ? next.toString(QUrl::FullyEncoded) : QString());
    });
}

QUrl App::pasted() const {
    const auto *data = m_testing ? nullptr : QGuiApplication::clipboard()->mimeData();
    if (!data || !data->hasImage()) return {};
    const auto image = qvariant_cast<QImage>(data->imageData());
    if (image.isNull()) return {};
    const auto path = QDir::temp().filePath("bili-space-paste-" + QString::number(QDateTime::currentMSecsSinceEpoch()) + ".png");
    return image.save(path) ? QUrl::fromLocalFile(path) : QUrl();
}
