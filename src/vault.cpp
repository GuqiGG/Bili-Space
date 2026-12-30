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
// 其他系统还没接钥匙串。宁可不保存，也不明文写盘
QByteArray vault::seal(const QByteArray &) { return {}; }
QByteArray vault::unseal(const QByteArray &) { return {}; }
QByteArray vault::envelope(const QByteArray &, QByteArray) { return {}; }
#endif
