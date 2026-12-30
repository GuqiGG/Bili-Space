// 画质增强的实验台：不开软件，直接拿图片测每一步的结果和耗时
//   frame-lab rtx 图.png 宽 高 out.png       NVIDIA 超分（另存一张不开的 out.png.off.png）
//   frame-lab up 方式 图.png 宽 高 out.png   方式：plain anime anime-fine general
//   frame-lab rife a.png b.png 内部宽 内部高 t out.png
//   frame-lab flow a.png b.png 宽 高 t 前缀   只跑网络，读回光流和遮罩（核对数值用）
#include "../../src/frame/rife.h"
#include "../../src/frame/upscale.h"

#include <QCoreApplication>
#include <QElapsedTimer>
#include <QFile>
#include <QImage>
#include <cstdio>

static QByteArray bytes(const QString &path) { QFile file(path); return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray(); }
static Picture load(Gpu &gpu, const QString &path) {
    const auto image = QImage(path).convertToFormat(QImage::Format_RGBA8888);
    auto out = gpu.picture(image.width(), image.height(), DXGI_FORMAT_R8G8B8A8_UNORM, Gpu::Shared);
    if (!out || image.isNull()) { printf("读不了 %s\n", qPrintable(path)); exit(3); }
    gpu.context()->UpdateSubresource(out.it.Get(), 0, nullptr, image.constBits(), UINT(image.bytesPerLine()), 0);
    return out;
}
static void save(Gpu &gpu, const Picture &from, const QString &path) {
    const auto data = gpu.read(from.it.Get(), 4);
    QImage(reinterpret_cast<const uchar *>(data.constData()), from.w, from.h, from.w * 4, QImage::Format_RGBA8888).convertToFormat(QImage::Format_RGB32).save(path);
}

int main(int argc, char **argv) {
    setvbuf(stdout, nullptr, _IONBF, 0);
    QCoreApplication app(argc, argv);
    const auto args = app.arguments();
    const auto gpu = Gpu::open();
    if (!gpu || args.size() < 3) return 1;
    const QString ai = QCoreApplication::applicationDirPath() + "/../assets/ai/";
    printf("%s rtx=%d\n", qPrintable(gpu->name()), gpu->rtx());
    const auto plain = DXGI_FORMAT_R8G8B8A8_UNORM;
    QElapsedTimer clock;
    if (args[1] == "rtx" || args[1] == "up") {
        const bool rtx = args[1] == "rtx";
        const auto way = rtx ? QStringLiteral("rtx") : args[2];
        const int i = rtx ? 2 : 3;
        const auto from = load(*gpu, args[i]);
        const auto to = gpu->picture(args[i + 1].toInt(), args[i + 2].toInt(), plain, Gpu::Shared);
        Upscale up(*gpu, bytes(ai + "ravu-lite-ar-r3.lut"));
        if (rtx) printf("works=%d\n", up.rtxWorks());
        const double detail = qEnvironmentVariable("DETAIL", "1").toDouble();
        clock.start();
        up.shape({from.w, from.h}, {to.w, to.h}, rtx ? Upscale::Rtx : way == "plain" ? Upscale::Plain : way.startsWith("anime") ? Upscale::Anime : Upscale::General, way.endsWith("fine"), detail, qEnvironmentVariable("POLISH", "0").toDouble());
        printf("shape %lld ms\n", clock.restart());
        for (int k = 0; k < 40; ++k) { up.run(from, to); gpu->settle(); }
        printf("ok=%d gpu=%.2f ms wall=%.2f ms\n", gpu->good(), up.cost(), double(clock.elapsed()) / 40);
        save(*gpu, to, args[i + 3]);
    } else {
        Rife rife(*gpu, bytes(ai + "rife-v4.25-lite.f16.bin"), bytes(ai + "rife-v4.25-lite.json"));
        const auto a = load(*gpu, args[2]), b = load(*gpu, args[3]);
        const QSize inner(args[4].toInt(), args[5].toInt());
        const double t = args[6].toDouble();
        clock.start();
        const auto ra = rife.prepare(a, inner), rb = rife.prepare(b, inner);
        printf("weights=%d plan %lld ms\n", rife.good(), clock.restart());
        const auto out = gpu->picture(a.w, a.h, plain, Gpu::Shared);
        const int runs = args[1] == "flow" ? 1 : 60;
        for (int k = 0; k < runs; ++k) { rife.between(*ra, *rb, t, a, b, out); gpu->settle(); }
        printf("ok=%d gpu=%.2f ms wall=%.2f ms\n", gpu->good(), rife.cost(inner), double(clock.elapsed()) / runs);
        if (args[1] == "flow") {
            QFile f(args[7] + ".flow"), m(args[7] + ".mask");
            if (f.open(QIODevice::WriteOnly) && m.open(QIODevice::WriteOnly)) { f.write(rife.flow(inner)); m.write(rife.mask(inner)); }
        } else save(*gpu, out, args[7]);
    }
    return gpu->good() ? 0 : 2;
}
