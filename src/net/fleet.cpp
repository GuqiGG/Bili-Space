#include "fleet.h"

#include <QHttp1Configuration>
#include <QNetworkReply>
#include <QRegularExpression>
#include <QUrl>
#include <algorithm>
#include <vector>

#include "nodes.h"

Fleet::Fleet(QNetworkAccessManager *net, const QStringList &urls, int piece, int most, bool patient) : m_net(net), m_piece(piece), m_most(most), m_patient(patient) {
    for (const auto &url : urls) m_nodes.push_back({url, QUrl(url).host()});
    m_again.setSingleShot(true);
    connect(&m_again, &QTimer::timeout, this, &Fleet::pump);
    m_patrol.setInterval(250);
    connect(&m_patrol, &QTimer::timeout, this, &Fleet::rescue);
    m_clock.start();
}

Fleet::~Fleet() { halt(); }

void Fleet::halt() {
    m_halted = true;
    m_again.stop();
    m_patrol.stop();
    for (auto &[n, part] : m_parts)
        for (auto &shot : part.shots) if (shot->reply) { shot->reply->disconnect(this); shot->reply->abort(); shot->reply->deleteLater(); }
    m_parts.clear();
    m_flying = 0;
}

void Fleet::begin() {
    if (m_nodes.empty()) return lost(QStringLiteral("没有能用的地址"));
    m_patrol.start();
    if (m_total >= 0) return pump();
    // 还不知道文件多大，先取第一块。头一下最怕碰上慢节点，所以两个一起出发，先到先用
    launch(0);
    if (m_nodes.size() > 1) launch(0);
}

int Fleet::choose(int n) const {
    const auto it = m_parts.find(n);
    int best = -1;
    double least = 0;
    // 没测过的节点同时最多试三块：手里要是有快的，别把活都押在不知道快慢的上面
    int trying = 0;
    bool sure = false;
    if (Nodes::here) for (const auto &node : m_nodes) { const bool known = Nodes::here->known(node.host); sure = sure || (known && node.rest <= m_clock.elapsed()); if (!known) trying += node.busy; }
    for (int i = 0; i < int(m_nodes.size()); ++i) {
        const auto &node = m_nodes[i];
        if (node.rest > m_clock.elapsed()) continue;
        if (sure && trying >= 3 && !Nodes::here->known(node.host)) continue;
        if (it != m_parts.end() && std::any_of(it->second.shots.begin(), it->second.shots.end(), [&](const auto &shot) { return m_nodes[shot->node].host == node.host && m_nodes[shot->node].url == node.url; })) continue;
        // 已经派给它的活要排队，所以忙的节点按比例加时间。排在前面的稍微占点便宜
        const double cost = (Nodes::here ? Nodes::here->guess(node.host, lengthOf(n)) : 100) * (1 + node.busy * .3) * (1 + node.fails) + i * 6;
        if (best < 0 || cost < least) { best = i; least = cost; }
    }
    return best;
}

void Fleet::pump() {
    if (m_halted || m_total < 0) return;
    while (m_flying < m_most) {
        const int n = next();
        if (n < 0) return;
        if (choose(n) < 0) { if (!m_again.isActive()) m_again.start(250); return; }
        launch(n);
        if (m_halted) return;
    }
}

void Fleet::hurry(int n) {
    const auto it = m_parts.find(n);
    if (m_halted || it == m_parts.end() || it->second.shots.size() != 1) return;
    const auto &shot = it->second.shots.front();
    const double wish = Nodes::here ? Nodes::here->guess(m_nodes[shot->node].host, lengthOf(n)) : 300;
    // 比预计慢了一大截，或者好一会儿一点动静都没有
    if (shot->age.elapsed() > std::clamp(wish * 1.6, 350., 2500.) || shot->still.elapsed() > 700) launch(n);
}

void Fleet::rescue() {
    if (m_halted || m_total < 0 || m_flying >= m_most || next() >= 0) return;
    // 照现在的速度还要最久的先救
    std::vector<std::pair<double, int>> late;
    for (const auto &[n, part] : m_parts) {
        if (part.shots.size() != 1) continue;
        const auto &shot = *part.shots.front();
        const auto left = lengthOf(n) - part.have;
        const auto spent = std::max<qint64>(1, shot.age.elapsed());
        if (spent < 300) continue;
        const double wait = shot.taken > 0 ? double(left) * double(spent) / double(shot.taken) : 1e7;
        const int other = choose(n);
        if (other < 0 || !Nodes::here) continue;
        if (wait > Nodes::here->guess(m_nodes[other].host, left) * 1.5 + 200) late.emplace_back(-wait, n);
    }
    std::sort(late.begin(), late.end());
    for (const auto &[wait, n] : late) { if (m_flying >= m_most || m_halted) return; launch(n); }
}

void Fleet::forget(int n) {
    const auto it = m_parts.find(n);
    if (it == m_parts.end()) return;
    for (auto &shot : it->second.shots) if (shot->reply) { shot->reply->disconnect(this); shot->reply->abort(); shot->reply->deleteLater(); --m_nodes[shot->node].busy; --m_flying; }
    m_parts.erase(it);
}

void Fleet::launch(int n) {
    const int who = choose(n);
    if (who < 0) return;
    auto &part = m_parts[n];
    auto &node = m_nodes[who];
    const auto shot = std::make_shared<Shot>();
    shot->node = who;
    shot->from = part.have;
    const auto start = qint64(n) * m_piece + part.have, end = qint64(n) * m_piece + lengthOf(n) - 1;
    QNetworkRequest request{QUrl(node.url)};
    // B站的节点不认没写结尾的范围，所以每次都写全
    request.setRawHeader("Range", "bytes=" + QByteArray::number(start) + '-' + QByteArray::number(end));
    request.setRawHeader("Referer", "https://www.bilibili.com/");
    request.setRawHeader("Accept-Encoding", "identity");
    request.setHeader(QNetworkRequest::UserAgentHeader, "Mozilla/5.0 (Windows NT 10.0; Win64; x64)");
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    request.setAttribute(QNetworkRequest::Http2AllowedAttribute, false);
    request.setAttribute(QNetworkRequest::CookieLoadControlAttribute, QNetworkRequest::Manual);
    request.setAttribute(QNetworkRequest::CookieSaveControlAttribute, QNetworkRequest::Manual);
    QHttp1Configuration lanes;
    lanes.setNumberOfConnectionsPerHost(std::clamp(m_most, 2, 64));
    request.setHttp1Configuration(lanes);
    request.setTransferTimeout(8000);
    auto *reply = m_net->get(request);
    shot->reply = reply;
    shot->age.start();
    shot->still.start();
    part.shots.push_back(shot);
    ++node.busy;
    ++m_flying;
    connect(reply, &QNetworkReply::readyRead, this, [this, n, shot] { read(n, shot); });
    connect(reply, &QNetworkReply::finished, this, [this, n, shot] { over(n, shot); });
}

void Fleet::read(int n, const std::shared_ptr<Shot> &shot) {
    auto *reply = shot->reply.data();
    if (!reply || m_halted) return;
    if (shot->first < 0) {
        // 给的范围、总长都要对得上，不然宁可不要
        static const QRegularExpression shape(QStringLiteral("^bytes (\\d+)-(\\d+)/(\\d+)$"));
        const auto match = shape.match(QString::fromLatin1(reply->rawHeader("Content-Range")));
        const auto total = match.captured(3).toLongLong();
        if (reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() != 206 || !match.hasMatch() || match.captured(1).toLongLong() != qint64(n) * m_piece + shot->from || total <= 0 || (m_total >= 0 && total != m_total)) return reply->abort();
        shot->first = shot->age.elapsed();
        if (m_total < 0) {
            m_total = total;
            if (const auto wrong = sized(total); !wrong.isEmpty()) return lost(wrong);
            QMetaObject::invokeMethod(this, &Fleet::pump, Qt::QueuedConnection);
        }
    }
    auto &part = m_parts[n];
    const auto data = reply->readAll();
    shot->still.start();
    // 两个节点一起取的时候，已经有的那段跳过
    const auto at = shot->from + shot->taken, skip = std::max<qint64>(0, part.have - at);
    shot->taken += data.size();
    m_nodes[shot->node].dry = 0;
    if (skip >= data.size()) return;
    const auto size = std::min(data.size() - skip, lengthOf(n) - part.have);
    if (size <= 0) return;
    const auto from = part.have;
    part.have += size;
    got(n, from, data.constData() + skip, size);
}

void Fleet::over(int n, const std::shared_ptr<Shot> &shot) {
    auto *reply = shot->reply.data();
    if (!reply || m_halted) return;
    if (reply->bytesAvailable() && reply->error() == QNetworkReply::NoError) read(n, shot);
    if (m_halted) return;
    reply->deleteLater();
    const auto it = m_parts.find(n);
    if (it == m_parts.end()) return;
    auto &part = it->second;
    std::erase(part.shots, shot);
    auto &node = m_nodes[shot->node];
    --node.busy;
    --m_flying;
    const auto length = lengthOf(n);
    if (shot->first >= 0 && shot->taken > 64 * 1024 && Nodes::here) Nodes::here->good(node.host, shot->first, shot->taken * 1000. / std::max<qint64>(1, shot->age.elapsed() - shot->first));
    if (part.have >= length && m_total >= 0) {
        for (auto &other : part.shots) if (other->reply) { other->reply->disconnect(this); other->reply->abort(); other->reply->deleteLater(); --m_nodes[other->node].busy; --m_flying; }
        node.fails = 0;
        m_parts.erase(it);
        full(n);
        return pump();
    }
    const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    if (m_clock.elapsed() >= node.rest) {
        ++node.fails;
        if (!shot->taken) ++node.dry;
        node.rest = m_clock.elapsed() + (m_patient ? std::min(5000, 400 << std::min(node.fails, 4)) : 250 * std::min(node.fails, 3));
    }
    // 被拒（4xx）是这个地址的事，不算节点慢；断线、超时、5xx 才记一笔
    if (Nodes::here && (status < 400 || status >= 500)) Nodes::here->bad(node.host);
    ++part.fails;
    // 每个节点都连着几轮什么都没给，手上也没有别的在路上
    const int limit = m_patient ? 4 : 2;
    if (std::all_of(m_nodes.begin(), m_nodes.end(), [limit](const Node &one) { return one.dry >= limit; })) {
        halt();
        return lost(status >= 400 ? QStringLiteral("下载服务器返回 HTTP %1").arg(status) : QStringLiteral("下载连接失败"));
    }
    if (m_total < 0) { if (part.shots.empty()) QTimer::singleShot(choose(0) < 0 ? 400 : 0, this, [this] { if (!m_halted && m_total < 0 && !flying(0)) { if (choose(0) < 0) m_nodes.front().rest = 0; launch(0); } }); return; }
    pump();
}
