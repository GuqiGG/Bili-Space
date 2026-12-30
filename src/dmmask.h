#pragma once
#include "video.h"

#include <QImage>
#include <QNetworkAccessManager>
#include <QPointer>
#include <QQuickItem>
#include <memory>
#include <qqmlregistration.h>

// 智能防挡弹幕的遮罩。B站给每个视频算好一份 .webmask：每帧一张小 SVG，黑的是背景，人是空的。
// 自己不画东西，只当一张贴图给着色器用；按视频时间换帧，十秒一段，放到哪里下到哪里
class DanmakuMask : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(VideoView *video READ video WRITE setVideo NOTIFY videoChanged)
    Q_PROPERTY(QString address READ address WRITE setAddress NOTIFY addressChanged)
    Q_PROPERTY(bool on READ on WRITE setOn NOTIFY onChanged)
    // 这一刻有遮罩可用
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
public:
    struct Frame { qint64 at; QByteArray svg; };
    struct Part { qint64 from, to; qint64 begin, end; QList<Frame> frames; bool asked = false; };

    explicit DanmakuMask(QQuickItem *parent = nullptr);
    VideoView *video() const { return m_video; }
    QString address() const { return m_address; }
    bool on() const { return m_on; }
    bool ready() const { return m_ready; }
    void setVideo(VideoView *video);
    void setAddress(const QString &address);
    void setOn(bool on);
    // 拆一段：解压后是一帧接一帧的 长度(4) 时间(8) data:image/svg+xml;base64,…
    static QList<Frame> unpack(const QByteArray &zipped);

    bool isTextureProvider() const override { return true; }
    QSGTextureProvider *textureProvider() const override;

signals:
    void videoChanged();
    void addressChanged();
    void onChanged();
    void readyChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;
    void releaseResources() override;

private:
    void open();
    void need(int part);
    void tick();
    void setReady(bool ready);
    void range(qint64 from, qint64 to, std::function<void(const QByteArray &)> done);

    QPointer<VideoView> m_video;
    QMetaObject::Connection m_frame;
    QNetworkAccessManager m_net;
    QString m_address;
    QList<Part> m_parts;
    QImage m_image;
    qint64 m_shown = -1;
    int m_turn = 0;
    bool m_on = true, m_ready = false, m_opened = false;
    mutable class MaskTexture *m_provider = nullptr;
};
