#include "curves.h"

#include <QPointF>
#include <algorithm>
#include <array>
#include <cmath>

static QEasingCurve bezier(double x1, double y1, double x2, double y2) {
    QEasingCurve curve(QEasingCurve::BezierSpline);
    curve.addCubicBezierSegment({x1, y1}, {x2, y2}, {1, 1});
    return curve;
}

// 等距采样点之间走直线（CSS 的 linear()）
template<size_t N> static double between(const std::array<double, N> &points, double at) {
    const double x = std::clamp(at, 0., 1.) * double(N - 1);
    const auto i = std::min(size_t(x), N - 2);
    return points[i] + (points[i + 1] - points[i]) * (x - double(i));
}

// 弹性：阻尼 0.35 的弹簧，约两次可见的回弹
static double spring(double at) {
    static constexpr std::array points{0.,    .053, .192, .383, .597, .807, .992,  1.139, 1.24,  1.295, 1.309, 1.288, 1.242, 1.181, 1.115, 1.051, .995,  .952,  .922, .907, .905,
                                       .913,  .928, .947, .967, .987, 1.004, 1.017, 1.025, 1.029, 1.029, 1.026, 1.022, 1.015, 1.009, 1.003, .998,  .994,  .992, .991, 1.};
    return between(points, at);
}

// 最小化按钮那根橡皮筋弹回去：刚度 380、阻尼 7
static double twang(double at) {
    static const auto points = [] {
        const double w = std::sqrt(380.), z = std::min(.95, 7 / (2 * w)), wd = w * std::sqrt(1 - z * z);
        double end = .1;
        while (end < 4 && std::exp(-z * w * end) > .003) end += .02;
        std::array<double, 61> out{};
        for (size_t i = 0; i < 60; ++i) {
            const double t = double(i) / 60 * end;
            out[i] = 1 - std::exp(-z * w * t) * (std::cos(wd * t) + z * w / wd * std::sin(wd * t));
        }
        out[60] = 1;
        return out;
    }();
    return between(points, at);
}

// 头像卡片弹出来：刚度 100、阻尼 10，只取前半秒
static double pop(double at) {
    const double t = at * .5, wd = std::sqrt(75.);
    return at >= 1 ? 1 : 1 - std::exp(-5 * t) * (std::cos(wd * t) + 5 / wd * std::sin(wd * t));
}

Curves::Curves(QObject *parent)
    : QObject(parent), m_ease(bezier(.32, .72, 0, 1)), m_quick(bezier(.2, .8, .2, 1)), m_soft(bezier(.23, 1, .32, 1)), m_leave(bezier(.4, 0, 1, 1)), m_out(bezier(0, 0, .58, 1)),
      m_flip(bezier(.34, 1.56, .64, 1)), m_sweep(bezier(.16, 1, .3, 1)), m_retreat(bezier(.45, 0, .75, .35)), m_grab(bezier(.2, .9, .35, 1)), m_home(bezier(.22, 1, .36, 1)),
      m_race(bezier(.16, .84, .3, 1)), m_turn(bezier(.2, .8, .25, 1)) {
    m_spring.setCustomType(spring);
    m_twang.setCustomType(twang);
    m_pop.setCustomType(pop);
}
