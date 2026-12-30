#include "qrcode.h"

#include <QPainter>
#include <algorithm>
#include <array>
#include <climits>
#include <cmath>
#include <cstdlib>

using Grid = QVector<QVector<bool>>;

// GF(256) 乘法，二维码用的多项式是 0x11D
static quint8 times(quint8 a, quint8 b) {
    int out = 0;
    for (int i = 7; i >= 0; --i) {
        out = (out << 1) ^ ((out >> 7) * 0x11D);
        out ^= ((b >> i) & 1) * a;
    }
    return quint8(out);
}

// 一段数据的纠错码
static QByteArray remainder(const QByteArray &data, int degree) {
    QByteArray factor(degree, 0);
    factor[degree - 1] = 1;
    quint8 root = 1;
    for (int i = 0; i < degree; ++i) {
        for (int j = 0; j < degree; ++j) {
            factor[j] = char(times(quint8(factor[j]), root));
            if (j + 1 < degree) factor[j] = char(factor[j] ^ factor[j + 1]);
        }
        root = times(root, 2);
    }
    QByteArray out(degree, 0);
    for (const char c : data) {
        const auto lead = quint8(c ^ out[0]);
        out.remove(0, 1);
        out.append('\0');
        for (int i = 0; i < degree; ++i) out[i] = char(out[i] ^ times(quint8(factor[i]), lead));
    }
    return out;
}

// 扣掉定位、校正、时序这些固定图案以后，还能放多少个模块
static int roomFor(int version) {
    int out = (16 * version + 128) * version + 64;
    if (version >= 2) {
        const int marks = version / 7 + 2;
        out -= (25 * marks - 10) * marks - 55;
        if (version >= 7) out -= 36;
    }
    return out;
}

static QVector<int> markSpots(int version) {
    if (version == 1) return {};
    const int count = version / 7 + 2, size = version * 4 + 17;
    const int step = (version * 8 + count * 3 + 5) / (count * 4 - 4) * 2;
    QVector<int> out{6};
    for (int at = size - 7; out.size() < count; at -= step) out.insert(1, at);
    return out;
}

// 越低越好扫：长条、方块、像定位图案的条纹、黑白不均都要扣分
static int penalty(const Grid &g) {
    const int n = int(g.size());
    int score = 0, dark = 0;
    for (int turn = 0; turn < 2; ++turn) {
        const auto cell = [&](int a, int b) { return turn ? g[b][a] : g[a][b]; };
        for (int a = 0; a < n; ++a) {
            int run = 0, bits = 0;
            for (int b = 0; b < n; ++b) {
                run = b && cell(a, b) == cell(a, b - 1) ? run + 1 : 1;
                if (run == 5) score += 3;
                else if (run > 5) ++score;
                bits = ((bits << 1) | int(cell(a, b))) & 0x7FF;
                if (b >= 10 && (bits == 0x5D0 || bits == 0x05D)) score += 40;
            }
        }
    }
    for (int y = 0; y < n; ++y)
        for (int x = 0; x < n; ++x) {
            dark += g[y][x];
            if (x + 1 < n && y + 1 < n && g[y][x] == g[y][x + 1] && g[y][x] == g[y + 1][x] && g[y][x] == g[y + 1][x + 1]) score += 3;
        }
    return score + std::abs(dark * 20 - n * n * 10) / (n * n) * 10;
}

Grid QrCode::encode(const QByteArray &data) {
    // 纠错等级 M：每块的纠错字节数和块数，下标是版本
    static constexpr std::array perBlock{0, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24};
    static constexpr std::array blockCount{0, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10};
    int version = 1, total = 0, useful = 0;
    for (;; ++version) {
        if (version >= int(perBlock.size())) return {};
        total = roomFor(version) / 8;
        useful = total - perBlock[version] * blockCount[version];
        if (4 + (version < 10 ? 8 : 16) + data.size() * 8 <= useful * 8) break;
    }
    const int size = version * 4 + 17, ecc = perBlock[version], blocks = blockCount[version];

    // ---- 数据：模式、长度、内容、结尾、填充
    QVector<bool> bits;
    const auto push = [&](int value, int count) { for (int i = count - 1; i >= 0; --i) bits << bool((value >> i) & 1); };
    push(4, 4);
    push(int(data.size()), version < 10 ? 8 : 16);
    for (const char c : data) push(quint8(c), 8);
    push(0, qMin(4, useful * 8 - int(bits.size())));
    while (bits.size() % 8) bits << false;
    for (int fill = 0xEC; bits.size() < useful * 8; fill ^= 0xEC ^ 0x11) push(fill, 8);
    QByteArray words(useful, 0);
    for (int i = 0; i < bits.size(); ++i) words[i / 8] = char(words[i / 8] | (bits[i] << (7 - i % 8)));

    // ---- 分块算纠错码，再交错排好
    const int shortBlocks = blocks - total % blocks, shortData = total / blocks - ecc;
    QVector<QByteArray> body, tail;
    for (int i = 0, at = 0; i < blocks; ++i) {
        const int length = shortData + (i < shortBlocks ? 0 : 1);
        body << words.mid(at, length);
        tail << remainder(body.last(), ecc);
        at += length;
    }
    QByteArray stream;
    for (int i = 0; i <= shortData; ++i)
        for (const auto &block : body)
            if (i < block.size()) stream += block[i];
    for (int i = 0; i < ecc; ++i)
        for (const auto &block : tail) stream += block[i];

    // ---- 固定图案
    Grid grid(size, QVector<bool>(size)), fixed(size, QVector<bool>(size));
    const auto put = [&](int x, int y, bool on) { grid[y][x] = on; fixed[y][x] = true; };
    for (int i = 0; i < size; ++i) { put(6, i, i % 2 == 0); put(i, 6, i % 2 == 0); }
    for (const auto &[cx, cy] : {QPoint(3, 3), QPoint(size - 4, 3), QPoint(3, size - 4)})
        for (int dy = -4; dy <= 4; ++dy)
            for (int dx = -4; dx <= 4; ++dx) {
                const int x = cx + dx, y = cy + dy, ring = qMax(qAbs(dx), qAbs(dy));
                if (x >= 0 && x < size && y >= 0 && y < size) put(x, y, ring != 2 && ring != 4);
            }
    const auto spots = markSpots(version);
    const auto last = spots.size() - 1;
    for (qsizetype i = 0; i <= last; ++i)
        for (qsizetype j = 0; j <= last; ++j) {
            if ((i == 0 && j == 0) || (i == 0 && j == last) || (i == last && j == 0)) continue;
            for (int dy = -2; dy <= 2; ++dy)
                for (int dx = -2; dx <= 2; ++dx) put(spots[i] + dx, spots[j] + dy, qMax(qAbs(dx), qAbs(dy)) != 1);
        }
    const auto formatInfo = [&](int mask) {
        // 等级 M 的编号是 00，所以只有掩码那三位
        int rest = mask;
        for (int i = 0; i < 10; ++i) rest = (rest << 1) ^ ((rest >> 9) * 0x537);
        const int code = (mask << 10 | rest) ^ 0x5412;
        const auto bit = [&](int i) { return bool((code >> i) & 1); };
        for (int i = 0; i <= 5; ++i) put(8, i, bit(i));
        put(8, 7, bit(6));
        put(8, 8, bit(7));
        put(7, 8, bit(8));
        for (int i = 9; i < 15; ++i) put(14 - i, 8, bit(i));
        for (int i = 0; i < 8; ++i) put(size - 1 - i, 8, bit(i));
        for (int i = 8; i < 15; ++i) put(8, size - 15 + i, bit(i));
        put(8, size - 8, true);
    };
    formatInfo(0);
    if (version >= 7) {
        int rest = version;
        for (int i = 0; i < 12; ++i) rest = (rest << 1) ^ ((rest >> 11) * 0x1F25);
        const int code = version << 12 | rest;
        for (int i = 0; i < 18; ++i) {
            const int a = size - 11 + i % 3, b = i / 3;
            put(a, b, (code >> i) & 1);
            put(b, a, (code >> i) & 1);
        }
    }

    // ---- 从右下角往上蛇形填数据
    qsizetype at = 0;
    for (int right = size - 1; right >= 1; right -= 2) {
        if (right == 6) right = 5;
        for (int step = 0; step < size; ++step)
            for (int j = 0; j < 2; ++j) {
                const int x = right - j, y = ((right + 1) & 2) == 0 ? size - 1 - step : step;
                if (fixed[y][x] || at >= stream.size() * 8) continue;
                grid[y][x] = (quint8(stream[at / 8]) >> (7 - at % 8)) & 1;
                ++at;
            }
    }

    // ---- 八种掩码挑最好扫的
    const auto flip = [&](int mask) {
        for (int y = 0; y < size; ++y)
            for (int x = 0; x < size; ++x) {
                if (fixed[y][x]) continue;
                bool on = false;
                switch (mask) {
                case 0: on = (x + y) % 2 == 0; break;
                case 1: on = y % 2 == 0; break;
                case 2: on = x % 3 == 0; break;
                case 3: on = (x + y) % 3 == 0; break;
                case 4: on = (x / 3 + y / 2) % 2 == 0; break;
                case 5: on = x * y % 2 + x * y % 3 == 0; break;
                case 6: on = (x * y % 2 + x * y % 3) % 2 == 0; break;
                case 7: on = ((x + y) % 2 + x * y % 3) % 2 == 0; break;
                }
                if (on) grid[y][x] = !grid[y][x];
            }
    };
    int best = 0, least = INT_MAX;
    for (int mask = 0; mask < 8; ++mask) {
        flip(mask);
        formatInfo(mask);
        if (const int score = penalty(grid); score < least) { least = score; best = mask; }
        flip(mask);
    }
    flip(best);
    formatInfo(best);
    return grid;
}

QrCode::QrCode(QQuickItem *parent) : QQuickPaintedItem(parent) { setAntialiasing(false); }

void QrCode::setText(const QString &text) {
    if (text == m_text) return;
    m_text = text;
    m_grid = text.isEmpty() ? Grid() : encode(text.toUtf8());
    emit textChanged();
    update();
}

void QrCode::paint(QPainter *painter) {
    if (m_grid.isEmpty()) return;
    // 每格占整数个物理像素，边缘才不会糊。屏幕缩放在画笔的变换里，设备自己报的是 1
    const double dpr = painter->combinedTransform().m11(), n = double(m_grid.size());
    const double cell = std::max(1., std::floor(std::min(width(), height()) * dpr / n)) / dpr;
    const double left = std::floor((width() - cell * n) / 2 * dpr) / dpr, top = std::floor((height() - cell * n) / 2 * dpr) / dpr;
    for (int y = 0; y < n; ++y)
        for (int x = 0; x < n;) {
            int end = x;
            while (end < n && m_grid[y][end]) ++end;
            if (end > x) painter->fillRect(QRectF(left + x * cell, top + y * cell, (end - x) * cell, cell), QColor("#18191c"));
            x = end + 1;
        }
}
