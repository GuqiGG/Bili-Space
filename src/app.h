#pragma once
#include <QHash>
#include <QTemporaryDir>
#include <memory>
#include <QObject>
#include <QStringList>
#include <QUrl>
#include <QWindow>
#include <QVariantList>

class Prefs;

// QML 用得到的系统能力和常量
class QNetworkAccessManager;
class QNetworkReply;
class App : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString version READ version CONSTANT)
    Q_PROPERTY(QString displayFont READ displayFont CONSTANT)
    Q_PROPERTY(QVariantList pages READ pages CONSTANT)
    Q_PROPERTY(bool reduceMotion READ reduceMotion NOTIFY reduceMotionChanged)
    Q_PROPERTY(bool testing READ testing CONSTANT)
    // 首页壁纸的地址，没选过是空的
    Q_PROPERTY(QUrl wallpaper READ wallpaper NOTIFY wallpaperChanged)
public:
    App(Prefs *prefs, QString displayFont, const QString &folder, bool testing, QObject *parent = nullptr);
    QString version() const { return QStringLiteral(BILI_VERSION); }
    QString displayFont() const { return m_displayFont; }
    QVariantList pages() const;
    bool reduceMotion() const { return m_reduceMotion; }
    bool testing() const { return m_testing; }

    QUrl wallpaper() const;
    // 压到 2560 以内存一份自己的，原图移走也不影响
    Q_INVOKABLE bool setWallpaper(const QUrl &file);
    Q_INVOKABLE void clearWallpaper();
    // 把网上的一张图存到选好的位置
    Q_INVOKABLE void keep(const QUrl &address, const QUrl &file);
    Q_INVOKABLE void copyImage(const QUrl &address);
    Q_INVOKABLE void film(const QString &address);
    // 无边框的小窗也要圆角
    Q_INVOKABLE void soften(QWindow *window) const;
    Q_INVOKABLE void openUrl(const QUrl &url) const;
    Q_INVOKABLE void openDataFolder() const;
    // 打开自己数据文件夹里的一个文件夹
    Q_INVOKABLE void openFolder(const QString &path) const;
    // 只在自动测试里有用：在测试文件夹里放一个空文件，或者看它在不在
    Q_INVOKABLE bool testFile(const QString &name, bool make) const;
    // 分享用的短链接（b23.tv）指向哪。只看它要转去哪，不真的打开
    Q_INVOKABLE void unfold(const QUrl &url);
    // 剪贴板里有图时存成临时文件，给出地址；没有就是空的
    Q_INVOKABLE QUrl pasted() const;
    Q_INVOKABLE void copy(const QString &text);
    // 剪贴板里的字。自己刚复制的不算，测试时不看用户的
    Q_INVOKABLE QString clip() const;
    // 搜索框空着时鼠标放上去出现的那些话
    Q_INVOKABLE QString nextQuip();
    // 设置搜索用：全角半角、大小写统一
    Q_INVOKABLE QString fold(const QString &text) const { return text.normalized(QString::NormalizationForm_KC).toLower(); }

signals:
    void kept(bool good);
    void copied(bool good);
    // 动图下好了，file 是临时文件的地址，空的是没下成
    void filmed(const QString &address, const QString &file);
    // to 是空的：没问到
    void unfolded(const QString &url, const QString &to);
    void reduceMotionChanged();
    void wallpaperChanged();

private:
    void readMotion();
    Prefs *m_prefs;
    QString m_displayFont, m_wallpaper, m_folder;
    int m_wallpaperTurn = 0;
    QStringList m_quips;
    int m_lastQuip = -1;
    QNetworkReply *fetchImage(const QUrl &address);
    std::unique_ptr<QTemporaryDir> m_reels;
    // 下过的动图：地址 → 文件，正在下的是空的
    QHash<QString, QString> m_films;
    QNetworkAccessManager *m_net = nullptr;
    bool m_reduceMotion = false, m_testing;
    QString m_copied;
};
