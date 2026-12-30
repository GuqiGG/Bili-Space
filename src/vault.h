#pragma once
#include <QByteArray>

// 登录资料的保险箱。用 Windows 自带的加密，只有这台电脑上的这个 Windows 用户能打开。
namespace vault {
QByteArray seal(const QByteArray &plain);
QByteArray unseal(const QByteArray &sealed);
// 用 B站给的公钥加密（RSA，PKCS#1 v1.5），和网页登录时一样，回来的是 base64。做不到就是空的
QByteArray envelope(const QByteArray &pem, QByteArray plain);
}
