#pragma once
// 画质增强：超分和补帧。自己开一条线程和一块显卡设备，提前拿到画面，先超分再补帧，按屏幕刷新的时刻排好队；
// 界面每次要画的时候只取「现在该显示的那张」，算得再重也不会卡住界面。
#include "gpu.h"
#include "rife.h"
#include "upscale.h"

#include <QVariantMap>
#include <atomic>
#include <condition_variable>
#include <deque>
#include <functional>
#include <mutex>
#include <optional>
#include <thread>

struct EnhanceWish {
    enum Fill { None, Smart, Flow };
    Upscale::Way way = Upscale::Plain;
    bool super = false, fine = false;
    // HDR 画面：中间全用 10 位
    bool deep = false;
    // 最多放大几倍
    double scale = 3;
    Fill fill = None;
    // 补帧最高到多少帧，屏幕一秒刷新几次
    double most = 120, refresh = 60;
    // 文件自己说的帧率（算上倍速），0 是不知道
    double file = 0;
    bool operator==(const EnhanceWish &) const = default;
};

class Enhancer {
public:
    // 两块设备都能看到的一张画面
    struct Sheet {
        Picture mine;
        Com<ID3D11Texture2D> theirs;
        HANDLE handle = nullptr;
        // 工作线程写完、最后一次用到时它那边栅栏的值；界面用完时界面那边栅栏的值
        std::atomic<quint64> written = 0, used = 0, done = 0;
        int id = 0;
        bool deep = false;
        ~Sheet() { if (handle) CloseHandle(handle); }
    };
    using SheetPtr = std::shared_ptr<Sheet>;

    // 在渲染线程上开。显卡或系统不支持时返回空。ring：有新画面能看了，喊一声界面（会从工作线程调用）
    static std::unique_ptr<Enhancer> open(ID3D11Device *face, std::function<void()> ring);
    ~Enhancer();

    // 以下都在渲染线程上调用。时间都是秒，用 now() 的钟
    static double now();
    void wish(const EnhanceWish &wish, QSize shown);
    // 送来一张画面：at 是该显示的时刻；still 表示不等，马上显示
    void feed(ID3D11Texture2D *picture, QSize size, double at, bool still);
    void hold(bool paused);
    // 暂停着跳完进度了：最新那张（或者马上要来的那张）直接显示
    void reveal();
    // 现在该显示哪张；没有新的就返回手上那张，一张都没有返回空
    // raw 是它没增强过的样子，左右对比时用
    SheetPtr pick(SheetPtr *raw = nullptr);
    // 还有排着队没显示的
    bool pending() const;
    // 出错了，要退回不增强的画法
    bool broken() const { return m_broken; }
    QVariantMap facts() const;
    // 送进来的画面平均过多久才显示
    double behind() const { return m_behind; }

private:
    struct Frame { double at = 0; SheetPtr raw, sheet; bool still = false, cut = false, frozen = false; std::shared_ptr<Rife::Ready> ready; int serial = 0; };
    struct Shot { double at = 0; SheetPtr sheet, raw; bool made = false; };
    Enhancer() = default;
    double clock() const;
    SheetPtr sheet(std::vector<SheetPtr> &pool, QSize size, size_t most);
    void work();
    void take(Frame frame);
    void dress(Frame &frame);
    QSize goal(QSize from) const;
    bool useful(QSize from) const { return double(goal(from).height()) / from.height() * m_detail > 1.05; }
    bool fill();
    void push(double at, const SheetPtr &sheet, const SheetPtr &raw, bool made);
    void restart();
    void retouch();
    void look(Frame &frame);
    QSize choose(double gap, int per);

    std::unique_ptr<Gpu> m_gpu;
    std::unique_ptr<Upscale> m_up;
    std::unique_ptr<Rife> m_rife;
    std::function<void()> m_ring;
    Com<ID3D11Device5> m_face;
    Com<ID3D11DeviceContext4> m_draw;
    // 每块设备一个栅栏，写完、读完各记一笔
    Com<ID3D11Fence> m_mineDone, m_theirsDone, m_mineSeen, m_theirsSeen;
    quint64 m_mark = 0;
    std::atomic<quint64> m_faceMark = 0;
    std::atomic<double> m_behind = 0;

    mutable std::mutex m_lock;
    std::condition_variable m_wake;
    std::thread m_thread;
    std::atomic<bool> m_quit = false, m_broken = false;

    // 锁着用
    EnhanceWish m_wish;
    QSize m_shown;
    double m_shownSince = 0;
    std::deque<Frame> m_in;
    std::deque<Shot> m_shots;
    std::vector<SheetPtr> m_rawPool, m_outPool;
    Shot m_current;
    bool m_paused = false;
    bool m_reveal = false;
    double m_pausedAt = 0, m_slept = 0, m_revealUntil = 0;
    // 屏幕刷新的节奏：周期和相位
    double m_period = 1 / 60., m_phase = 0, m_lastPick = 0;
    int m_ids = 0;
    // 统计
    int m_real = 0, m_made = 0, m_late = 0, m_dropped = 0, m_skipped = 0, m_picks = 0, m_repeats = 0;
    std::deque<double> m_shownTimes;
    double m_jitter = 0, m_lastAt = 0, m_lastShown = 0;
    QString m_superNote, m_fillNote;

    // 只有工作线程用
    EnhanceWish m_now;
    QSize m_from, m_out;
    std::deque<Frame> m_frames;
    double m_lastFill = 0, m_shift = 0, m_gap = 0, m_detail = 1, m_measured = 0;
    std::vector<float> m_thumb;
    // 上一张不重复的画面
    SheetPtr m_kept;
    std::vector<double> m_drops;
    int m_votes = 0, m_serial = 0;
    double m_vote = 1, m_slowSince = 0, m_lastRepeat = -9;
    bool m_flowOnly = false, m_needRing = false;
    int m_retries = 0;
    std::deque<double> m_raw, m_gaps;
    QSize m_inner;
    double m_innerSince = 0;
    // 光流补帧
    Picture m_rough, m_field;
    int m_fieldFor = -1;
    std::unique_ptr<Stopwatch> m_flowWatch;
    double m_flowCost = 0;
    Store m_thumbStore;
    int m_stride = 1;
};
