#include "livetalk.h"
#include <QDateTime>
#include "account.h"
#include "api.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QRandomGenerator>
#include <QUrl>
#include <QtEndian>
#ifdef Q_OS_WIN
#include <QtZlib/zlib.h>
#else
#include <zlib.h>
#endif

// B站自己的包头：总长、头长、版本、种类、序号，都是大端
static constexpr int HEAD = 16;
enum { Beat = 2, BeatBack = 3, Message = 5, Join = 7, Joined = 8 };

static QByteArray unzip(const QByteArray &data) {
    z_stream stream{};
    stream.next_in = reinterpret_cast<Bytef *>(const_cast<char *>(data.constData()));
    stream.avail_in = uInt(data.size());
    if (inflateInit(&stream) != Z_OK) return {};
    QByteArray out;
    char part[16384];
    int state = Z_OK;
    // 一包最多解出 16 MB，再大就是坏数据
    while (state == Z_OK && out.size() < 16 << 20) {
        stream.next_out = reinterpret_cast<Bytef *>(part);
        stream.avail_out = sizeof part;
        state = inflate(&stream, Z_NO_FLUSH);
        if (state == Z_OK || state == Z_STREAM_END) out.append(part, qsizetype(sizeof part - stream.avail_out));
    }
    inflateEnd(&stream);
    return state == Z_STREAM_END ? out : QByteArray();
}

LiveTalk::LiveTalk(QObject *parent) : QObject(parent) {
    m_beat.setInterval(30000);
    m_again.setSingleShot(true);
    m_quiet.setSingleShot(true);
    m_quiet.setInterval(75000);
    connect(&m_beat, &QTimer::timeout, this, [this] { send(Beat, {}); });
    connect(&m_again, &QTimer::timeout, this, &LiveTalk::dial);
    // 心跳两次没有回音，当作断了
    connect(&m_quiet, &QTimer::timeout, this, &LiveTalk::drop);
    const auto greet = [this] {
        QByteArray key(16, 0);
        for (auto &c : key) c = char(QRandomGenerator::system()->bounded(256));
        const auto host = m_wire.peerName().isEmpty() ? QByteArray("localhost") : m_wire.peerName().toUtf8();
        m_wire.write("GET /sub HTTP/1.1\r\nHost: " + host + "\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nOrigin: https://live.bilibili.com\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: " + key.toBase64() + "\r\n\r\n");
    };
    connect(&m_wire, &QSslSocket::encrypted, this, greet);
    connect(&m_wire, &QSslSocket::connected, this, [this, greet] { if (!Api::mirror.isEmpty()) greet(); });
    connect(&m_wire, &QSslSocket::readyRead, this, &LiveTalk::read);
    connect(&m_wire, &QSslSocket::errorOccurred, this, &LiveTalk::drop);
    connect(&m_wire, &QSslSocket::disconnected, this, &LiveTalk::drop);
}

void LiveTalk::open(const QString &room, const QVariantList &hosts, const QString &token) {
    close();
    m_room = room;
    m_hosts = hosts;
    m_token = token;
    m_wanted = true;
    m_try = 0;
    dial();
}

void LiveTalk::close() {
    m_wanted = false;
    m_again.stop();
    m_beat.stop();
    m_quiet.stop();
    m_wire.abort();
    m_open = false;
    if (m_linked) { m_linked = false; emit linkedChanged(); }
}

void LiveTalk::dial() {
    if (!m_wanted) return;
    m_got.clear();
    m_part.clear();
    m_open = false;
    if (!Api::mirror.isEmpty()) {
        // 自动测试：连本机的假服务器，不加密
        const QUrl url(Api::mirror);
        m_wire.connectToHost(url.host(), quint16(url.port()));
        return;
    }
    const auto host = m_hosts.isEmpty() ? QVariantMap() : m_hosts[m_try % m_hosts.size()].toMap();
    const auto name = host["host"].toString();
    // 只连 B站自己的弹幕服务器
    const bool ours = name.endsWith(".bilibili.com");
    m_wire.connectToHostEncrypted(ours ? name : QStringLiteral("broadcastlv.chat.bilibili.com"), quint16(ours ? host.value("wss_port", 443).toInt() : 443));
}

void LiveTalk::drop() {
    m_beat.stop();
    m_quiet.stop();
    if (m_linked) { m_linked = false; emit linkedChanged(); }
    if (!m_wanted || m_again.isActive()) return;
    m_wire.abort();
    if (++m_try > 8) {
        m_wanted = false;
        emit lost();
        return;
    }
    m_again.start(qMin(15000, 800 << qMin(m_try, 5)));
}

void LiveTalk::read() {
    m_got += m_wire.readAll();
    if (!m_open) {
        const auto end = m_got.indexOf("\r\n\r\n");
        if (end < 0) return;
        if (!m_got.startsWith("HTTP/1.1 101")) return drop();
        m_got.remove(0, end + 4);
        m_open = true;
        auto *me = account;
        const QJsonObject hello{{"uid", me && me->signedIn() ? me->me()["mid"].toString().toLongLong() : 0}, {"roomid", m_room.toLongLong()}, {"protover", 2}, {"platform", "web"}, {"type", 2}, {"key", m_token}, {"buvid", me ? me->api().cookie("buvid3") : QString()}};
        send(Join, QJsonDocument(hello).toJson(QJsonDocument::Compact));
    }
    while (m_got.size() >= 2) {
        const auto *at = reinterpret_cast<const uchar *>(m_got.constData());
        const bool last = at[0] & 0x80;
        const int op = at[0] & 15;
        quint64 size = at[1] & 127;
        qsizetype head = 2;
        if (size == 126) {
            if (m_got.size() < 4) return;
            size = qFromBigEndian<quint16>(at + 2);
            head = 4;
        } else if (size == 127) {
            if (m_got.size() < 10) return;
            size = qFromBigEndian<quint64>(at + 2);
            head = 10;
        }
        if (size > 8 << 20) return drop();
        if (m_got.size() < head + qsizetype(size)) return;
        const auto body = m_got.mid(head, qsizetype(size));
        m_got.remove(0, head + qsizetype(size));
        if (op == 8) return drop();
        if (op == 9) { frame(10, body); continue; }
        if (op > 2) continue;
        m_part += body;
        if (last) packets(std::exchange(m_part, {}));
    }
}

// 客户端发出去的每一帧都要用随机数打乱
void LiveTalk::frame(int op, const QByteArray &data) {
    QByteArray out;
    out.append(char(0x80 | op));
    if (data.size() < 126) out.append(char(0x80 | data.size()));
    else {
        out.append(char(-2)); // 0x80 加 126
        out.append(char(data.size() >> 8));
        out.append(char(data.size()));
    }
    const quint32 mask = QRandomGenerator::system()->generate();
    const auto *key = reinterpret_cast<const char *>(&mask);
    out.append(key, 4);
    for (qsizetype i = 0; i < data.size(); ++i) out.append(char(data[i] ^ key[i & 3]));
    m_wire.write(out);
}

void LiveTalk::send(int op, const QByteArray &body) {
    QByteArray out(HEAD, 0);
    auto *at = reinterpret_cast<uchar *>(out.data());
    qToBigEndian<quint32>(quint32(HEAD + body.size()), at);
    qToBigEndian<quint16>(HEAD, at + 4);
    qToBigEndian<quint16>(1, at + 6);
    qToBigEndian<quint32>(quint32(op), at + 8);
    qToBigEndian<quint32>(1, at + 12);
    frame(2, out + body);
}

void LiveTalk::packets(const QByteArray &data) {
    qsizetype from = 0;
    while (data.size() - from >= HEAD) {
        const auto *at = reinterpret_cast<const uchar *>(data.constData()) + from;
        const auto size = qsizetype(qFromBigEndian<quint32>(at));
        const int head = qFromBigEndian<quint16>(at + 4), version = qFromBigEndian<quint16>(at + 6), op = int(qFromBigEndian<quint32>(at + 8));
        if (size < head || head < HEAD || from + size > data.size()) return;
        const auto body = data.mid(from + head, size - head);
        from += size;
        if (op == Joined) {
            if (QJsonDocument::fromJson(body).object()["code"].toInt() != 0) return drop();
            m_try = 0;
            m_linked = true;
            emit linkedChanged();
            send(Beat, {});
            m_beat.start();
            m_quiet.start();
        } else if (op == BeatBack) m_quiet.start();
        else if (op == Message) {
            if (version == 2) packets(unzip(body));
            else hear(QJsonDocument::fromJson(body).object());
        }
    }
}

void LiveTalk::hear(const QJsonObject &message) {
    // 有的命令后面带一串参数：DANMU_MSG:4:0:2:2:2:0
    const auto kind = message["cmd"].toString().section(':', 0, 0);
    const auto data = message["data"].toObject();
    if (kind == "DANMU_MSG") {
        const auto info = message["info"].toArray(), style = info[0].toArray(), who = info[2].toArray(), badge = info[3].toArray();
        const auto face = style[15].toObject()["user"].toObject()["base"].toObject()["face"].toString();
        const auto emote = style[13].toObject();
        QVariantMap out{{"kind", "say"}, {"text", info[1].toString()}, {"mode", style[1].toInt(1)}, {"size", style[2].toInt(25)}, {"color", QStringLiteral("#%1").arg(style[3].toInt(0xffffff) & 0xffffff, 6, 16, QLatin1Char('0'))}, {"mid", QString::number(who[0].toInteger())}, {"name", who[1].toString()}, {"face", face}, {"captain", info[7].toInt()}, {"host", who[2].toInt() == 1}};
        if (badge.size() > 4) out.insert({{"badge", badge[1].toString()}, {"badgeLevel", badge[0].toInt()}, {"badgeColor", QStringLiteral("#%1").arg(badge[4].toInt() & 0xffffff, 6, 16, QLatin1Char('0'))}});
        // 文字里的 [dog] 这种小表情，图的地址跟在消息里
        const auto faces = QJsonDocument::fromJson(style[15].toObject()["extra"].toString().toUtf8()).object()["emots"].toObject();
        QVariantMap words;
        for (auto it = faces.begin(); it != faces.end(); ++it) words[it.key()] = it.value().toObject()["url"].toString();
        if (!words.isEmpty()) out["words"] = words;
        if (emote.contains("url")) out.insert({{"emote", emote["url"].toString()}, {"emoteW", emote["width"].toInt()}, {"emoteH", emote["height"].toInt()}});
        emit heard(out);
    } else if (kind == "SEND_GIFT") emit heard({{"kind", "gift"}, {"name", data["uname"].toString()}, {"mid", QString::number(data["uid"].toInteger())}, {"act", data["action"].toString()}, {"gift", data["giftName"].toString()}, {"count", data["num"].toInt(1)}, {"id", QString::number(data["giftId"].toInteger())}, {"quiet", data["effect_block"].toInt() != 0}});
    else if (kind == "LIKE_INFO_V3_UPDATE") emit heard({{"kind", "likes"}, {"count", data["click_count"].toInteger()}});
    else if (kind == "GUARD_BUY") emit heard({{"kind", "gift"}, {"name", data["username"].toString()}, {"mid", QString::number(data["uid"].toInteger())}, {"act", QStringLiteral("开通了")}, {"gift", data["gift_name"].toString()}, {"count", data["num"].toInt(1)}});
    else if (kind == "SUPER_CHAT_MESSAGE") {
        const auto user = data["user_info"].toObject();
        const auto from = data["start_time"].toInteger(), to = data["end_time"].toInteger();
        const auto start = from > 0 ? from : QDateTime::currentSecsSinceEpoch();
        emit heard({{"kind", "super"}, {"name", user["uname"].toString()}, {"face", user["face"].toString()}, {"mid", QString::number(data["uid"].toInteger())}, {"text", data["message"].toString()}, {"price", data["price"].toInt()}, {"color", data["background_bottom_color"].toString("#2A60B2")},
            {"light", data["background_color"].toString("#EDF5FF")}, {"id", QString::number(data["id"].toInteger())}, {"from", start}, {"to", to > start ? to : start + qMax(qint64(1), data["time"].toInteger(60))}});
    } else if (kind == "SUPER_CHAT_MESSAGE_DELETE") {
        QStringList ids;
        for (const auto &id : data["ids"].toArray()) ids << QString::number(id.toInteger());
        emit heard({{"kind", "unsay"}, {"ids", ids}});
    // 上舰的特效编号跟在这一条里
    } else if (kind == "USER_TOAST_MSG") {
        emit heard({{"kind", "toast"}, {"effect", QString::number(data["effect_id"].toInteger())}, {"mid", QString::number(data["uid"].toInteger())}});
    } else if (kind == "INTERACT_WORD" && data["msg_type"].toInt() == 1) emit heard({{"kind", "enter"}, {"name", data["uname"].toString()}, {"mid", QString::number(data["uid"].toInteger())}});
    else if (kind == "WATCHED_CHANGE") emit heard({{"kind", "watched"}, {"text", data["text_large"].toString()}});
    else if (kind == "ONLINE_RANK_COUNT") emit heard({{"kind", "rank"}, {"count", data["count"].toInteger()}});
    else if (kind == "LIVE") emit heard({{"kind", "live"}});
    else if (kind == "PREPARING") emit heard({{"kind", "over"}});
    else if (kind == "ROOM_CHANGE") emit heard({{"kind", "title"}, {"text", data["title"].toString()}});
}
