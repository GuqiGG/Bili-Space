#include "join.h"

#include <QFile>
#include <QtEndian>
#include <algorithm>
#include <stdexcept>
#include <vector>

// MP4 是一个套一个的盒子：四字节长度、四字节名字、内容。B站给的是「碎片式」的：
// 开头 moov 里只有格式说明，后面一段段 moof（这段里每一帧多大、多长）加 mdat（帧的数据）。
// 这里把所有 moof 里的表收到一起，重新写成一个 moov，再把帧按时间交错着抄过去
namespace {

struct Bad : std::runtime_error { using std::runtime_error::runtime_error; };

struct Frame { qint64 at; quint32 size, length; qint32 shift; bool key; };

quint32 u32(const uchar *p) { return qFromBigEndian<quint32>(p); }
quint64 u64(const uchar *p) { return qFromBigEndian<quint64>(p); }

struct Box { const uchar *name, *body; qint64 size; bool is(const char *what) const { return !memcmp(name, what, 4); } };

// 把一段内存里的盒子列出来
std::vector<Box> boxes(const uchar *p, qint64 size) {
    std::vector<Box> all;
    while (size >= 8) {
        quint64 length = u32(p);
        int head = 8;
        if (length == 1) { if (size < 16) break; length = u64(p + 8); head = 16; }
        if (length == 0) length = quint64(size);
        if (length < quint64(head) || length > quint64(size)) throw Bad("文件不完整");
        all.push_back({p + 4, p + head, qint64(length) - head});
        p += length;
        size -= qint64(length);
    }
    return all;
}
const Box *find(const std::vector<Box> &all, const char *name) {
    for (const auto &box : all) if (box.is(name)) return &box;
    return nullptr;
}
Box need(const std::vector<Box> &all, const char *name) {
    if (const auto *box = find(all, name)) return *box;
    throw Bad("文件格式不认识");
}
void enough(const Box &box, qint64 size) { if (box.size < size) throw Bad("文件不完整"); }

struct Out {
    QByteArray data;
    void u8(int v) { data.append(char(v)); }
    void u16(int v) { u8(v >> 8 & 255); u8(v & 255); }
    void u32(quint32 v) { const auto big = qToBigEndian(v); data.append(reinterpret_cast<const char *>(&big), 4); }
    void u64(quint64 v) { const auto big = qToBigEndian(v); data.append(reinterpret_cast<const char *>(&big), 8); }
    void raw(const uchar *p, qint64 n) { data.append(reinterpret_cast<const char *>(p), n); }
    // 盒子的长度写完才知道，先占位
    qsizetype open(const char *name) { u32(0); data.append(name, 4); return data.size() - 8; }
    void shut(qsizetype at) { qToBigEndian(quint32(data.size() - at), data.data() + at); }
};

struct Track {
    QFile file;
    QByteArray head; // moov 整个留着，下面几个盒子指着它里面
    Box tkhd, mdhd, hdlr, media, dinf, stsd;
    quint32 scale = 0;
    // length 是每一帧加起来多长；until 是最后一帧显示完的时刻，有 B 帧时会晚一点
    qint64 began = 0, length = 0, until = 0;
    std::vector<Frame> frames;
    std::vector<std::pair<size_t, size_t>> chunks; // 从第几帧起，几帧
    bool sound = false, edited = false;

    void load(const QString &path) {
        file.setFileName(path);
        if (!file.open(QIODevice::ReadOnly)) throw Bad("打不开下载好的文件");
        const auto size = file.size();
        quint32 baseLength = 0, baseSize = 0, baseFlags = 0;
        for (qint64 at = 0; at + 8 <= size;) {
            uchar top[16];
            file.seek(at);
            const auto got = file.read(reinterpret_cast<char *>(top), 16);
            quint64 span = u32(top);
            if (span == 1 && got == 16) span = u64(top + 8);
            if (span == 0) span = quint64(size - at);
            if (span < 8 || span > quint64(size - at)) throw Bad("文件不完整");
            const Box kind{top + 4, nullptr, 0};
            if (kind.is("moov")) {
                if (span > 16 * 1024 * 1024) throw Bad("文件格式不认识");
                file.seek(at);
                head = file.read(qint64(span));
                const auto *raw = reinterpret_cast<const uchar *>(head.constData());
                const auto moov = boxes(raw + 8, head.size() - 8), trak = boxes(need(moov, "trak").body, need(moov, "trak").size);
                tkhd = need(trak, "tkhd");
                const auto box = need(trak, "mdia");
                const auto mdia = boxes(box.body, box.size);
                mdhd = need(mdia, "mdhd");
                hdlr = need(mdia, "hdlr");
                const auto minfBox = need(mdia, "minf");
                const auto minf = boxes(minfBox.body, minfBox.size);
                const auto *video = find(minf, "vmhd"), *audio = find(minf, "smhd");
                if (!video && !audio) throw Bad("文件格式不认识");
                media = video ? *video : *audio;
                sound = !video;
                dinf = need(minf, "dinf");
                const auto stblBox = need(minf, "stbl");
                stsd = need(boxes(stblBox.body, stblBox.size), "stsd");
                enough(mdhd, 24);
                scale = u32(mdhd.body + (mdhd.body[0] ? 20 : 12));
                if (!scale) throw Bad("文件格式不认识");
                // 从哪一刻开始放：有 B 帧时开头要跳过一点点
                if (const auto *edts = find(trak, "edts"))
                    if (const auto list = boxes(edts->body, edts->size); const auto *elst = find(list, "elst")) {
                        const bool wide = elst->body[0] == 1;
                        if (elst->size >= (wide ? 28 : 20) && u32(elst->body + 4) == 1) edited = true, began = std::max<qint64>(0, wide ? qint64(u64(elst->body + 16)) : qint32(u32(elst->body + 12)));
                    }
                if (const auto *mvex = find(moov, "mvex"))
                    if (const auto list = boxes(mvex->body, mvex->size); const auto *trex = find(list, "trex")) { enough(*trex, 24); baseLength = u32(trex->body + 12); baseSize = u32(trex->body + 16); baseFlags = u32(trex->body + 20); }
            } else if (kind.is("moof")) {
                if (span > 64 * 1024 * 1024 || head.isEmpty()) throw Bad("文件格式不认识");
                file.seek(at);
                const auto part = file.read(qint64(span));
                for (const auto &traf : boxes(reinterpret_cast<const uchar *>(part.constData()) + 8, part.size() - 8)) {
                    if (!traf.is("traf")) continue;
                    const auto list = boxes(traf.body, traf.size);
                    const auto tfhd = need(list, "tfhd");
                    enough(tfhd, 8);
                    const auto flags = u32(tfhd.body) & 0xffffff;
                    const uchar *p = tfhd.body + 8, *end = tfhd.body + tfhd.size;
                    const auto take = [&](int n) { if (end - p < n) throw Bad("文件不完整"); const auto *was = p; p += n; return was; };
                    qint64 base = at;
                    auto length_ = baseLength, size_ = baseSize, flags_ = baseFlags;
                    if (flags & 1) base = qint64(u64(take(8)));
                    if (flags & 2) take(4);
                    if (flags & 8) length_ = u32(take(4));
                    if (flags & 16) size_ = u32(take(4));
                    if (flags & 32) flags_ = u32(take(4));
                    qint64 where = base;
                    for (const auto &trun : list) {
                        if (!trun.is("trun")) continue;
                        enough(trun, 8);
                        const auto how = u32(trun.body) & 0xffffff;
                        const auto count = u32(trun.body + 4);
                        p = trun.body + 8;
                        end = trun.body + trun.size;
                        if (how & 1) where = base + qint32(u32(take(4)));
                        const auto opening = how & 4 ? u32(take(4)) : flags_;
                        if (count > 5000000) throw Bad("文件格式不认识");
                        frames.reserve(frames.size() + count);
                        for (quint32 i = 0; i < count; ++i) {
                            Frame frame{where, size_, length_, 0, true};
                            auto bits = i == 0 ? opening : flags_;
                            if (how & 0x100) frame.length = u32(take(4));
                            if (how & 0x200) frame.size = u32(take(4));
                            if (how & 0x400) bits = u32(take(4));
                            if (how & 0x800) frame.shift = qint32(u32(take(4)));
                            frame.key = !(bits & 0x10000);
                            if (where < 0 || where + frame.size > size) throw Bad("文件不完整");
                            where += frame.size;
                            until = std::max(until, length + frame.shift + frame.length);
                            length += frame.length;
                            frames.push_back(frame);
                        }
                    }
                }
            }
            at += qint64(span);
        }
        if (frames.empty()) throw Bad("文件里没有内容");
        // 每一秒左右算一堆，两条轨的堆交错着放，边下边看、拖进度都顺
        size_t from = 0;
        qint64 run = 0;
        for (size_t i = 0; i < frames.size(); ++i) {
            run += frames[i].length;
            // 一堆里的数据在原文件里也得是连着的，抄起来快
            const bool broken = i + 1 < frames.size() && frames[i].at + frames[i].size != frames[i + 1].at;
            if (run >= scale || broken || i + 1 == frames.size()) { chunks.push_back({from, i + 1 - from}); from = i + 1; run = 0; }
        }
    }

    // 这条轨的说明。places 是每一堆在新文件里的位置
    void describe(Out &out, int id, const std::vector<qint64> &places) const {
        const auto trak = out.open("trak");
        const auto shown = (quint64(std::max<qint64>(0, until - began)) * 1000 + scale - 1) / scale;
        {
            // 尺寸、音量照抄，编号和时长换新的
            const auto box = out.open("tkhd");
            const bool wide = tkhd.body[0] == 1;
            enough(tkhd, wide ? 96 : 84);
            const auto *rest = tkhd.body + (wide ? 36 : 24);
            out.u32(3);
            out.u32(0); out.u32(0); out.u32(quint32(id)); out.u32(0); out.u32(quint32(std::min<quint64>(shown, 0xffffffff)));
            out.raw(rest, 60);
            out.shut(box);
        }
        // 原来没写从哪开始，就不写：硬写一个零，有的播放器会找不到第一帧
        if (edited) {
            const auto edts = out.open("edts"), elst = out.open("elst");
            out.u32(0x01000000); out.u32(1); out.u64(shown); out.u64(quint64(began)); out.u32(0x00010000);
            out.shut(elst); out.shut(edts);
        }
        const auto mdia = out.open("mdia");
        {
            const auto box = out.open("mdhd");
            out.u32(0x01000000); out.u64(0); out.u64(0); out.u32(scale); out.u64(quint64(length));
            out.raw(mdhd.body + (mdhd.body[0] ? 32 : 20), 4);
            out.shut(box);
        }
        const auto copy = [&out](const char *name, const Box &from) { const auto box = out.open(name); out.raw(from.body, from.size); out.shut(box); };
        copy("hdlr", hdlr);
        const auto minf = out.open("minf");
        copy(sound ? "smhd" : "vmhd", media);
        copy("dinf", dinf);
        const auto stbl = out.open("stbl");
        copy("stsd", stsd);
        // 相同的值连着的只写一次
        const auto runs = [&](const char *name, quint32 version, auto value) {
            const auto box = out.open(name);
            out.u32(version << 24);
            const auto count = out.data.size();
            out.u32(0);
            quint32 groups = 0;
            for (size_t i = 0; i < frames.size();) {
                size_t j = i + 1;
                while (j < frames.size() && value(frames[j]) == value(frames[i])) ++j;
                out.u32(quint32(j - i)); out.u32(quint32(value(frames[i])));
                ++groups;
                i = j;
            }
            qToBigEndian(groups, out.data.data() + count);
            out.shut(box);
        };
        runs("stts", 0, [](const Frame &f) { return f.length; });
        if (std::any_of(frames.begin(), frames.end(), [](const Frame &f) { return f.shift != 0; }))
            runs("ctts", std::any_of(frames.begin(), frames.end(), [](const Frame &f) { return f.shift < 0; }) ? 1 : 0, [](const Frame &f) { return f.shift; });
        if (const auto keys = std::count_if(frames.begin(), frames.end(), [](const Frame &f) { return f.key; }); size_t(keys) != frames.size()) {
            const auto box = out.open("stss");
            out.u32(0); out.u32(quint32(keys));
            for (size_t i = 0; i < frames.size(); ++i) if (frames[i].key) out.u32(quint32(i + 1));
            out.shut(box);
        }
        {
            const auto box = out.open("stsz");
            out.u32(0); out.u32(0); out.u32(quint32(frames.size()));
            for (const auto &frame : frames) out.u32(frame.size);
            out.shut(box);
        }
        {
            const auto box = out.open("stsc");
            out.u32(0);
            const auto count = out.data.size();
            out.u32(0);
            quint32 groups = 0;
            for (size_t i = 0; i < chunks.size(); ++i)
                if (!i || chunks[i].second != chunks[i - 1].second) { out.u32(quint32(i + 1)); out.u32(quint32(chunks[i].second)); out.u32(1); ++groups; }
            qToBigEndian(groups, out.data.data() + count);
            out.shut(box);
        }
        {
            const auto box = out.open("co64");
            out.u32(0); out.u32(quint32(places.size()));
            for (const auto at : places) out.u64(quint64(at));
            out.shut(box);
        }
        out.shut(stbl); out.shut(minf); out.shut(mdia); out.shut(trak);
    }
};
}

QString joinTracks(const QString &picture, const QString &sound, const QString &target, const std::atomic<bool> &stop, const std::function<void(double)> &progress) {
    try {
        std::vector<std::unique_ptr<Track>> tracks;
        for (const auto &path : {picture, sound})
            if (!path.isEmpty()) { tracks.push_back(std::make_unique<Track>()); tracks.back()->load(path); }
        struct Turn { size_t track, chunk; double at; };
        std::vector<Turn> order;
        std::vector<std::vector<qint64>> places(tracks.size());
        qint64 total = 0;
        for (size_t t = 0; t < tracks.size(); ++t) {
            double at = 0;
            const auto &track = *tracks[t];
            places[t].resize(track.chunks.size());
            for (size_t c = 0; c < track.chunks.size(); ++c) {
                order.push_back({t, c, at});
                for (size_t i = 0; i < track.chunks[c].second; ++i) { const auto &frame = track.frames[track.chunks[c].first + i]; at += double(frame.length) / track.scale; total += frame.size; }
            }
        }
        std::stable_sort(order.begin(), order.end(), [](const Turn &a, const Turn &b) { return a.at < b.at; });
        const auto weigh = [&](const Turn &turn) { const auto &track = *tracks[turn.track]; qint64 size = 0; for (size_t i = 0; i < track.chunks[turn.chunk].second; ++i) size += track.frames[track.chunks[turn.chunk].first + i].size; return size; };
        // 说明放在最前面，它有多长要先算一遍：位置是定长的，填零量出来的长度就是准的
        const auto build = [&] {
            Out out;
            const auto ftyp = out.open("ftyp");
            out.data.append("isom", 4); out.u32(512); out.data.append("isomiso2mp41", 12);
            out.shut(ftyp);
            const auto moov = out.open("moov"), mvhd = out.open("mvhd");
            quint64 longest = 0;
            for (const auto &track : tracks) longest = std::max(longest, (quint64(std::max<qint64>(0, track->until - track->began)) * 1000 + track->scale - 1) / track->scale);
            out.u32(0); out.u32(0); out.u32(0); out.u32(1000); out.u32(quint32(std::min<quint64>(longest, 0xffffffff))); out.u32(0x00010000); out.u16(0x0100);
            for (int i = 0; i < 5; ++i) out.u16(0);
            for (const quint32 v : {0x00010000u, 0u, 0u, 0u, 0x00010000u, 0u, 0u, 0u, 0x40000000u}) out.u32(v);
            for (int i = 0; i < 6; ++i) out.u32(0);
            out.u32(quint32(tracks.size() + 1));
            out.shut(mvhd);
            for (size_t t = 0; t < tracks.size(); ++t) tracks[t]->describe(out, int(t + 1), places[t]);
            out.shut(moov);
            return out;
        };
        const auto start = build().data.size() + 16;
        qint64 at = start;
        for (const auto &turn : order) { places[turn.track][turn.chunk] = at; at += weigh(turn); }
        auto out = build();
        out.u32(1); out.data.append("mdat", 4); out.u64(quint64(total) + 16);
        QFile file(target);
        if (!file.open(QIODevice::WriteOnly) || file.write(out.data) != out.data.size()) throw Bad("写不进保存的文件夹");
        qint64 done = 0;
        for (const auto &turn : order) {
            if (stop) { file.close(); file.remove(); return QStringLiteral("已停下"); }
            auto &track = *tracks[turn.track];
            const auto size = weigh(turn);
            track.file.seek(track.frames[track.chunks[turn.chunk].first].at);
            const auto data = track.file.read(size);
            if (data.size() != size) throw Bad("文件不完整");
            if (file.write(data) != size) { file.close(); file.remove(); throw Bad("硬盘写不下了"); }
            done += size;
            if (progress) progress(double(done) / std::max<qint64>(1, total));
        }
        if (!file.flush()) { file.close(); file.remove(); throw Bad("硬盘写不下了"); }
        return {};
    } catch (const Bad &bad) {
        return QString::fromUtf8(bad.what());
    }
}
