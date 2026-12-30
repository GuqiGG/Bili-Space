#include "fonts.h"

#include <QFontDatabase>
#include <QGuiApplication>
#include <QtGui/private/qfontdatabase_p.h>
#include <QtGui/private/qguiapplication_p.h>
#include <qpa/qplatformfontdatabase.h>
#include <qpa/qplatformintegration.h>
#ifdef Q_OS_WIN
#include <QtGui/private/qwindowsdirectwritefontdatabase_p.h>
#include <wrl/client.h>

// Qt 把「名字 → DirectWrite 的字体族」存在一个私有成员里，没有公开的办法往里放。
// 显式实例化模板时可以写私有成员的名字（C++ 标准允许），借这个拿到它
struct Kept {
    using type = QHash<QString, IDWriteFontFamily *> QWindowsDirectWriteFontDatabase::*;
    friend type reach(Kept);
};
template <class Tag, typename Tag::type Member> struct Open { friend typename Tag::type reach(Tag) { return Member; } };
template struct Open<Kept, &QWindowsDirectWriteFontDatabase::m_populatedFonts>;
#endif

static const char *const wanted[] = {"Segoe UI Symbol", "Microsoft YaHei UI", "Microsoft YaHei", "Microsoft YaHei Light", "Microsoft YaHei UI Light", "Segoe UI", "Yu Gothic UI", "Malgun Gothic", "Microsoft JhengHei UI", "Leelawadee UI", "Nirmala UI", "Segoe UI Historic", "Cambria Math", "Ebrima", "Gadugi", "Mongolian Baiti", "Myanmar Text", "Microsoft Himalaya", "Microsoft Yi Baiti", "Sylfaen", "MV Boli", "Javanese Text", "Segoe UI Emoji", "Segoe Fluent Icons", "SimSun-ExtB", "SimSun-ExtG", "MingLiU-ExtB", "SimHei", "SimSun", "NSimSun", "FangSong", "KaiTi", "Consolas", "Arial", "Tahoma"};

void fonts::gather() {
#ifdef Q_OS_WIN
    using Microsoft::WRL::ComPtr;
    auto *db = QFontDatabasePrivate::instance();
    auto *platform = dynamic_cast<QWindowsDirectWriteFontDatabase *>(QGuiApplicationPrivate::platformIntegration()->fontDatabase());
    if (!platform || db->populated) return;
    ComPtr<IDWriteFactory> factory;
    ComPtr<IDWriteFontCollection> all;
    if (FAILED(DWriteCreateFactory(DWRITE_FACTORY_TYPE_SHARED, __uuidof(IDWriteFactory), reinterpret_cast<IUnknown **>(factory.GetAddressOf()))) || FAILED(factory->GetSystemFontCollection(&all))) return;
    auto &kept = platform->*reach(Kept{});
    int got = 0;
    const auto take = [&](const QString &name) {
        UINT32 at = 0;
        BOOL there = FALSE;
        if (kept.contains(name) || FAILED(all->FindFamilyName(reinterpret_cast<const wchar_t *>(name.utf16()), &at, &there)) || !there) return;
        IDWriteFontFamily *family = nullptr;
        if (FAILED(all->GetFontFamily(at, &family))) return;
        kept.insert(name, family);
        QPlatformFontDatabase::registerFontFamily(name);
        ++got;
    };
    for (const auto *name : wanted) take(QString::fromLatin1(name));
    take(QGuiApplication::font().family());
    // 告诉 Qt 已经登记过了，它就不再翻全部。一个都没找到时还是让它自己来
    if (got > 3) db->populated = true;
#endif
}

static void fill(const QString &display) {
#if defined(Q_OS_WIN)
    // 前面的先找。没装的 Qt 会自己跳过
    const QStringList base{"Segoe UI Symbol", "Microsoft YaHei UI", "Segoe UI", "Yu Gothic UI", "Malgun Gothic", "Microsoft JhengHei UI", "Leelawadee UI", "Nirmala UI", "Segoe UI Historic", "Cambria Math", "Ebrima", "Gadugi", "Mongolian Baiti", "Myanmar Text", "Microsoft Himalaya", "Microsoft Yi Baiti", "Sylfaen", "MV Boli", "Javanese Text", "Segoe UI Emoji", "Segoe Fluent Icons"};
    const QStringList han{"Microsoft YaHei UI", "Microsoft JhengHei UI", "Yu Gothic UI", "Malgun Gothic", "SimSun-ExtB", "SimSun-ExtG", "MingLiU-ExtB", "SimSun", "Segoe UI Symbol"};
    const QStringList emoji{"Segoe UI Emoji", "Segoe UI Symbol"};
    QStringList mains{display, "Microsoft YaHei UI", "Microsoft YaHei", "Microsoft YaHei Light", "SimHei", "SimSun", "NSimSun", "FangSong", "Consolas", "Segoe UI", QGuiApplication::font().family(), QString()};
#else
    return;
#endif
#if defined(Q_OS_WIN)
    mains.removeDuplicates();
    auto *db = QFontDatabasePrivate::instance();
    db->fallbacksCache.setMaxCost(1 << 16);
    for (const auto &main : std::as_const(mains))
        for (const auto style : {QFont::StyleNormal, QFont::StyleItalic})
            for (int script = 0; script < int(QFontDatabasePrivate::ScriptCount); ++script) {
                auto list = script == int(QFontDatabasePrivate::Script_Emoji) ? emoji : script == QChar::Script_Han || script == QChar::Script_Bopomofo ? han : base;
                list.removeAll(main);
                db->fallbacksCache.insert({main, style, QFont::AnyStyle, script}, new QStringList(list));
            }
#endif
}

void fonts::teach(const QString &display) {
    fill(display);
    // 系统里装了、删了字体，Qt 会把这张表清掉，再填一次
    QObject::connect(qApp, &QGuiApplication::fontDatabaseChanged, qApp, [display] { fill(display); }, Qt::QueuedConnection);
}
