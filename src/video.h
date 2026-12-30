#pragma once
#include <QElapsedTimer>
#include <QPointer>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTimer>
#include <QVariantMap>
#include <memory>
#include <qqmlregistration.h>

struct mpv_handle;
class VideoBell;
class Enhancer;

// 视频画面。解码、声音、缓冲都交给 libmpv，这里把它画出来的东西放进界面，和别的部件一样能盖住、缩放、裁圆角
class VideoView : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool paused READ paused WRITE setPaused NOTIFY pausedChanged)
    Q_PROPERTY(double position READ position NOTIFY positionChanged)
    Q_PROPERTY(double duration READ duration NOTIFY durationChanged)
    // 缓冲到第几秒
    Q_PROPERTY(double buffered READ buffered NOTIFY bufferedChanged)
    // 出了第一帧
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    // 在等数据
    Q_PROPERTY(bool waiting READ waiting NOTIFY waitingChanged)
    Q_PROPERTY(bool ended READ ended NOTIFY endedChanged)
    Q_PROPERTY(double speed READ speed WRITE setSpeed NOTIFY speedChanged)
    Q_PROPERTY(double volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY mutedChanged)
    // 画面正被别的东西当贴图用（礼物特效、放大动画）：每一帧都要专门说一声，不然那一层停着不动
    Q_PROPERTY(bool layered MEMBER m_layered)
    Q_PROPERTY(bool looping READ looping WRITE setLooping NOTIFY loopingChanged)
    // 声音平衡：把不同视频的音量拉到差不多大
    Q_PROPERTY(bool balanced READ balanced WRITE setBalanced NOTIFY balancedChanged)
    // 画面实际用哪种解码、多大、多少帧，给「视频统计信息」和测试看
    Q_PROPERTY(QVariantMap facts READ facts NOTIFY factsChanged)
    // 画质增强：sr（off rtx anime general）、fine、scale、fi（off rife flow）、fps
    Q_PROPERTY(QVariantMap enhance READ enhance WRITE setEnhance NOTIFY enhanceChanged)
public:
    // 自动测试时不出声
    static inline bool silent = false;
    // 编好的画面程序存在哪。第一次放视频要现编，零点几秒，存下来以后就不用了
    static inline QString shelf;
    // 省内存：少存一点提前下好的画面
    static inline bool thrifty = false;
    explicit VideoView(QQuickItem *parent = nullptr);
    ~VideoView() override;

    bool paused() const { return m_paused; }
    double position() const { return m_position; }
    double duration() const { return m_duration; }
    double buffered() const { return m_buffered; }
    bool ready() const { return m_ready; }
    bool waiting() const { return m_waiting; }
    bool ended() const { return m_ended; }
    double speed() const { return m_speed; }
    double volume() const { return m_volume; }
    bool muted() const { return m_muted; }
    bool looping() const { return m_looping; }
    QVariantMap facts() const { return m_facts; }
    QVariantMap enhance() const { return m_enhance; }
    void setEnhance(const QVariantMap &enhance);
    void setPaused(bool paused);
    void setSpeed(double speed);
    void setVolume(double volume);
    void setMuted(bool muted);
    void setLooping(bool looping);
    bool balanced() const { return m_balanced; }
    void setBalanced(bool balanced);

    // 画面和声音可以是两个地址。start 是从第几秒开始
    Q_INVOKABLE bool open(const QString &video, const QString &audio, double start = 0);
    // 同时从几个节点取（线程撕裂者）。videos、audios 是同一个文件的几个地址
    Q_INVOKABLE bool openWide(const QStringList &videos, const QStringList &audios, double start = 0);
    Q_INVOKABLE void close();
    // 这台电脑的显卡能解哪些：avc hevc av1
    Q_INVOKABLE QStringList codecs() const;
    // 显卡能不能用 NVIDIA 的 RTX 视频超分
    Q_INVOKABLE bool rtx() const;
    Q_INVOKABLE void seek(double seconds);
    // 画面还在某个窗口手里
    Q_INVOKABLE bool held() const;
    // 画面更新只有每秒几十次，弹幕要更细的时间：在两次更新之间按速度往前推
    Q_INVOKABLE double clock() const;

signals:
    void pausedChanged();
    void positionChanged();
    void durationChanged();
    void bufferedChanged();
    void readyChanged();
    void waitingChanged();
    void endedChanged();
    void speedChanged();
    void volumeChanged();
    void mutedChanged();
    void loopingChanged();
    void balancedChanged();
    void factsChanged();
    void enhanceChanged();
    // 显卡算不了，已经换回原来的画面
    void enhanceLost();
    // 画面在新的窗口里准备好了
    void landed();
    // 地址打不开或者中途断了，界面换备用地址再试
    void failed(const QString &reason);

protected:
    void itemChange(ItemChange change, const ItemChangeData &value) override;
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;

private:
    bool load(const QString &video, const QString &audio, double start);
    bool start();
    void drain();
    void set(const char *name, double value);
    void set(const char *name, bool value);
    void command(const QStringList &words);
    void sync(double position);
    bool boosted() const;
    // 补帧时画面和声音一起推迟多久（秒）；libmpv 交出来的画面过多久才在屏幕上
    double delay() const;
    double behind() const;
    void retime();
    void glow();
    bool m_glow = false, m_bright = false;
    // 增强开不了
    bool m_denied = false;
    double m_peak = 0;
    void level();

    std::shared_ptr<mpv_handle> m_mpv;
    std::shared_ptr<VideoBell> m_bell;
    bool m_paused = false, m_ready = false, m_waiting = false, m_ended = false, m_muted = false, m_looping = false, m_seeking = false, m_opening = false, m_stalled = false;
    double m_late = 0, m_floor = 0, m_position = 0, m_duration = 0, m_buffered = 0, m_speed = 1, m_volume = 100;
    QElapsedTimer m_since;
    QVariantMap m_facts, m_enhance;
    QTimer m_report, m_level;
    // 声音平衡：听到现在的平均响度、听了几秒、正在加减几分贝
    bool m_layered = false;
    bool m_balanced = false;
    double m_energy = 0, m_heard = 0, m_gain = 0;
    QElapsedTimer m_listened;
    std::weak_ptr<Enhancer> m_enhancer;
    // 画布还没准备好时先记着要放什么。libmpv 要先有画布，不然只出声音
    QStringList m_pending;
    bool m_canvas = false;
    int m_reveal = 0;
    // 换过窗口：旧画布没了，新画布好了以后要让 libmpv 重新出画面
    bool m_lost = false;
    QPointer<QQuickWindow> m_home;
};
