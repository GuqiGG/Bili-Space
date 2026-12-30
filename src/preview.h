#pragma once
#include <QImage>
#include <QQuickItem>
#include <QTimer>
#include <qqmlregistration.h>

struct IMFMediaEngine;
struct IWICBitmap;
struct IWICImagingFactory;

// 首页悬停时的小预览：用 Windows 自带的解码器放一段没有声音的视频。
// 画面只有几百像素宽，解码后直接取成图片上传，不占用显卡的视频通道，也不依赖别的库。
class Preview : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY sourceChanged)
    // 出了第一帧才算 ready，之前先露着封面
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    Q_PROPERTY(int seconds READ seconds NOTIFY secondsChanged)
public:
    explicit Preview(QQuickItem *parent = nullptr);
    ~Preview() override;
    QString source() const { return m_source; }
    void setSource(const QString &source);
    bool ready() const { return m_ready; }
    int seconds() const { return m_seconds; }

signals:
    void sourceChanged();
    void readyChanged();
    void secondsChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;

private:
    class Notify;
    void open();
    void close();
    void tick();

    QString m_source;
    bool m_ready = false, m_fresh = false;
    int m_seconds = 0;
    QImage m_frame;
    QTimer m_timer;
    IMFMediaEngine *m_engine = nullptr;
    IWICImagingFactory *m_wic = nullptr;
    IWICBitmap *m_bitmap = nullptr;
    QSize m_size;
};
