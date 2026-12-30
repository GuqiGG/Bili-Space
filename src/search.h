#pragma once
#include <QHash>
#include <QJsonObject>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVariantMap>

class Account;

// 搜索：历史、联想、结果。请求和解析都在这里，界面只管画
class Search : public QObject {
    Q_OBJECT
    // 存在这台电脑上，最多 20 条，最近搜的在前
    Q_PROPERTY(QStringList history READ history NOTIFY historyChanged)
    // 联想，最多 8 条；没有的时候 hintNote 说为什么
    Q_PROPERTY(QStringList hints READ hints NOTIFY hintsChanged)
    Q_PROPERTY(QString hintNote READ hintNote NOTIFY hintsChanged)
public:
    Search(Account *account, const QString &folder, QObject *parent = nullptr);

    QStringList history() const { return m_history; }
    QStringList hints() const { return m_hints; }
    QString hintNote() const { return m_hintNote; }

    Q_INVOKABLE void add(const QString &term);
    Q_INVOKABLE void remove(const QString &term);
    Q_INVOKABLE void clear();
    // 边打字边问，停 180 毫秒才真的发出去；同一个词一分钟内不再问
    Q_INVOKABLE void suggest(const QString &text);

    // 搜一次，结果从 found 回来，返回这次的号码。what：
    // term、tab（all video bangumi pgc live article user）、order、duration、from、to、zone、kind、page、offset
    Q_INVOKABLE int look(const QVariantMap &what);

signals:
    void historyChanged();
    void hintsChanged();
    // problem 为空才算成功。data.gate 为真：B站要先验证是不是真人，这里做不了
    void found(int ticket, const QVariantMap &data, const QString &problem);

private:
    void keep(const QStringList &history);
    void ask();
    void setHints(const QStringList &hints, const QString &note);
    static QVariantMap read(const QString &tab, const QJsonObject &data);

    Account *m_account;
    QString m_file, m_typed, m_hintNote;
    QStringList m_history, m_hints;
    QTimer m_pause;
    QHash<QString, QPair<qint64, QStringList>> m_known;
    // 看过的结果留五分钟，后退时马上就有
    QHash<QString, QPair<qint64, QVariantMap>> m_pages;
    int m_asked = 0, m_ticket = 0;
};
