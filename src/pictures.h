#pragma once
#include <QQmlNetworkAccessManagerFactory>

// 界面里的图片从这里下载：只收 B站图床的图，不带 Cookie，存在本地缓存里
class Pictures : public QQmlNetworkAccessManagerFactory {
public:
    explicit Pictures(QString folder) : m_folder(std::move(folder)) {}
    QNetworkAccessManager *create(QObject *parent) override;

private:
    QString m_folder;
};
