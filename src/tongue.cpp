#include "tongue.h"

#include "prefs.h"

#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <algorithm>
#include <cmath>
#ifdef Q_OS_WIN
#define NOMINMAX
#include <windows.h>
#endif

static bool han(QChar c) { return (c.unicode() >= 0x3400 && c.unicode() <= 0x9fff) || (c.unicode() >= 0xf900 && c.unicode() <= 0xfaff); }
static int count(QStringView text) { return int(std::count_if(text.begin(), text.end(), han)); }
static bool traditional(const QString &language) { return language == "zh-TW" || language == "zh-HK" || language == "yue"; }

Tongue::Tongue(Prefs *prefs, QObject *parent) : QObject(parent), m_prefs(prefs) {
    self = this;
    connect(prefs, &QQmlPropertyMap::valueChanged, this, [this](const QString &key) { if (key == "language") follow(); });
    follow();
}

Tongue::Book Tongue::open(const QString &language) {
    Book book;
    // extra 是重制版新加的话，和旧版那一份合在一起
    for (const auto &name : {language, language + "-extra"}) {
        QFile file(":/qt/qml/BiliSpace/assets/i18n/" + name + ".json");
        if (!file.open(QIODevice::ReadOnly)) continue;
        const auto all = QJsonDocument::fromJson(file.readAll()).object();
        for (auto it = all.begin(); it != all.end(); ++it)
            if (const auto to = it.value().toString(); !to.isEmpty() && to != it.key()) book.words.insert(it.key(), to);
    }
    auto keys = book.words.keys();
    std::sort(keys.begin(), keys.end(), [](const QString &a, const QString &b) { return a.size() > b.size(); });
    for (auto &key : keys) key = QRegularExpression::escape(key);
    if (!keys.isEmpty()) {
        book.pattern.setPattern(keys.join('|'));
        book.pattern.optimize();
    }
    return book;
}

QString Tongue::turn(const Book &book, const QString &text) {
    if (book.words.isEmpty()) return {};
    const auto key = text.trimmed();
    if (const auto it = book.words.find(key); it != book.words.end()) return QString(text).replace(key, *it);
    // 太长的多半是别人写的，不拼
    if (text.size() > 120) return {};
    QString out;
    qsizetype from = 0;
    int known = 0;
    for (auto it = book.pattern.globalMatch(text); it.hasNext();) {
        const auto hit = it.next();
        out += QStringView(text).mid(from, hit.capturedStart() - from);
        out += book.words.value(hit.captured());
        known += count(hit.capturedView());
        from = hit.capturedEnd();
    }
    return known == count(text) ? out + QStringView(text).mid(from) : QString();
}

// 12.3万 → 123K，1.2亿 → 120M。日文、韩文和中文一样用万、亿
static QString numbers(const QString &text) {
    static const QRegularExpression big("(\\d+(?:\\.\\d+)?)([万亿])");
    QString out;
    qsizetype from = 0;
    for (auto it = big.globalMatch(text); it.hasNext();) {
        const auto hit = it.next();
        const double n = hit.captured(1).toDouble() * (hit.captured(2) == QStringLiteral("万") ? 1e4 : 1e8);
        const auto [part, unit] = n >= 1e9 ? std::pair(n / 1e9, "B") : n >= 1e6 ? std::pair(n / 1e6, "M") : std::pair(n / 1e3, "K");
        out += QStringView(text).mid(from, hit.capturedStart() - from);
        out += QString::number(part, 'f', part < 100 && std::fmod(part * 10, 10) >= .5 ? 1 : 0) + QLatin1String(unit);
        from = hit.capturedEnd();
    }
    return from ? out + QStringView(text).mid(from) : text;
}

QString Tongue::say(const QString &source) const {
    if (!m_on || !count(source)) return source;
    if (const auto it = m_said.constFind(source); it != m_said.constEnd()) return *it;
    const auto text = m_western ? numbers(source) : source;
    auto out = count(text) ? turn(m_mine, text) : text;
#ifdef Q_OS_WIN
    if (out.isEmpty() && traditional(m_language) && text.size() <= 120) {
        out.resize(text.size());
        const int size = LCMapStringEx(L"zh-CN", LCMAP_TRADITIONAL_CHINESE, reinterpret_cast<LPCWSTR>(text.utf16()), int(text.size()), reinterpret_cast<LPWSTR>(out.data()), int(out.size()), nullptr, nullptr, 0);
        out.resize(size);
    }
#endif
    if (out.isEmpty() && !traditional(m_language)) out = turn(m_spare, text);
    if (out.isEmpty()) out = text;
    // 会变的字（时间、数字）越存越多，满了就重来
    if (m_said.size() > 4000) m_said.clear();
    m_said.insert(source, out);
    return out;
}

void Tongue::follow() {
    auto want = m_prefs->value("language").toString();
    if (want.isEmpty()) want = "zh-CN";
    if (want == m_language) return;
    m_language = want;
    m_said.clear();
    m_mine = m_spare = {};
    m_on = 0;
    if (want != "zh-CN") {
        m_mine = open(want);
        if (want != "en" && want != "lolcat" && !traditional(want)) m_spare = open("en");
        m_western = !traditional(want) && want != "ja" && want != "ko" && want != "lolcat";
        m_on = ++m_count;
    }
    emit changed();
}
