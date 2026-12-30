#include "prefs.h"

#include <QColor>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QSaveFile>

Prefs::Prefs(const QString &file, const QString &webSettings, QObject *parent) : QQmlPropertyMap(this, parent), m_file(file) {
    loadSchema();
    // 一次全放进去：一项一项放，每放一项 Qt 都要把整张表重新排一遍
    insert(QVariantHash(m_defaults.cbegin(), m_defaults.cend()));
    // 第一次运行时，把 WebView2 版的外观和习惯带过来。只读，不改它的文件，也不碰账号。
    if (!readFile(m_file, {}) && !webSettings.isEmpty()) m_imported = readFile(webSettings, QStringLiteral("config"));
    m_later.setSingleShot(true);
    m_later.setInterval(400);
    connect(&m_later, &QTimer::timeout, this, &Prefs::save);
    connect(this, &QQmlPropertyMap::valueChanged, this, [this] { m_later.start(); });
    if (m_imported) save();
}

Prefs::~Prefs() {
    if (m_later.isActive()) save();
}

void Prefs::loadSchema() {
    QFile source(QStringLiteral(":/qt/qml/BiliSpace/assets/settings.json"));
    if (!source.open(QIODevice::ReadOnly)) qFatal("settings.json is missing from the build");
    QJsonParseError error;
    const auto root = QJsonDocument::fromJson(source.readAll(), &error).object();
    if (error.error) qFatal("settings.json: %s", qPrintable(error.errorString()));
    m_pages = root["pages"].toArray().toVariantList();
    m_defaults = root["defaults"].toObject().toVariantMap();
    auto take = [this](const QVariantList &rows) {
        for (const auto &row : rows) {
            const auto map = row.toMap();
            if (map.contains("key")) m_rows.insert(map["key"].toString(), map);
        }
    };
    for (const auto &page : std::as_const(m_pages)) {
        const auto map = page.toMap();
        take(map["rows"].toList());
        for (const auto &group : map["groups"].toList()) take(group.toMap()["rows"].toList());
    }
}

QVariant Prefs::checked(const QString &key, const QVariant &input) const {
    const auto fallback = m_defaults.value(key);
    const auto row = m_rows.value(key);
    const auto type = row.value("type").toString();
    if (type == "select") {
        for (const auto &option : row["options"].toList())
            if (option.toList().value(0).toString() == input.toString()) return option.toList().value(0);
        return {};
    }
    if (type == "range") {
        bool ok = false;
        const double n = input.toDouble(&ok);
        return ok && n >= row["min"].toDouble() && n <= row["max"].toDouble() ? QVariant(qRound(n)) : QVariant();
    }
    if (type == "color") return QColor::isValidColorName(input.toString()) ? QVariant(QColor(input.toString()).name()) : QVariant();
    if (key == "theme") return QStringList{"light", "dark", "system"}.contains(input.toString()) ? QVariant(input.toString()) : QVariant();
    if (fallback.typeId() == QMetaType::Bool) return input.typeId() == QMetaType::Bool ? input : QVariant();
    if (fallback.typeId() == QMetaType::QVariantList) return input.canConvert<QVariantList>() ? QVariant(input.toList().mid(0, 500)) : QVariant();
    if (fallback.typeId() == QMetaType::QString) return QVariant(input.toString().left(500));
    if (fallback.canConvert<double>()) {
        bool ok = false;
        const double n = input.toDouble(&ok);
        return ok && qAbs(n) < 1e9 ? QVariant(n) : QVariant();
    }
    return input;
}

QVariant Prefs::updateValue(const QString &key, const QVariant &input) {
    const auto good = checked(key, input);
    return good.isValid() ? good : value(key);
}

void Prefs::set(const QString &key, const QVariant &input) {
    if (!m_defaults.contains(key)) return;
    const auto good = checked(key, input);
    if (!good.isValid() || good == value(key)) return;
    insert(key, good);
    emit valueChanged(key, good);
}

void Prefs::resetAll() {
    for (auto it = m_defaults.cbegin(); it != m_defaults.cend(); ++it) set(it.key(), it.value());
}

bool Prefs::readFile(const QString &file, const QString &section) {
    QFile source(file);
    if (!source.open(QIODevice::ReadOnly)) return false;
    auto root = QJsonDocument::fromJson(source.readAll()).object();
    if (!section.isEmpty()) root = root[section].toObject();
    for (auto it = root.constBegin(); it != root.constEnd(); ++it) {
        if (!m_defaults.contains(it.key())) continue;
        const auto good = checked(it.key(), it.value().toVariant());
        if (good.isValid()) insert(it.key(), good);
    }
    return !root.isEmpty();
}

void Prefs::save() {
    QDir().mkpath(QFileInfo(m_file).path());
    QJsonObject root;
    for (const auto &key : keys())
        if (value(key) != m_defaults.value(key)) root[key] = QJsonValue::fromVariant(value(key));
    // 先写临时文件再换名，断电也不会留下半个文件
    QSaveFile out(m_file);
    if (!out.open(QIODevice::WriteOnly)) return;
    out.write(QJsonDocument(root).toJson());
    out.commit();
}
