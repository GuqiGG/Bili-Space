#pragma once
#include <QHash>
#include <QJSValue>
#include <QJsonValue>
#include <QObject>
#include <functional>

// 开放接口共用的一层：一张命令表和一串事件。软件里的插件、本机接口都从这里走，谁也不直接碰界面。
// 命令真正怎么做写在 qml/open/Desk.qml
class Open : public QObject {
    Q_OBJECT
    Q_PROPERTY(QObject *desk MEMBER m_desk NOTIFY deskChanged)
public:
    using Done = std::function<void(const QJsonValue &data, const QString &error)>;
    using QObject::QObject;
    // 有的命令当场有结果，有的要等网络。两种都从 done 回来
    void run(const QString &name, const QJsonObject &args, Done done);
    // Desk 里要等的命令办完了
    Q_INVOKABLE void finish(int ticket, const QJSValue &data, const QString &error = {});
    // 软件里发生了什么
    Q_INVOKABLE void tell(const QString &event, const QJSValue &data = {});

signals:
    void deskChanged();
    void told(const QString &event, const QJsonValue &data);

private:
    QObject *m_desk = nullptr;
    QHash<int, Done> m_waiting;
    int m_ticket = 0;
};
