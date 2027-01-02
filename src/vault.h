#pragma once
#include <QByteArray>

// 登录资料的保险箱，只有这台电脑上的这个用户能打开。Windows 用系统自带的加密；
// Mac 和 Linux 把一把随机钥匙放进系统的钥匙串，资料用它加密以后再写盘
namespace vault {
QByteArray seal(const QByteArray &plain);
QByteArray unseal(const QByteArray &sealed);
// 用 B站给的公钥加密（RSA，PKCS#1 v1.5），和网页登录时一样，回来的是 base64。做不到就是空的
QByteArray envelope(const QByteArray &pem, QByteArray plain);
// 自动测试用的钥匙，不去碰用户的钥匙串
inline QByteArray spare;
}
