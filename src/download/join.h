#pragma once
#include <QString>
#include <atomic>
#include <functional>

// B站把画面和声音分成两个文件，这里合成一个普通的 MP4。只搬数据，不重新编码，所以快、画质一点不变，
// AVC、HEVC、AV1、AAC 都一样处理。sound 可以是空的。返回空就是成功，不然是原因
QString joinTracks(const QString &picture, const QString &sound, const QString &target, const std::atomic<bool> &stop, const std::function<void(double)> &progress = {});
