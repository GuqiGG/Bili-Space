#include "vault.h"

#ifdef Q_OS_WIN
#include <windows.h>
#include <bcrypt.h>
#include <wincrypt.h>

static QByteArray take(DATA_BLOB &out) {
    QByteArray bytes(reinterpret_cast<const char *>(out.pbData), qsizetype(out.cbData));
    SecureZeroMemory(out.pbData, out.cbData);
    LocalFree(out.pbData);
    return bytes;
}

QByteArray vault::seal(const QByteArray &plain) {
    DATA_BLOB in{DWORD(plain.size()), reinterpret_cast<BYTE *>(const_cast<char *>(plain.data()))}, out{};
    if (!CryptProtectData(&in, L"Bili-Space account", nullptr, nullptr, nullptr, CRYPTPROTECT_UI_FORBIDDEN, &out)) return {};
    return take(out).toBase64();
}

QByteArray vault::unseal(const QByteArray &sealed) {
    auto bytes = QByteArray::fromBase64(sealed);
    if (bytes.isEmpty()) return {};
    DATA_BLOB in{DWORD(bytes.size()), reinterpret_cast<BYTE *>(bytes.data())}, out{};
    if (!CryptUnprotectData(&in, nullptr, nullptr, nullptr, nullptr, CRYPTPROTECT_UI_FORBIDDEN, &out)) return {};
    return take(out);
}

QByteArray vault::envelope(const QByteArray &pem, QByteArray plain) {
    BYTE der[2048];
    DWORD size = sizeof der, room = 0;
    CERT_PUBLIC_KEY_INFO *info = nullptr;
    BCRYPT_KEY_HANDLE key = nullptr;
    QByteArray sealed;
    if (CryptStringToBinaryA(pem.constData(), DWORD(pem.size()), CRYPT_STRING_BASE64HEADER, der, &size, nullptr, nullptr)
        && CryptDecodeObjectEx(X509_ASN_ENCODING, X509_PUBLIC_KEY_INFO, der, size, CRYPT_DECODE_ALLOC_FLAG, nullptr, &info, &room)
        && CryptImportPublicKeyInfoEx2(X509_ASN_ENCODING, info, 0, nullptr, &key)) {
        ULONG need = 0;
        auto *in = reinterpret_cast<PUCHAR>(plain.data());
        if (!BCryptEncrypt(key, in, ULONG(plain.size()), nullptr, nullptr, 0, nullptr, 0, &need, BCRYPT_PAD_PKCS1)) {
            sealed.resize(need);
            if (BCryptEncrypt(key, in, ULONG(plain.size()), nullptr, nullptr, 0, reinterpret_cast<PUCHAR>(sealed.data()), need, &need, BCRYPT_PAD_PKCS1)) sealed.clear();
        }
    }
    if (key) BCryptDestroyKey(key);
    if (info) LocalFree(info);
    SecureZeroMemory(plain.data(), size_t(plain.size()));
    return sealed.toBase64();
}
#else
#include <QLibrary>
#include <QMessageAuthenticationCode>
#include <QRandomGenerator>
#include <algorithm>
#include <array>
#include <vector>

// ---------- 钥匙放在哪
static QByteArray fresh(int size) {
    QByteArray out(size, 0);
    for (auto &c : out) c = char(QRandomGenerator::system()->bounded(256));
    return out;
}
#ifdef Q_OS_MACOS
#include <Security/Security.h>
static CFMutableDictionaryRef entry() {
    const auto ask = CFDictionaryCreateMutable(nullptr, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CFDictionarySetValue(ask, kSecClass, kSecClassGenericPassword);
    CFDictionarySetValue(ask, kSecAttrService, CFSTR("Bili-Space"));
    CFDictionarySetValue(ask, kSecAttrAccount, CFSTR("accounts"));
    return ask;
}
static QByteArray recall() {
    const auto ask = entry();
    CFDictionarySetValue(ask, kSecReturnData, kCFBooleanTrue);
    CFTypeRef got = nullptr;
    QByteArray key;
    if (SecItemCopyMatching(ask, &got) == errSecSuccess && got) key = QByteArray::fromRawCFData(static_cast<CFDataRef>(got)), key.detach();
    if (got) CFRelease(got);
    CFRelease(ask);
    return key;
}
static bool remember(const QByteArray &key) {
    const auto ask = entry();
    const auto data = key.toCFData();
    CFDictionarySetValue(ask, kSecValueData, data);
    CFDictionarySetValue(ask, kSecAttrLabel, CFSTR("Bili-Space"));
    const bool good = SecItemAdd(ask, nullptr) == errSecSuccess;
    CFRelease(data);
    CFRelease(ask);
    return good;
}
#else
// 桌面自带的密码库（GNOME 钥匙环、KWallet）都认 libsecret。用到才加载，没装也不影响别的
namespace {
struct Attribute { const char *name; int type; };
struct Schema { const char *name; int flags; Attribute attributes[32]; int reserved; void *reserved1, *reserved2, *reserved3, *reserved4, *reserved5, *reserved6, *reserved7; };
const Schema schema{"top.gvqi.BiliSpace", 0, {{"kind", 0}, {nullptr, 0}}, 0, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr};
struct Secret {
    char *(*lookup)(const Schema *, void *, void **, ...) = nullptr;
    int (*store)(const Schema *, const char *, const char *, const char *, void *, void **, ...) = nullptr;
    void (*release)(char *) = nullptr;
    Secret() {
        QLibrary library("secret-1", 0);
        lookup = reinterpret_cast<decltype(lookup)>(library.resolve("secret_password_lookup_sync"));
        store = reinterpret_cast<decltype(store)>(library.resolve("secret_password_store_sync"));
        release = reinterpret_cast<decltype(release)>(library.resolve("secret_password_free"));
    }
    explicit operator bool() const { return lookup && store && release; }
};
}
static const Secret &secret() { static const Secret it; return it; }
static QByteArray recall() {
    if (!secret()) return {};
    char *got = secret().lookup(&schema, nullptr, nullptr, "kind", "accounts", nullptr);
    const auto key = QByteArray::fromBase64(QByteArray(got));
    if (got) secret().release(got);
    return key;
}
static bool remember(const QByteArray &key) { return secret() && secret().store(&schema, "default", "Bili-Space", key.toBase64().constData(), nullptr, nullptr, "kind", "accounts", nullptr); }
#endif
// 拿不到钥匙串就是空的：宁可不保存，也不明文写盘
static const QByteArray &key() {
    static QByteArray held;
    if (!vault::spare.isEmpty()) return vault::spare;
    if (held.size() == 32) return held;
    held = recall();
    if (held.size() != 32) {
        held = fresh(32);
        if (!remember(held)) held.clear();
    }
    return held;
}
static QByteArray derive(const char *use) { return QMessageAuthenticationCode::hash(use, key(), QCryptographicHash::Sha256); }

// ---------- ChaCha20（RFC 8439）
static QByteArray stream(const QByteArray &key, const QByteArray &nonce, QByteArray data) {
    const auto word = [](const QByteArray &from, int at) { quint32 v = 0; for (int i = 3; i >= 0; --i) v = v << 8 | quint8(from[at * 4 + i]); return v; };
    const auto turn = [](quint32 v, int by) { return v << by | v >> (32 - by); };
    std::array<quint32, 16> begin{0x61707865, 0x3320646e, 0x79622d32, 0x6b206574};
    for (int i = 0; i < 8; ++i) begin[size_t(4 + i)] = word(key, i);
    for (int i = 0; i < 3; ++i) begin[size_t(13 + i)] = word(nonce, i);
    for (qsizetype from = 0; from < data.size(); from += 64, ++begin[12]) {
        auto s = begin;
        const auto quarter = [&](size_t a, size_t b, size_t c, size_t d) {
            s[a] += s[b]; s[d] = turn(s[d] ^ s[a], 16);
            s[c] += s[d]; s[b] = turn(s[b] ^ s[c], 12);
            s[a] += s[b]; s[d] = turn(s[d] ^ s[a], 8);
            s[c] += s[d]; s[b] = turn(s[b] ^ s[c], 7);
        };
        for (int i = 0; i < 10; ++i) {
            quarter(0, 4, 8, 12); quarter(1, 5, 9, 13); quarter(2, 6, 10, 14); quarter(3, 7, 11, 15);
            quarter(0, 5, 10, 15); quarter(1, 6, 11, 12); quarter(2, 7, 8, 13); quarter(3, 4, 9, 14);
        }
        for (qsizetype i = 0; i < 64 && from + i < data.size(); ++i) {
            const quint32 v = s[size_t(i / 4)] + begin[size_t(i / 4)];
            data[from + i] = char(quint8(data[from + i]) ^ quint8(v >> (i % 4 * 8)));
        }
    }
    return data;
}

QByteArray vault::seal(const QByteArray &plain) {
    if (key().isEmpty()) return {};
    const auto nonce = fresh(12), body = nonce + stream(derive("seal"), nonce, plain);
    return (body + QMessageAuthenticationCode::hash(body, derive("sign"), QCryptographicHash::Sha256)).toBase64();
}
QByteArray vault::unseal(const QByteArray &sealed) {
    const auto all = QByteArray::fromBase64(sealed);
    if (all.size() < 44 || key().isEmpty()) return {};
    const auto body = all.first(all.size() - 32);
    // 被改过的、不是这台电脑存的，都打不开
    if (QMessageAuthenticationCode::hash(body, derive("sign"), QCryptographicHash::Sha256) != all.last(32)) return {};
    return stream(derive("seal"), body.first(12), body.sliced(12));
}

// ---------- RSA 只做加密这一半：m 的 e 次方，除以 n 的余数
namespace {
using Big = std::vector<quint32>; // 低位在前
Big big(const QByteArray &bytes) {
    Big out(size_t(bytes.size() + 3) / 4, 0);
    for (qsizetype i = 0; i < bytes.size(); ++i) out[size_t(i) / 4] |= quint32(quint8(bytes[bytes.size() - 1 - i])) << (i % 4 * 8);
    return out;
}
// a 加 b，再减到比 n 小。a、b 都已经比 n 小
void add(Big &a, const Big &b, const Big &n) {
    quint64 carry = 0;
    for (size_t i = 0; i < n.size(); ++i) { carry += quint64(a[i]) + b[i]; a[i] = quint32(carry); carry >>= 32; }
    bool more = carry;
    if (!more) {
        more = true;
        for (size_t i = n.size(); i-- > 0;) if (a[i] != n[i]) { more = a[i] > n[i]; break; }
    }
    if (!more) return;
    qint64 borrow = 0;
    for (size_t i = 0; i < n.size(); ++i) { borrow += qint64(a[i]) - n[i]; a[i] = quint32(borrow); borrow >>= 32; }
}
Big times(const Big &a, const Big &b, const Big &n) {
    Big out(n.size(), 0);
    for (size_t i = n.size() * 32; i-- > 0;) {
        add(out, Big(out), n);
        if (b[i / 32] >> (i % 32) & 1) add(out, a, n);
    }
    return out;
}
// 从 DER 里取下一个东西的内容，at 挪到它后面；into 时停在它里面
QByteArray next(const QByteArray &der, qsizetype &at, bool into = false) {
    if (at + 2 > der.size()) return {};
    ++at;
    qsizetype size = quint8(der[at++]);
    if (size & 0x80) { int count = int(size & 0x7f); size = 0; while (count-- > 0 && at < der.size()) size = size << 8 | quint8(der[at++]); }
    if (size < 0 || at + size > der.size()) return {};
    const auto body = der.mid(at, size);
    if (!into) at += size;
    return body;
}
}

QByteArray vault::envelope(const QByteArray &pem, QByteArray plain) {
    QByteArray text;
    for (const auto &line : pem.split('\n')) if (!line.startsWith('-')) text += line.trimmed();
    const auto der = QByteArray::fromBase64(text);
    qsizetype at = 0;
    next(der, at, true);
    next(der, at); // 算法
    const auto bits = next(der, at);
    if (bits.size() < 20) return {};
    qsizetype in = 1; // 第一个字节是「最后几位没用上」
    next(bits, in, true);
    auto modulus = next(bits, in);
    const auto power = next(bits, in);
    while (modulus.startsWith('\0')) modulus.remove(0, 1);
    const auto size = modulus.size();
    if (size < 64 || power.isEmpty() || power.size() > 4 || plain.size() > size - 11) return {};
    // PKCS#1 v1.5：00 02 一串不为零的随机数 00 内容
    QByteArray padded("\0\2", 2);
    while (padded.size() < size - plain.size() - 1) padded += char(QRandomGenerator::system()->bounded(1, 256));
    padded += '\0';
    padded += plain;
    plain.fill('\0');
    const auto n = big(modulus);
    auto base = big(padded);
    base.resize(n.size());
    quint32 e = 0;
    for (const char c : power) e = e << 8 | quint8(c);
    Big out = base;
    int top = 31;
    while (top > 0 && !(e >> top & 1)) --top;
    for (int i = top - 1; i >= 0; --i) { out = times(out, out, n); if (e >> i & 1) out = times(out, base, n); }
    QByteArray sealed(size, 0);
    for (qsizetype i = 0; i < size; ++i) sealed[size - 1 - i] = char(out[size_t(i) / 4] >> (i % 4 * 8));
    return sealed.toBase64();
}
#endif
