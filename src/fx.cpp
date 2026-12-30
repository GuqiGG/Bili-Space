#include "fx.h"
#include "account.h"

#include <QDateTime>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QSaveFile>
#include <QUrlQuery>

Fx::Fx(Account *account, const QString &folder, bool testing, QObject *parent) : QObject(parent), m_account(account), m_file(folder + "/live-fx.json"), m_testing(testing) {
    m_net.setTransferTimeout(8000);
}

bool Fx::fine(const QString &address) const {
    const QUrl url(address);
    return url.scheme() == "https" && url.host().endsWith(QStringLiteral(".hdslb.com")) || m_testing && url.host() == "127.0.0.1";
}

// { gifts: { 礼物编号: [视频, 说明] }, effects: { 特效编号: … } }
void Fx::take(const QJsonObject &all) {
    const auto read = [this](const QJsonObject &from, QHash<QString, QStringList> &to) {
        to.clear();
        for (auto it = from.begin(); it != from.end(); ++it) {
            const auto pair = it.value().toArray();
            if (fine(pair[0].toString()) && fine(pair[1].toString())) to[it.key()] = {pair[0].toString(), pair[1].toString()};
        }
    };
    read(all["gifts"].toObject(), m_gifts);
    read(all["effects"].toObject(), m_effects);
}

void Fx::load(const QString &room, const QString &parent, const QString &area) {
    const QFileInfo kept(m_file);
    const bool recent = kept.exists() && kept.lastModified().secsTo(QDateTime::currentDateTime()) < 86400;
    if (m_busy || (!m_gifts.isEmpty() && recent)) return;
    if (m_gifts.isEmpty())
        if (QFile file(m_file); file.open(QIODevice::ReadOnly)) take(QJsonDocument::fromJson(file.readAll()).object());
    if (recent && !m_gifts.isEmpty()) return emit loaded();
    m_busy = true;
    const QUrlQuery query{{"platform", "pc"}, {"room_id", room}, {"area_parent_id", parent}, {"area_id", area}, {"source", "live"}, {"build", "0"}, {"base_version", "0"}};
    m_account->api().get("api.live", "/xlive/general-interface/v1/fullScSpecialEffect/GetEffectConfListV2", query, [this](const QJsonObject &body, const QString &error) {
        m_busy = false;
        const auto list = body["data"].toObject()["full_sc_resource"].toObject()["conf_list"].toArray();
        if (!error.isEmpty() || list.isEmpty()) return;
        QJsonObject gifts, effects;
        for (const auto &value : list) {
            const auto one = value.toObject();
            const QJsonArray pair{one["web_mp4"], one["web_mp4_json"]};
            if (pair[0].toString().isEmpty() || pair[1].toString().isEmpty()) continue;
            effects[QString::number(one["id"].toInteger())] = pair;
            for (const auto &gift : one["bind_gift_ids"].toArray())
                if (gift.toInteger() > 0) gifts[QString::number(gift.toInteger())] = pair;
        }
        const QJsonObject all{{"gifts", gifts}, {"effects", effects}};
        take(all);
        if (QSaveFile file(m_file); file.open(QIODevice::WriteOnly)) { file.write(QJsonDocument(all).toJson(QJsonDocument::Compact)); file.commit(); }
        emit loaded();
    });
}

QVariantMap Fx::find(const QString &gift, const QString &effect) const {
    auto pair = m_effects.value(effect);
    if (pair.isEmpty()) pair = m_gifts.value(gift);
    if (pair.isEmpty()) return {};
    return {{"video", pair[0]}, {"plan", pair[1]}};
}

void Fx::plan(const QString &address) {
    if (m_plans.contains(address)) return emit planned(address, m_plans[address]);
    if (!fine(address)) return emit planned(address, {});
    auto *reply = m_net.get(QNetworkRequest(QUrl(address)));
    connect(reply, &QNetworkReply::finished, this, [this, reply, address] {
        reply->deleteLater();
        const auto info = QJsonDocument::fromJson(reply->readAll()).object()["info"].toObject();
        const double wide = info["videoW"].toDouble(), tall = info["videoH"].toDouble(), w = info["w"].toDouble(), h = info["h"].toDouble();
        const auto part = [&](const char *name) {
            const auto r = info[QLatin1String(name)].toArray();
            return r.size() == 4 && r[2].toDouble() > 0 && r[3].toDouble() > 0 ? QVariantList{r[0].toDouble() / wide, r[1].toDouble() / tall, r[2].toDouble() / wide, r[3].toDouble() / tall} : QVariantList();
        };
        QVariantMap plan;
        if (wide > 0 && tall > 0 && w > 0 && h > 0 && wide <= 8192 && tall <= 8192 && !part("rgbFrame").isEmpty() && !part("aFrame").isEmpty())
            plan = {{"width", w}, {"height", h}, {"videoW", wide}, {"videoH", tall}, {"paint", part("rgbFrame")}, {"clear", part("aFrame")}};
        if (!plan.isEmpty()) m_plans[address] = plan;
        emit planned(address, plan);
    });
}
