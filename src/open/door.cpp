#include "door.h"

#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPointer>
#include <QRandomGenerator>
#include <QSaveFile>
#include <QTcpSocket>
#include <QUrlQuery>

#include "open.h"
#include "prefs.h"
#include "vault.h"

static constexpr int mostGuests = 16, mostHead = 16 * 1024, mostBody = 64 * 1024;

Door::Door(Open *open, Prefs *prefs, const QString &folder, QObject *parent) : QObject(parent), m_open(open), m_prefs(prefs), m_file(folder + "/open.key") {
    m_server.setMaxPendingConnections(mostGuests);
    connect(&m_server, &QTcpServer::newConnection, this, &Door::meet);
    connect(prefs, &QQmlPropertyMap::valueChanged, this, [this](const QString &key) { if (key == "openApi" || key == "openApiPort") judge(); });
    // 连着听事件的，隔一会儿发一行空的，断了能马上知道
    m_beat.setInterval(15000);
    connect(&m_beat, &QTimer::timeout, this, [this] { for (auto it = m_guests.begin(); it != m_guests.end(); ++it) if (it->listening) it.key()->write(": \n\n"); });
    connect(open, &Open::told, this, [this](const QString &event, const QJsonValue &data) {
        const auto line = "event: " + event.toUtf8() + "\ndata: " + QJsonDocument(data.toObject()).toJson(QJsonDocument::Compact) + "\n\n";
        for (auto it = m_guests.begin(); it != m_guests.end(); ++it) {
            if (!it->listening) continue;
            // 对方不收了还一直塞，内存会涨
            if (it.key()->bytesToWrite() > 1024 * 1024) it.key()->abort(); else it.key()->write(line);
        }
    }, Qt::QueuedConnection);
    judge();
}

void Door::judge() {
    const bool want = m_prefs->value("openApi").toBool();
    const auto port = quint16(std::clamp(m_prefs->value("openApiPort").toInt(), 1024, 65535));
    if (m_server.isListening() && (!want || m_server.serverPort() != port)) {
        m_server.close();
        for (auto *socket : m_guests.keys()) socket->abort();
    }
    m_trouble.clear();
    if (want && !m_server.isListening() && !m_server.listen(QHostAddress::LocalHost, port)) m_trouble = QStringLiteral("端口 %1 被别的程序占着，换一个再试").arg(port);
    if (m_server.isListening()) m_beat.start(); else m_beat.stop();
    emit changed();
}

QString Door::key() {
    if (m_key.isEmpty()) {
        QFile file(m_file);
        if (file.open(QIODevice::ReadOnly)) m_key = vault::unseal(file.readAll());
        if (m_key.size() != 43) renew();
    }
    return QString::fromLatin1(m_key);
}

void Door::renew() {
    QByteArray raw(32, 0);
    QRandomGenerator::system()->generate(reinterpret_cast<quint32 *>(raw.data()), reinterpret_cast<quint32 *>(raw.data()) + 8);
    m_key = raw.toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals);
    QSaveFile file(m_file);
    if (file.open(QIODevice::WriteOnly)) { file.write(vault::seal(m_key)); file.commit(); }
    // 换了钥匙，拿旧钥匙连着的都断开
    for (auto *socket : m_guests.keys()) socket->abort();
    emit changed();
}

void Door::meet() {
    while (auto *socket = m_server.nextPendingConnection()) {
        if (m_guests.size() >= mostGuests || !socket->peerAddress().isLoopback()) { socket->abort(); socket->deleteLater(); continue; }
        m_guests[socket] = {};
        connect(socket, &QTcpSocket::disconnected, this, [this, socket] { m_guests.remove(socket); socket->deleteLater(); });
        connect(socket, &QTcpSocket::readyRead, this, [this, socket] { hear(socket); });
        // 连上了又不说话的，十秒断开
        QTimer::singleShot(10000, socket, [this, socket] { if (m_guests.contains(socket) && !m_guests[socket].busy && !m_guests[socket].listening) socket->abort(); });
    }
}

void Door::hear(QTcpSocket *socket) {
    if (!m_guests.contains(socket)) return;
    auto &guest = m_guests[socket];
    if (guest.busy || guest.listening) { socket->readAll(); return; }
    guest.inbox += socket->readAll();
    const auto end = guest.inbox.indexOf("\r\n\r\n");
    if (end < 0) { if (guest.inbox.size() > mostHead) reply(socket, 431, {{"error", QStringLiteral("请求头太长")}}); return; }
    const auto lines = guest.inbox.left(end).split('\n');
    const auto first = lines[0].trimmed().split(' ');
    QHash<QByteArray, QByteArray> heads;
    for (int i = 1; i < lines.size(); ++i)
        if (const auto at = lines[i].indexOf(':'); at > 0) heads[lines[i].left(at).trimmed().toLower()] = lines[i].mid(at + 1).trimmed();
    if (first.size() != 3 || heads.contains("transfer-encoding")) return reply(socket, 400, {{"error", QStringLiteral("看不懂这个请求")}});
    const auto size = heads.value("content-length", "0").toLongLong();
    if (size < 0 || size > mostBody) return reply(socket, 413, {{"error", QStringLiteral("内容太长，最多 64 KB")}});
    if (guest.inbox.size() < end + 4 + size) return;
    const auto body = guest.inbox.mid(end + 4, size);
    guest.busy = true;
    serve(socket, first[0], first[1], heads, body);
}

// 比到最后才说对不对，不让人从快慢里猜出钥匙
static bool same(const QByteArray &a, const QByteArray &b) {
    int gap = int(a.size() ^ b.size());
    for (qsizetype i = 0; i < a.size() && i < b.size(); ++i) gap |= a[i] ^ b[i];
    return !gap;
}

void Door::serve(QTcpSocket *socket, const QByteArray &method, const QByteArray &target, const QHash<QByteArray, QByteArray> &heads, const QByteArray &body) {
    const auto no = [&](int status, const QString &why) { reply(socket, status, {{"error", why}}); };
    // 浏览器里的网页也能往本机发请求。带 Origin 的、Host 不是本机的都是它们，钥匙对也不行
    const auto port = QByteArray::number(m_server.serverPort()), host = heads.value("host");
    if (heads.contains("origin") || heads.contains("sec-fetch-site") || (host != "127.0.0.1:" + port && host != "localhost:" + port)) return no(403, QStringLiteral("网页不能用这个接口"));
    if (!same(heads.value("authorization"), "Bearer " + key().toLatin1())) return no(401, QStringLiteral("钥匙不对"));
    const QUrl url(QString::fromLatin1(target));
    if (!url.path().startsWith("/v1")) return no(404, QStringLiteral("没有这个地址"));
    const auto name = url.path().mid(4);
    if (name == "events" && method == "GET") {
        m_guests[socket].listening = true;
        socket->write("HTTP/1.1 200 OK\r\nContent-Type: text/event-stream; charset=utf-8\r\nCache-Control: no-store\r\nConnection: keep-alive\r\n\r\n: \n\n");
        return;
    }
    if (method != "GET" && method != "POST") return no(405, QStringLiteral("只有 GET 和 POST"));
    QJsonObject args;
    if (method == "POST" && !body.trimmed().isEmpty()) {
        QJsonParseError wrong;
        const auto sheet = QJsonDocument::fromJson(body, &wrong);
        if (!sheet.isObject()) return no(400, QStringLiteral("内容要是 JSON 对象"));
        args = sheet.object();
    }
    // 读账号内容的命令只给软件里的插件，那边会先问用户
    if (name.startsWith("bili.")) return no(404, QStringLiteral("没有这个命令"));
    // GET 只能看，不能动
    args["__read"] = method == "GET";
    m_open->run(name.isEmpty() ? QStringLiteral("app.commands") : name, args, [this, socket = QPointer(socket)](const QJsonValue &data, const QString &error) {
        if (!socket || !m_guests.contains(socket)) return;
        if (error.isEmpty()) return reply(socket, 200, {{"ok", true}, {"data", data}});
        reply(socket, error == QStringLiteral("没有这个命令") ? 404 : error.startsWith(QStringLiteral("这个命令要用 POST")) ? 405 : 400, {{"error", error}});
    });
}

void Door::reply(QTcpSocket *socket, int status, const QJsonObject &body) {
    auto all = body;
    if (status != 200) all["ok"] = false;
    const auto text = QJsonDocument(all).toJson(QJsonDocument::Compact);
    static const QHash<int, QByteArray> words{{200, "OK"}, {400, "Bad Request"}, {401, "Unauthorized"}, {403, "Forbidden"}, {404, "Not Found"}, {405, "Method Not Allowed"}, {413, "Content Too Large"}, {431, "Request Header Fields Too Large"}};
    if (m_guests.contains(socket)) m_guests[socket].busy = true;
    socket->write("HTTP/1.1 " + QByteArray::number(status) + ' ' + words.value(status) + "\r\nContent-Type: application/json; charset=utf-8\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nConnection: close\r\nContent-Length: " + QByteArray::number(text.size()) + "\r\n\r\n" + text);
    socket->disconnectFromHost();
}
