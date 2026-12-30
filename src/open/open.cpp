#include "open.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QTimer>

void Open::run(const QString &name, const QJsonObject &args, Done done) {
    if (!m_desk) return done({}, QStringLiteral("软件还没准备好"));
    const int ticket = ++m_ticket;
    m_waiting[ticket] = std::move(done);
    QVariant answer;
    // 参数和结果都用 JSON 传，两边的脚本引擎互不相干
    QMetaObject::invokeMethod(m_desk, "take", Q_RETURN_ARG(QVariant, answer), Q_ARG(QVariant, name), Q_ARG(QVariant, QString::fromUtf8(QJsonDocument(args).toJson(QJsonDocument::Compact))), Q_ARG(QVariant, ticket));
    const auto reply = QJsonDocument::fromJson(answer.toString().toUtf8()).object();
    if (reply["later"].toBool()) {
        QTimer::singleShot(20000, this, [this, ticket] { if (m_waiting.contains(ticket)) m_waiting.take(ticket)({}, QStringLiteral("等太久了，没有结果")); });
        return;
    }
    if (!m_waiting.contains(ticket)) return;
    const auto call = m_waiting.take(ticket);
    call(reply["data"], reply.isEmpty() ? QStringLiteral("命令没有结果") : reply["error"].toString());
}

void Open::finish(int ticket, const QJSValue &data, const QString &error) {
    if (m_waiting.contains(ticket)) m_waiting.take(ticket)(QJsonValue::fromVariant(data.toVariant()), error);
}

void Open::tell(const QString &event, const QJSValue &data) { emit told(event, QJsonValue::fromVariant(data.toVariant())); }
