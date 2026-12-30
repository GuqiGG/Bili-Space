#include "danmaku.h"
#include "account.h"
#include "video.h"
#include "open/plugins.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QFontDatabase>
#include <QFontMetricsF>
#include <QJsonArray>
#include <QJsonDocument>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QQmlEngine>
#include <QRegularExpression>
#include <QPainter>
#include <QPainterPath>
#include <QQuickWindow>
#include <QSGImageNode>
#include <QThreadPool>
#include <QTimer>
#include <QVarLengthArray>
#include <algorithm>
#include <cmath>

// ---------- 解析

namespace {
struct Reader {
    const uchar *at, *end;
    bool good = true;
    quint64 varint() {
        quint64 out = 0;
        for (int shift = 0; at < end && shift < 64; shift += 7) {
            const auto byte = *at++;
            out |= quint64(byte & 0x7F) << shift;
            if (!(byte & 0x80)) return out;
        }
        good = false;
        return 0;
    }
    QByteArrayView bytes() {
        const auto size = varint();
        if (!good || size > quint64(end - at)) { good = false; return {}; }
        const QByteArrayView out(at, qsizetype(size));
        at += size;
        return out;
    }
    void skip(int wire) {
        if (wire == 0) varint();
        else if (wire == 2) bytes();
        else if ((wire == 5 || wire == 1) && end - at >= (wire == 5 ? 4 : 8)) at += wire == 5 ? 4 : 8;
        else good = false;
    }
};
}

QList<DanmakuLayer::Comment> DanmakuLayer::parse(const QByteArray &data) {
    QList<Comment> out;
    Reader all{reinterpret_cast<const uchar *>(data.constData()), reinterpret_cast<const uchar *>(data.constData()) + data.size()};
    while (all.good && all.at < all.end) {
        const auto tag = all.varint();
        if (tag != (1 << 3 | 2)) { all.skip(int(tag & 7)); continue; }
        const auto body = all.bytes();
        Reader one{reinterpret_cast<const uchar *>(body.data()), reinterpret_cast<const uchar *>(body.data()) + body.size()};
        Comment comment;
        while (one.good && one.at < one.end) {
            const auto field = one.varint();
            const int number = int(field >> 3), wire = int(field & 7);
            if (wire == 0) {
                const auto value = one.varint();
                if (number == 1) comment.id = qint64(value);
                else if (number == 2) comment.at = double(value) / 1000;
                else if (number == 3) comment.mode = int(value);
                else if (number == 4) comment.size = int(value);
                else if (number == 5) comment.color = QColor::fromRgb(QRgb(value & 0xFFFFFF));
                else if (number == 8) comment.sent = qint64(value);
            } else if (wire == 2) {
                const auto text = one.bytes();
                if (number == 6) comment.user = QString::fromUtf8(text);
                else if (number == 7) comment.text = QString::fromUtf8(text);
            } else one.skip(wire);
        }
        if (one.good && !comment.text.trimmed().isEmpty()) out << comment;
    }
    return out;
}

// ---------- 设置

DanmakuLayer::DanmakuLayer(QQuickItem *parent) : QQuickItem(parent) {
    setFlag(ItemHasContents);
    setClip(true);
}

void DanmakuLayer::setVideo(VideoView *video) {
    if (video == m_video) return;
    m_video = video;
    emit videoChanged();
    restart();
}

template<class T> static bool change(T &mine, const T &value) {
    if (mine == value) return false;
    mine = value;
    return true;
}
void DanmakuLayer::setOn(bool on) { if (change(m_on, on)) { emit styleChanged(); restart(); } }
void DanmakuLayer::setSize(double size) { if (change(m_size, qBound(.3, size, 2.5))) { emit styleChanged(); restart(); } }
void DanmakuLayer::setArea(double area) { if (change(m_area, qBound(.05, area, 1.))) { emit styleChanged(); restart(); } }
void DanmakuLayer::setPace(double pace) { if (change(m_pace, qBound(.2, pace, 4.))) { emit styleChanged(); restart(); } }
void DanmakuLayer::setDensity(int density) { if (change(m_density, qBound(0, density, 2))) { emit styleChanged(); restart(); } }
void DanmakuLayer::setEdge(int edge) { if (change(m_edge, qBound(0, edge, 2))) { emit styleChanged(); restart(); } }
void DanmakuLayer::setHidden(const QStringList &hidden) { if (change(m_hidden, hidden)) { emit styleChanged(); restart(); } }

void DanmakuLayer::setFace(const QString &face) { if (!face.isEmpty() && change(m_face, face)) { emit styleChanged(); restart(); } }
void DanmakuLayer::setWords(const QStringList &words) {
    if (!change(m_words, words)) return;
    m_rules.clear();
    for (const auto &word : m_words) {
        const bool rule = word.size() > 2 && word.startsWith('/') && word.endsWith('/');
        const QRegularExpression one(rule ? word.mid(1, word.size() - 2) : QRegularExpression::escape(word), QRegularExpression::CaseInsensitiveOption);
        if (one.isValid() && !word.trimmed().isEmpty()) m_rules << one;
    }
    emit styleChanged();
    restart();
}
void DanmakuLayer::setHeavy(bool heavy) { if (change(m_heavy, heavy)) { emit styleChanged(); restart(); } }
void DanmakuLayer::setFitted(bool fitted) { if (change(m_fitted, fitted)) { emit styleChanged(); restart(); } }
void DanmakuLayer::setSpared(bool spared) { if (change(m_spared, spared)) { emit styleChanged(); restart(); } }
void DanmakuLayer::setSynced(bool synced) { if (change(m_synced, synced)) { emit styleChanged(); restart(); } }

void DanmakuLayer::itemChange(ItemChange change, const ItemChangeData &value) {
    if (change == ItemSceneChange) {
        disconnect(m_frame);
        if (value.window) {
            m_frame = connect(value.window, &QQuickWindow::afterAnimating, this, &DanmakuLayer::tick);
            // 画好的图留在原来的窗口了，在新窗口里重新画
            QMetaObject::invokeMethod(this, &DanmakuLayer::restart, Qt::QueuedConnection);
        }
    }
    QQuickItem::itemChange(change, value);
}

void DanmakuLayer::geometryChange(const QRectF &now, const QRectF &before) {
    QQuickItem::geometryChange(now, before);
    if (now.size() != before.size()) restart();
}

// ---------- 数据

void DanmakuLayer::clear() {
    ++m_passes;
    ++m_turn;
    m_live.clear();
    m_passing.clear();
    m_all.clear();
    m_ids.clear();
    m_segments.clear();
    m_flying = 0;
    m_aid.clear();
    m_cid.clear();
    m_day.clear();
    m_clock = -1;
    emit countChanged();
    update();
}

void DanmakuLayer::load(const QString &aid, const QString &cid) {
    clear();
    m_aid = aid;
    m_cid = cid;
    extra();
}

void DanmakuLayer::recall(const QString &day) {
    if (day == m_day || m_cid.isEmpty() || !account) return;
    const auto aid = m_aid, cid = m_cid;
    if (day.isEmpty()) return load(aid, cid);
    account->api().fetch("api", "/x/v2/dm/web/history/seg.so", {{"type", "1"}, {"oid", cid}, {"date", day}}, [this, day, aid, cid, turn = m_turn, alive = QPointer(this)](const QByteArray &data, const QString &error) {
        if (!alive || turn != m_turn) return;
        // 出错时给的是 JSON，不是弹幕
        if (!error.isEmpty() || data.startsWith('{')) return emit failed(error.isEmpty() ? QStringLiteral("获取失败") : error);
        load(aid, cid);
        m_day = day;
        for (const auto &comment : bent(parse(data))) m_all << std::make_shared<Comment>(comment);
        std::stable_sort(m_all.begin(), m_all.end(), [](const auto &a, const auto &b) { return a->at < b->at; });
        emit countChanged();
    });
}

// 插件想改弹幕：整段给它看一遍，回来的按编号对上，没回来的就是不要了
QList<DanmakuLayer::Comment> DanmakuLayer::bent(const QList<Comment> &all) {
    if (!Plugins::here || !Plugins::here->wrapped("danmaku") || all.isEmpty()) return all;
    QVariantList plain;
    for (qsizetype i = 0; i < all.size(); ++i) plain << QVariantMap{{"n", int(i)}, {"time", all[i].at}, {"text", all[i].text}, {"mode", all[i].mode}, {"color", all[i].color.name()}, {"size", all[i].size}};
    QList<Comment> out;
    for (const auto &item : Plugins::here->through("danmaku", plain).toList()) {
        const auto one = item.toMap();
        const int n = one.value("n", -1).toInt();
        if (n < 0 || n >= all.size()) continue;
        auto comment = all[n];
        comment.text = one["text"].toString().left(300);
        comment.at = std::max(0., one["time"].toDouble());
        if (const int mode = one["mode"].toInt(); mode >= 1 && mode <= 7) comment.mode = mode;
        if (const QColor color(one["color"].toString()); color.isValid()) comment.color = color;
        comment.size = std::clamp(one["size"].toInt(), 12, 64);
        if (!comment.text.isEmpty()) out << comment;
    }
    return out;
}

void DanmakuLayer::take(const QByteArray &data) {
    for (const auto &comment : bent(parse(data)))
        if (!m_ids.contains(comment.id)) {
            m_ids << comment.id;
            m_all << std::make_shared<Comment>(comment);
        }
    std::stable_sort(m_all.begin(), m_all.end(), [](const auto &a, const auto &b) { return a->at < b->at; });
    emit countChanged();
    restart();
}

// 有的视频把做得很复杂的高级弹幕单独放成几个文件，地址在总览的第 6 项里，格式和普通弹幕一样
void DanmakuLayer::extra() {
    if (!account || m_cid.isEmpty() || m_aid.isEmpty()) return;
    account->api().fetch("api", "/x/v2/dm/web/view", {{"type", "1"}, {"oid", m_cid}, {"pid", m_aid}}, [this, turn = m_turn, alive = QPointer(this)](const QByteArray &data, const QString &error) {
        if (!alive || turn != m_turn || !error.isEmpty() || data.startsWith('{')) return;
        const auto *from = reinterpret_cast<const uchar *>(data.constData());
        Reader all{from, from + data.size()};
        QStringList files;
        while (all.good && all.at < all.end) {
            const auto tag = all.varint();
            if (tag != (6 << 3 | 2)) { all.skip(int(tag & 7)); continue; }
            files << QString::fromUtf8(all.bytes().toByteArray());
        }
        static auto *net = new QNetworkAccessManager(qApp);
        for (const auto &file : files.mid(0, 20)) {
            QUrl url(file.startsWith("//") ? "https:" + file : file);
            const bool local = !Api::mirror.isEmpty() && url.host() == Api::mirror.host();
            if (!local) { if (!url.host().endsWith(".hdslb.com")) continue; url.setScheme("https"); }
            auto *reply = net->get(QNetworkRequest(url));
            connect(reply, &QNetworkReply::finished, this, [this, reply, turn] {
                reply->deleteLater();
                if (turn == m_turn && m_day.isEmpty() && reply->error() == QNetworkReply::NoError) take(reply->readAll());
            });
        }
    });
}

// 六分钟一段，放到哪里要到哪里，快到下一段时提前要
void DanmakuLayer::need(int segment) {
    if (!account || m_cid.isEmpty() || !m_day.isEmpty() || segment < 1 || m_segments.contains(segment)) return;
    m_segments << segment;
    ++m_flying;
    account->api().fetch("api", "/x/v2/dm/web/seg.so", {{"type", "1"}, {"oid", m_cid}, {"pid", m_aid}, {"segment_index", QString::number(segment)}}, [this, segment, turn = m_turn, alive = QPointer(this)](const QByteArray &data, const QString &error) {
        if (!alive || turn != m_turn) return;
        --m_flying;
        // 没拿到：过几秒放到这里时再要一次
        if (!error.isEmpty()) return QTimer::singleShot(5000, this, [this, segment, turn] { if (turn == m_turn) m_segments.remove(segment); });
        take(data);
    });
}

void DanmakuLayer::whole(double duration) {
    for (int n = 1; n <= std::min(60, int(duration / 360) + 1); ++n) need(n);
}

void DanmakuLayer::add(const QString &text, int mode, int size, const QColor &color) {
    auto comment = std::make_shared<Comment>();
    comment->id = -qint64(++m_key);
    comment->at = m_clock;
    comment->mode = mode;
    comment->size = size;
    comment->color = color;
    comment->text = text;
    comment->mine = true;
    comment->sent = QDateTime::currentSecsSinceEpoch();
    const auto at = std::upper_bound(m_all.begin(), m_all.end(), comment, [](const auto &a, const auto &b) { return a->at < b->at; });
    m_all.insert(at, comment);
    emit countChanged();
    if (m_on && m_clock >= 0) spawn(*comment, m_clock);
}

// 一行拆成一段字、一张表情图、一段字……
struct Piece { QString text; QImage face; };
static QList<Piece> piecesOf(const QString &line, const QHash<QString, QImage> &faces) {
    if (faces.isEmpty()) return {{line, {}}};
    QList<Piece> out;
    qsizetype from = 0;
    static const QRegularExpression bracket(QStringLiteral("\\[[^\\[\\]]{1,12}\\]"));
    for (const auto &hit : bracket.globalMatch(line)) {
        const auto face = faces.value(hit.captured());
        if (face.isNull()) continue;
        if (hit.capturedStart() > from) out << Piece{line.mid(from, hit.capturedStart() - from), {}};
        out << Piece{{}, face};
        from = hit.capturedEnd();
    }
    if (from < line.size() || out.isEmpty()) out << Piece{line.mid(from), {}};
    return out;
}
// 表情图和一行字一样高，左右各留一点
static double faceWide(const QImage &face, double high) { return high * face.width() / qMax(1, face.height()) + high * .1; }

// 带小表情的：图下好了再放出来，下过的留着
void DanmakuLayer::popWith(const QString &text, int mode, int size, const QColor &color, const QVariantMap &faces) {
    if (!m_on || m_clock < 0) return;
    auto *engine = qmlEngine(this);
    auto left = std::make_shared<int>(1);
    const auto go = [this, text, mode, size, color, faces, left, turn = m_passes] {
        if (--*left > 0 || turn != m_passes) return;
        QHash<QString, QImage> have;
        for (auto it = faces.begin(); it != faces.end(); ++it)
            if (const auto face = m_faces.value(it.value().toString()); !face.isNull()) have[it.key()] = face;
        pop(text, mode, size, color, have);
    };
    for (const auto &one : faces) {
        const auto address = one.toString();
        if (!engine || m_faces.contains(address)) continue;
        ++*left;
        QNetworkRequest request{QUrl(address)};
        request.setTransferTimeout(3000);
        request.setAttribute(QNetworkRequest::CacheLoadControlAttribute, QNetworkRequest::PreferCache);
        auto *reply = engine->networkAccessManager()->get(request);
        connect(reply, &QNetworkReply::finished, this, [this, reply, address, go] {
            reply->deleteLater();
            QImage face;
            if (reply->error() == QNetworkReply::NoError && face.loadFromData(reply->readAll())) {
                if (face.height() > 128) face = face.scaledToHeight(128, Qt::SmoothTransformation);
                if (m_faces.size() > 400) m_faces.clear();
                m_faces[address] = face;
            }
            go();
        });
    }
    go();
}

void DanmakuLayer::pop(const QString &text, int mode, int size, const QColor &color, const QHash<QString, QImage> &faces) {
    if (!m_on || m_clock < 0) return;
    auto comment = std::make_shared<Comment>();
    comment->id = -qint64(++m_key);
    comment->at = m_clock;
    comment->mode = mode;
    comment->size = size;
    comment->color = color;
    comment->text = text;
    comment->faces = faces;
    // 屏幕上的那些还指着它，留最近的一千条，比屏幕上最多能有的多一倍
    m_passing.push_back(comment);
    if (m_passing.size() > 1000) m_passing.pop_front();
    spawn(*comment, m_clock);
}

QVariantList DanmakuLayer::list() const {
    QVariantList out;
    for (const auto &comment : m_all) out << QVariantMap{{"at", comment->at}, {"text", comment->text}, {"mode", comment->mode}, {"sent", comment->sent}};
    return out;
}

QVariantList DanmakuLayer::codes() const {
    QVariantList out;
    for (const auto &comment : m_all)
        if (comment->mode == 9) out << QVariantMap{{"id", QString::number(comment->id)}, {"at", comment->at}, {"text", comment->text}};
    return out;
}

// ---------- 排队和移动

bool DanmakuLayer::wanted(const Comment &comment) const {
    if (comment.mode < 1 || comment.mode > 7) return false;
    if (!comment.mine)
        for (const auto &rule : m_rules)
            if (rule.match(comment.text).hasMatch()) return false;
    const auto kind = comment.mode == 7 ? QStringLiteral("special") : comment.mode == 5 || comment.mode == 4 ? QStringLiteral("fixed") : QStringLiteral("scroll");
    return !m_hidden.contains(kind) && !(m_hidden.contains(QStringLiteral("color")) && comment.color != Qt::white);
}

// 字号跟着画面宽度走。旧版量到的：787 宽时，25 号字是 18.57 像素
double DanmakuLayer::fontPixels(const Comment &comment) const { return qBound(8., comment.size * m_size * (m_fitted ? width() : 787) / 1060, 120.); }

// 四边留给影子的空
static constexpr double PAD = 4;
// 网页的行高是字号的 1.125 倍
static constexpr double LINE = 1.125;

static QStringList linesOf(const QString &text) { return QString(text).replace(QStringLiteral("/n"), QStringLiteral("\n")).split('\n').mid(0, 12); }

DanmakuLayer::Brush DanmakuLayer::brush(const Comment &comment, const QString &text, double pixels, QSizeF *size) const {
    // 按两倍精度画：横着移动时总停在半个像素上，一倍的图会糊
    double scale = (window() ? window()->effectiveDevicePixelRatio() : 1) * 2;
    QFont font(QStringList{m_face, QStringLiteral("SimHei"), QStringLiteral("Microsoft JhengHei"), QStringLiteral("Microsoft YaHei UI"), QStringLiteral("Segoe UI Emoji")});
    font.setPixelSize(100);
    font.setHintingPreference(QFont::PreferNoHinting);
    // 有真粗体的字体用真的；没有的（黑体、宋体）照浏览器的办法描一圈：字号 9 时描 1/24，36 以上描 1/32
    static QHash<QString, bool> known;
    if (!known.contains(m_face)) known[m_face] = QFontDatabase::styles(m_face).join(' ').contains(QStringLiteral("Bold"), Qt::CaseInsensitive);
    const bool real = m_heavy && known[m_face];
    font.setBold(real);
    const double thin = qBound(0., (pixels - 9) / 27, 1.);
    const double stroke = m_heavy && !real ? pixels * (1 / 24. + (1 / 32. - 1 / 24.) * thin) : 0;
    const QFontMetricsF metrics(font);
    const auto lines = linesOf(text);
    double wide = 0;
    for (const auto &line : lines) {
        double one = 0;
        for (const auto &piece : piecesOf(line, comment.faces)) one += piece.face.isNull() ? metrics.horizontalAdvance(piece.text) * pixels / 100 : faceWide(piece.face, pixels * LINE);
        wide = qMax(wide, one);
    }
    const double w = wide + 2 * PAD, h = pixels * LINE * double(lines.size()) + 2 * PAD;
    scale = qMin(scale, qMin(8000 / w, 4000 / h));
    const QSize image(qMax(1, int(std::ceil(w * scale))), qMax(1, int(std::ceil(h * scale))));
    font.setPixelSize(qMax(1, qRound(pixels * scale)));
    *size = QSizeF(image) / scale;
    return {text, comment.color, font, pixels, scale, stroke, m_edge, comment.mine, image, comment.faces};
}

// 高斯模糊一层透明度，两趟
static void soften(QImage &mask, double sigma) {
    const int reach = qMax(1, int(std::ceil(sigma * 2.5)));
    QVarLengthArray<int, 32> weight(reach + 1);
    double sum = 0;
    for (int i = 0; i <= reach; ++i) sum += std::exp(-i * i / (2 * sigma * sigma)) * (i ? 2 : 1);
    for (int i = 0; i <= reach; ++i) weight[i] = qRound(std::exp(-i * i / (2 * sigma * sigma)) / sum * 65536);
    const int w = mask.width(), h = mask.height();
    QImage half(w, h, QImage::Format_Alpha8);
    for (int y = 0; y < h; ++y) {
        const auto *in = mask.constScanLine(y);
        auto *out = half.scanLine(y);
        for (int x = 0; x < w; ++x) {
            int all = in[x] * weight[0];
            for (int i = 1; i <= reach; ++i) all += ((x >= i ? in[x - i] : 0) + (x + i < w ? in[x + i] : 0)) * weight[i];
            out[x] = uchar(qMin(255, all >> 16));
        }
    }
    const auto stride = half.bytesPerLine();
    const auto *base = half.constBits();
    for (int y = 0; y < h; ++y) {
        auto *out = mask.scanLine(y);
        for (int x = 0; x < w; ++x) {
            const auto *in = base + y * stride + x;
            int all = in[0] * weight[0];
            for (int i = 1; i <= reach; ++i) all += ((y >= i ? in[-i * stride] : 0) + (y + i < h ? in[i * stride] : 0)) * weight[i];
            out[x] = uchar(qMin(255, all >> 16));
        }
    }
}

QImage DanmakuLayer::draw(const Brush &brush) {
    const double k = brush.scale;
    QImage words(brush.size, QImage::Format_ARGB32_Premultiplied);
    words.fill(Qt::transparent);
    // 表情图不加描边，最后再贴
    struct Sticker { QRectF at; QImage face; };
    QList<Sticker> stickers;
    const auto lines = linesOf(brush.text);
    {
        QPainter painter(&words);
        painter.setRenderHints(QPainter::Antialiasing | QPainter::TextAntialiasing);
        painter.setFont(brush.font);
        painter.setPen(brush.ink);
        const QFontMetricsF metrics(brush.font);
        const double high = brush.pixels * LINE * k, lift = (high - metrics.ascent() - metrics.descent()) / 2 + metrics.ascent();
        for (qsizetype i = 0; i < lines.size(); ++i) {
            double x = PAD * k;
            for (const auto &piece : piecesOf(lines[i], brush.faces)) {
                if (!piece.face.isNull()) {
                    const double wide = faceWide(piece.face, high);
                    stickers << Sticker{QRectF(x + high * .05, PAD * k + high * double(i), wide - high * .1, high), piece.face};
                    x += wide;
                    continue;
                }
                const QPointF at(x, PAD * k + high * double(i) + lift);
                painter.drawText(at, piece.text);
                if (brush.stroke > 0) {
                    QPainterPath path;
                    path.addText(at, brush.font, piece.text);
                    painter.strokePath(path, QPen(brush.ink, brush.stroke * k, Qt::SolidLine, Qt::FlatCap, Qt::MiterJoin));
                }
                x += metrics.horizontalAdvance(piece.text);
            }
        }
    }
    // 三种描边就是网页的三种 text-shadow：偏移和模糊半径，单位是网页像素
    struct Shade { double x, y, blur; };
    const QList<Shade> shades = brush.edge == 0 ? QList<Shade>{{1, 0, 1}, {0, 1, 1}, {0, -1, 1}, {-1, 0, 1}} : brush.edge == 1 ? QList<Shade>{{0, 0, 1}, {0, 0, 1}, {0, 0, 1}} : QList<Shade>{{1, 1, 2}, {0, 0, 1}};
    const QImage flat = words.convertToFormat(QImage::Format_Alpha8);
    QHash<int, QImage> soft;
    QImage under(brush.size, QImage::Format_ARGB32_Premultiplied);
    under.fill(Qt::transparent);
    // 深色的字用白边，不然看不见
    const QColor rim = brush.ink.lightness() < 40 ? Qt::white : Qt::black;
    QPainter painter(&under);
    for (const auto &shade : shades) {
        const int kind = int(shade.blur);
        if (!soft.contains(kind)) {
            QImage mask = flat;
            soften(mask, shade.blur / 2 * k);
            QImage color(brush.size, QImage::Format_ARGB32_Premultiplied);
            color.fill(rim);
            QPainter cut(&color);
            cut.setCompositionMode(QPainter::CompositionMode_DestinationIn);
            cut.drawImage(0, 0, mask);
            cut.end();
            soft[kind] = color;
        }
        painter.drawImage(QPointF(shade.x * k, shade.y * k), soft[kind]);
    }
    painter.drawImage(0, 0, words);
    painter.setRenderHint(QPainter::SmoothPixmapTransform);
    for (const auto &one : stickers) painter.drawImage(one.at, one.face);
    if (brush.mine) {
        painter.setPen(QPen(brush.ink, k));
        painter.drawRect(QRectF(k, k, under.width() - 2 * k, under.height() - 2 * k));
    }
    return under;
}

// 在后台画，画好再放上去：拖进度时一下子有几十条，不能让界面等
void DanmakuLayer::paint(quint64 key, const Brush &brush) {
    QThreadPool::globalInstance()->start([key, brush, alive = QPointer(this)] {
        const auto image = draw(brush);
        QMetaObject::invokeMethod(QCoreApplication::instance(), [key, image, alive] {
            if (!alive) return;
            for (auto &live : alive->m_live)
                if (live.key == key) { live.image = image; alive->update(); return; }
        }, Qt::QueuedConnection);
    });
}

// 高级弹幕：正文是一个 JSON 数组，依次是 x、y、透明度、时长、文字、z 转角、y 转角、终点 x、终点 y、移动毫秒、停留毫秒、描边
std::shared_ptr<const DanmakuLayer::Path> DanmakuLayer::chart(const QString &text) {
    const auto list = QJsonDocument::fromJson(text.toUtf8()).array();
    if (list.size() < 5) return nullptr;
    const auto number = [&](int i, double other) {
        if (i >= list.size()) return other;
        bool ok = false;
        const double value = list[i].isDouble() ? list[i].toDouble() : list[i].toString().toDouble(&ok);
        return list[i].isDouble() || ok ? value : other;
    };
    const auto fade = list[2].toVariant().toString().split('-');
    auto path = std::make_shared<Path>();
    path->x = number(0, 0);
    path->y = number(1, 0);
    path->from = qBound(0., fade.value(0).toDouble(), 1.);
    path->to = fade.size() > 1 ? qBound(0., fade[1].toDouble(), 1.) : path->from;
    path->life = qBound(.1, number(3, 4), 60.);
    path->text = list[4].toString();
    path->turn = number(5, 0);
    path->tilt = number(6, 0);
    path->toX = number(7, path->x);
    path->toY = number(8, path->y);
    path->move = number(9, path->life * 1000) / 1000;
    path->wait = number(10, 0) / 1000;
    path->rim = list.size() < 12 || list[11].toVariant().toString() != "false";
    if (path->text.trimmed().isEmpty()) return nullptr;
    return path;
}

double DanmakuLayer::placeAt(const Live &live, double now) const {
    const auto mode = live.comment->mode;
    if (mode == 4 || mode == 5) return (width() - live.size.width()) / 2;
    const double wide = live.size.width() - 2 * PAD, gone = (now - live.start) / live.life * (width() + wide + 50);
    return (mode == 6 ? gone - wide : width() - gone) - PAD;
}

void DanmakuLayer::spawn(const Comment &comment, double now) {
    if (m_live.size() > 400 || !wanted(comment)) return;
    Live live{&comment, {}, {}, comment.at, 0, 0, ++m_key, {}};
    if (comment.mode == 7) {
        live.path = chart(comment.text);
        if (!live.path || now > live.start + (live.life = live.path->life)) return;
        auto look = brush(comment, live.path->text, qBound(4., comment.size * width() / 1060, 200.), &live.size);
        if (!live.path->rim) look.edge = 1;
        m_live << live;
        return paint(live.key, look);
    }
    const auto look = brush(comment, comment.text, fontPixels(comment), &live.size);
    const bool still = comment.mode == 4 || comment.mode == 5;
    // 旧版量到的速度：一条大约 7.4 秒走完全程，和长短无关
    live.life = still ? 4 / qMax(.5, m_pace) : 7.4 / m_pace;
    // 不跟着倍数走：两倍速时一条在屏幕上还是待那么久
    if (!m_synced && m_video) live.life *= m_video->speed();
    if (now > live.start + live.life) return;

    // 找一条放得下的轨道
    const double lane = live.size.height() - 2 * PAD, room = height() * (m_spared ? .85 : 1);
    const int lanes = qMax(1, int((qMin(room, height() * m_area) - 4) / qMax(1., lane)));
    QList<double> until(lanes, -1);
    for (const auto &other : std::as_const(m_live)) {
        if (other.path) continue;
        const bool otherStill = other.comment->mode == 4 || other.comment->mode == 5;
        if (still != otherStill || (still ? other.comment->mode != comment.mode : (other.comment->mode == 6) != (comment.mode == 6))) continue;
        double free;
        if (still) free = other.start + other.life;
        else {
            // 前一条的尾巴要先进来，而且不能在走完之前被追上
            const double speed = (width() + other.size.width() + 50) / other.life, mine = (width() + live.size.width() + 50) / live.life;
            free = other.start + (other.size.width() + 16) / speed;
            if (mine > speed) free = qMax(free, other.start + other.life - width() / mine);
        }
        // 轨道数按各自的高度算，大字会占好几条
        const int from = qBound(0, int(other.lane * (other.size.height() - 2 * PAD) / qMax(1., lane)), lanes - 1), to = qBound(from, int(((other.lane + 1) * (other.size.height() - 2 * PAD) - 1) / qMax(1., lane)), lanes - 1);
        for (int i = from; i <= to; ++i) until[i] = qMax(until[i], free);
    }
    int best = -1;
    for (int i = 0; i < lanes; ++i)
        if (until[i] <= live.start) { best = i; break; }
    if (best < 0) {
        // 没有空轨道：正常模式丢掉，较多和重叠就叠上去（自己发的一定显示）
        if (m_density == 0 && !comment.mine) return;
        if (m_density == 1 && m_live.size() > lanes * 6) return;
        best = int(std::min_element(until.begin(), until.end()) - until.begin());
    }
    live.lane = best;
    m_live << live;
    paint(live.key, look);
}

// 从现在这一刻重新摆：拖了进度、改了设置、窗口变了
void DanmakuLayer::restart() {
    m_live.clear();
    if (m_video && m_on && m_clock >= 0 && width() > 10 && height() > 10) {
        const double from = m_clock - 7.4 / m_pace * (m_synced ? 1 : qMax(1., m_video->speed()));
        for (const auto &comment : std::as_const(m_all)) {
            if (comment->at > m_clock) break;
            if (comment->at >= from) spawn(*comment, m_clock);
        }
    }
    update();
}

void DanmakuLayer::tick() {
    if (!m_video || !isVisible() || (m_cid.isEmpty() && !m_streaming)) return;
    const double truth = m_video->clock(), before = m_clock;
    const double gap = m_step.isValid() ? m_step.nsecsElapsed() / 1e9 : 0;
    m_step.start();
    const bool moving = !m_video->paused() && !m_video->waiting() && !m_video->ended();
    // 视频报的时间会抖几毫秒，直接用会看着一颤一颤的。自己走表，再慢慢往它靠
    double now = moving && before >= 0 ? before + gap * m_video->speed() : truth;
    const bool jumped = before < 0 || std::abs(truth - now) > .35;
    now = jumped ? truth : now + (truth - now) * .03;
    m_clock = now;
    const int segment = int(now / 360) + 1;
    if (!m_streaming) need(segment);
    if (!m_streaming && now - (segment - 1) * 360 > 300 && now + 60 < m_video->duration()) need(segment + 1);
    if (!m_on) return;
    if (jumped) return restart();
    if (now <= before) return;
    bool any = !m_live.isEmpty();
    const auto first = std::upper_bound(m_all.cbegin(), m_all.cend(), before, [](double at, const auto &comment) { return at < comment->at; });
    for (auto it = first; it != m_all.cend() && (*it)->at <= now; ++it)
        if (!(*it)->mine) { spawn(**it, now); any = true; }
    m_live.removeIf([now](const Live &live) { return now > live.start + live.life; });
    if (any) update();
}

// ---------- 画

class DanmakuNode : public QSGTransformNode {
public:
    QSGOpacityNode *fade = nullptr;
    quint64 key = 0;
};

QSGNode *DanmakuLayer::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    auto *root = old ? old : new QSGNode;
    QHash<quint64, DanmakuNode *> have;
    for (auto *node = root->firstChild(); node;) {
        auto *next = node->nextSibling();
        auto *mine = static_cast<DanmakuNode *>(node);
        have.insert(mine->key, mine);
        node = next;
    }
    const double dpr = window()->effectiveDevicePixelRatio();
    for (auto &live : m_live) {
        auto *node = have.take(live.key);
        if (!node && live.image.isNull()) continue;
        if (!node) {
            node = new DanmakuNode;
            node->key = live.key;
            auto *image = window()->createImageNode();
            image->setOwnsTexture(true);
            image->setTexture(window()->createTextureFromImage(live.image, QQuickWindow::TextureHasAlphaChannel));
            image->setFiltering(QSGTexture::Linear);
            image->setRect(QRectF(QPointF(), live.size));
            image->setFlag(QSGNode::OwnedByParent);
            node->fade = new QSGOpacityNode;
            node->fade->setFlag(QSGNode::OwnedByParent);
            node->fade->appendChildNode(image);
            node->appendChildNode(node->fade);
            root->appendChildNode(node);
            live.image = {};
        }
        QMatrix4x4 matrix;
        if (live.path) {
            const auto &path = *live.path;
            const double gone = m_clock - live.start, step = path.move > 0 ? qBound(0., (gone - path.wait) / path.move, 1.) : 1;
            // 小于 1 的是比例，大的是老播放器 682 宽时的像素
            const auto real = [](double value, double all, double old) { return value < 1 && value > -1 ? value * all : value * all / old; };
            const double x = real(path.x, width(), 682), y = real(path.y, height(), 438);
            matrix.translate(float(x + (real(path.toX, width(), 682) - x) * step - PAD), float(y + (real(path.toY, height(), 438) - y) * step - PAD));
            matrix.rotate(float(path.turn), 0, 0, 1);
            matrix.scale(float(std::cos(path.tilt * M_PI / 180)), 1);
            node->fade->setOpacity(path.from + (path.to - path.from) * qBound(0., gone / path.life, 1.));
        } else {
            const double high = live.size.height() - 2 * PAD;
            const double y = (live.comment->mode == 4 ? height() * (m_spared ? .85 : 1) - 4 - (live.lane + 1) * high : 4 + live.lane * high) - PAD;
            // 竖着对齐到像素，字才清楚；横着要平滑，不对齐
            matrix.translate(float(placeAt(live, m_clock)), float(std::round(y * dpr) / dpr));
        }
        node->setMatrix(matrix);
    }
    for (auto *node : std::as_const(have)) {
        root->removeChildNode(node);
        delete node;
    }
    return root;
}
