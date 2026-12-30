#include "pictures.h"
#include "api.h"

#include <QNetworkDiskCache>
#include <QNetworkRequest>

class PictureNet : public QNetworkAccessManager {
public:
    using QNetworkAccessManager::QNetworkAccessManager;

protected:
    QNetworkReply *createRequest(Operation operation, const QNetworkRequest &original, QIODevice *body) override {
        // 界面自己画的小图标，不联网
        if (original.url().scheme() == "data") return QNetworkAccessManager::createRequest(operation, original, body);
        QNetworkRequest request(original);
        // 不认识的地址换成空的，请求会直接失败
        request.setUrl(QUrl(Api::picture(original.url().toString())));
        request.setAttribute(QNetworkRequest::CacheLoadControlAttribute, QNetworkRequest::PreferCache);
        request.setAttribute(QNetworkRequest::CookieLoadControlAttribute, QNetworkRequest::Manual);
        request.setAttribute(QNetworkRequest::CookieSaveControlAttribute, QNetworkRequest::Manual);
        request.setTransferTimeout(15000);
        return QNetworkAccessManager::createRequest(operation, request, body);
    }
};

QNetworkAccessManager *Pictures::create(QObject *parent) {
    auto *net = new PictureNet(parent);
    auto *cache = new QNetworkDiskCache(net);
    cache->setCacheDirectory(m_folder);
    cache->setMaximumCacheSize(200 * 1024 * 1024);
    net->setCache(cache);
    return net;
}
