// 测试合并用的小程序：join-lab 画面 声音 输出
#include <QCoreApplication>
#include <QTextStream>

#include "../../src/download/join.h"

int main(int argc, char *argv[]) {
    QCoreApplication app(argc, argv);
    const auto args = app.arguments();
    std::atomic<bool> stop{false};
    const auto why = joinTracks(args.value(1), args.value(2) == "-" ? QString() : args.value(2), args.value(3), stop);
    QTextStream(stdout) << (why.isEmpty() ? QStringLiteral("ok") : why) << Qt::endl;
    return why.isEmpty() ? 0 : 1;
}
