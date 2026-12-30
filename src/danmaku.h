#pragma once
#include "video.h"

#include <QColor>
#include <QElapsedTimer>
#include <QFont>
#include <QImage>
#include <QPointer>
#include <QQuickItem>
#include <QRegularExpression>
#include <QSet>
#include <deque>
#include <memory>
#include <qqmlregistration.h>

class Account;

// 弹幕。每一条画成一张小图，位置只由视频时间算出来，所以暂停、倍速、拖动进度都自然对得上
class DanmakuLayer : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(VideoView *video READ video WRITE setVideo NOTIFY videoChanged)
    Q_PROPERTY(bool on READ on WRITE setOn NOTIFY styleChanged)
    // 字号倍数、显示区域（0~1）、速度倍数
    Q_PROPERTY(double size READ size WRITE setSize NOTIFY styleChanged)
    Q_PROPERTY(double area READ area WRITE setArea NOTIFY styleChanged)
    Q_PROPERTY(double pace READ pace WRITE setPace NOTIFY styleChanged)
    // 0 正常（不重叠），1 较多，2 重叠
    Q_PROPERTY(int density READ density WRITE setDensity NOTIFY styleChanged)
    // 0 重墨，1 描边，2 45 度投影
    Q_PROPERTY(int edge READ edge WRITE setEdge NOTIFY styleChanged)
    // 网页给的八种字体；粗体；字号跟着画面大小走；底部 15% 留给字幕；速度跟着倍数走
    Q_PROPERTY(QString face READ face WRITE setFace NOTIFY styleChanged)
    Q_PROPERTY(bool heavy READ heavy WRITE setHeavy NOTIFY styleChanged)
    Q_PROPERTY(bool fitted READ fitted WRITE setFitted NOTIFY styleChanged)
    Q_PROPERTY(bool spared READ spared WRITE setSpared NOTIFY styleChanged)
    Q_PROPERTY(bool synced READ synced WRITE setSynced NOTIFY styleChanged)
    // 屏蔽词，/…/ 是正则
    Q_PROPERTY(QStringList words READ words WRITE setWords NOTIFY styleChanged)
    // 不显示哪些：scroll fixed color special
    Q_PROPERTY(QStringList hidden READ hidden WRITE setHidden NOTIFY styleChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    // 直播：没有存好的弹幕可取，来一条飘一条
    Q_PROPERTY(bool streaming MEMBER m_streaming)
    Q_PROPERTY(QString day READ day NOTIFY countChanged)
public:
    static inline Account *account = nullptr;

    struct Comment {
        qint64 id = 0;
        double at = 0;
        qint64 sent = 0;
        int mode = 1, size = 25;
        QColor color = Qt::white;
        QString text, user;
        bool mine = false;
        // 正文里的小表情图
        QHash<QString, QImage> faces;
    };
    // B站弹幕接口给的是 protobuf，只取用得到的几项
    static QList<Comment> parse(const QByteArray &data);
    static QList<Comment> bent(const QList<Comment> &all);

    explicit DanmakuLayer(QQuickItem *parent = nullptr);
    VideoView *video() const { return m_video; }
    void setVideo(VideoView *video);
    bool on() const { return m_on; }
    double size() const { return m_size; }
    double area() const { return m_area; }
    double pace() const { return m_pace; }
    int density() const { return m_density; }
    int edge() const { return m_edge; }
    QStringList hidden() const { return m_hidden; }
    QString face() const { return m_face; }
    bool heavy() const { return m_heavy; }
    bool fitted() const { return m_fitted; }
    bool spared() const { return m_spared; }
    bool synced() const { return m_synced; }
    QStringList words() const { return m_words; }
    void setWords(const QStringList &words);
    void setFace(const QString &face);
    void setHeavy(bool heavy);
    void setFitted(bool fitted);
    void setSpared(bool spared);
    void setSynced(bool synced);
    QString day() const { return m_day; }
    int count() const { return int(m_all.size()); }
    void setOn(bool on);
    void setSize(double size);
    void setArea(double area);
    void setPace(double pace);
    void setDensity(int density);
    void setEdge(int edge);
    void setHidden(const QStringList &hidden);

    Q_INVOKABLE void load(const QString &aid, const QString &cid);
    Q_INVOKABLE void clear();
    // 换成某一天的历史弹幕（2026-12-26），空的就换回现在的
    Q_INVOKABLE void recall(const QString &day);
    // 自己刚发的，马上飘出来
    Q_INVOKABLE void add(const QString &text, int mode, int size, const QColor &color);
    // 直播里别人刚发的：直接飘出来，不记进列表
    Q_INVOKABLE void pop(const QString &text, int mode, int size, const QColor &color, const QVariantMap &faces) { if (faces.isEmpty()) pop(text, mode, size, color, QHash<QString, QImage>()); else popWith(text, mode, size, color, faces); }
    void pop(const QString &text, int mode, int size, const QColor &color, const QHash<QString, QImage> &faces);
    void popWith(const QString &text, int mode, int size, const QColor &color, const QVariantMap &faces);
    // 整个视频的弹幕都要来；要齐了 settled 是 true
    Q_INVOKABLE void whole(double duration);
    Q_PROPERTY(bool settled READ settled NOTIFY countChanged)
    bool settled() const { return m_flying == 0; }
    // 弹幕列表用：按时间排好的 {at, text, sent}
    Q_INVOKABLE QVariantList list() const;
    // 现在屏幕上有几条，测试用
    // 代码弹幕（模式 9），由 CodeRain 来放
    Q_INVOKABLE QVariantList codes() const;
    Q_INVOKABLE int showing() const { return int(m_live.size()); }

signals:
    void videoChanged();
    void failed(const QString &reason);
    void styleChanged();
    void countChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;
    void geometryChange(const QRectF &now, const QRectF &before) override;

private:
    struct Path {
        double x, y, toX, toY, from, to, life, wait, move, turn, tilt;
        QString text;
        bool rim;
    };
    // 画一条要用到的全部东西，拿到后台线程去画
    struct Brush {
        QString text;
        QColor ink;
        QFont font;
        double pixels, scale, stroke;
        int edge;
        bool mine;
        QSize size;
        QHash<QString, QImage> faces;
    };
    struct Live {
        const Comment *comment;
        QImage image;
        QSizeF size;
        double start, life;
        int lane;
        quint64 key;
        // 高级弹幕自带位置、移动、转角和淡出
        std::shared_ptr<const Path> path;
    };
    void tick();
    void need(int segment);
    // 另外存放的高级弹幕
    void extra();
    void take(const QByteArray &data);
    void restart();
    void spawn(const Comment &comment, double now);
    bool wanted(const Comment &comment) const;
    Brush brush(const Comment &comment, const QString &text, double pixels, QSizeF *size) const;
    static QImage draw(const Brush &brush);
    static std::shared_ptr<const Path> chart(const QString &text);
    void paint(quint64 key, const Brush &brush);
    double fontPixels(const Comment &comment) const;
    double placeAt(const Live &live, double now) const;

    QPointer<VideoView> m_video;
    QMetaObject::Connection m_frame;
    QString m_aid, m_cid, m_day;
    QList<std::shared_ptr<Comment>> m_all;
    QSet<qint64> m_ids;
    QSet<int> m_segments;
    QList<Live> m_live;
    bool m_streaming = false;
    std::deque<std::shared_ptr<Comment>> m_passing;
    QHash<QString, QImage> m_faces;
    // 换过直播间、清过弹幕以后，之前还在下图的就不放了
    int m_passes = 0;
    QStringList m_hidden, m_words;
    QList<QRegularExpression> m_rules;
    QString m_face = QStringLiteral("SimHei");
    bool m_on = true, m_heavy = true, m_fitted = true, m_spared = false, m_synced = true;
    double m_size = 1, m_area = 1, m_pace = 1, m_clock = -1, m_beat = 0;
    int m_density = 0, m_edge = 0, m_turn = 0, m_flying = 0;
    quint64 m_key = 0;
    QElapsedTimer m_step;
};
