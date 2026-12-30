#include "grab.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>

static constexpr int pieceSize = 2 * 1024 * 1024;

Grab::Grab(QNetworkAccessManager *net, const QStringList &urls, const QString &path, const QString &who, int most) : Fleet(net, urls, pieceSize, most, true), m_file(path), m_who(who) {
    // 上次记的是同一个东西才接着取
    QFile sheet(path + ".json");
    if (!sheet.open(QIODevice::ReadOnly) || !QFile::exists(path)) return;
    const auto old = QJsonDocument::fromJson(sheet.readAll()).object();
    const auto total = old["total"].toInteger();
    const auto bits = QByteArray::fromBase64(old["parts"].toString().toLatin1());
    const auto count = (total + pieceSize - 1) / pieceSize;
    if (old["who"].toString() != who || old["piece"].toInt() != pieceSize || total <= 0 || bits.size() != (count + 7) / 8 || QFile(path).size() != total) return;
    setTotal(total);
    m_parts = QBitArray::fromBits(bits.constData(), count);
    for (int n = 0; n < count; ++n) if (m_parts.testBit(n)) m_have += lengthOf(n);
}

void Grab::clean(const QString &path) { QFile::remove(path); QFile::remove(path + ".json"); }

void Grab::go() {
    if (!m_file.open(QIODevice::ReadWrite)) return emit failed(QStringLiteral("写不进保存的文件夹"));
    if (total() >= 0 && m_have == total()) { m_done = true; m_file.close(); emit moved(); return emit finished(); }
    begin();
}

void Grab::rest() {
    halt();
    if (m_done || !m_file.isOpen()) return;
    note();
    m_file.close();
}

QString Grab::sized(qint64 total) {
    m_parts = QBitArray(count());
    // 先把地方占好，后面哪块先到都能写
    return m_file.resize(total) ? QString() : QStringLiteral("硬盘写不下了");
}

int Grab::next() {
    while (m_from < m_parts.size() && m_parts.testBit(m_from)) ++m_from;
    for (int n = m_from; n < m_parts.size(); ++n) if (!m_parts.testBit(n) && !flying(n)) return n;
    return -1;
}

void Grab::got(int n, qint64 at, const char *data, qint64 size) {
    if (!m_file.seek(qint64(n) * pieceSize + at) || m_file.write(data, size) != size) return lost(QStringLiteral("硬盘写不下了"));
    m_have += size;
    emit moved();
}

void Grab::full(int n) {
    m_parts.setBit(n);
    if (!m_noted.isValid() || m_noted.elapsed() > 2000) note();
    if (m_parts.count(true) < m_parts.size()) return;
    m_done = true;
    halt();
    note();
    m_file.close();
    emit finished();
}

void Grab::lost(const QString &why) {
    if (m_done) return;
    rest();
    emit failed(why);
}

void Grab::note() {
    if (total() < 0) return;
    // 数据先落到硬盘，再记「有了」
    m_file.flush();
    m_noted.start();
    QSaveFile sheet(m_file.fileName() + ".json");
    if (!sheet.open(QIODevice::WriteOnly)) return;
    const QByteArray bits(m_parts.bits(), (m_parts.size() + 7) / 8);
    sheet.write(QJsonDocument(QJsonObject{{"who", m_who}, {"total", total()}, {"piece", pieceSize}, {"parts", QString::fromLatin1(bits.toBase64())}}).toJson(QJsonDocument::Compact));
    sheet.commit();
}
