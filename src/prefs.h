#pragma once
#include <QJsonObject>
#include <QQmlPropertyMap>
#include <QTimer>
#include <QVariantList>

// 所有设置。QML 里直接读写 Prefs.accent 这样的属性，改了立刻生效，稍后写盘。
// 有哪些设置、范围和选项都来自 assets/settings.json，不在表里的键一律不收。
class Prefs : public QQmlPropertyMap {
    Q_OBJECT
public:
    explicit Prefs(const QString &file, const QString &webSettings, QObject *parent = nullptr);
    ~Prefs() override;

    QVariantList pages() const { return m_pages; }
    Q_INVOKABLE void resetAll();
    Q_INVOKABLE void set(const QString &key, const QVariant &value);
    Q_INVOKABLE QVariant fallback(const QString &key) const { return m_defaults.value(key); }
    Q_INVOKABLE bool imported() const { return m_imported; }
    void save();

protected:
    QVariant updateValue(const QString &key, const QVariant &input) override;

private:
    QVariant checked(const QString &key, const QVariant &input) const;
    void loadSchema();
    bool readFile(const QString &file, const QString &section);

    QString m_file;
    QVariantList m_pages;
    QVariantMap m_defaults;
    QHash<QString, QVariantMap> m_rows;
    QTimer m_later;
    bool m_imported = false;
};
