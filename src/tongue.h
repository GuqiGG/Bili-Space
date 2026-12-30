#pragma once
#include <QHash>
#include <QObject>
#include <QRegularExpression>

class Prefs;

// 界面语言。界面都用简体中文写在代码里，画的时候按 assets/i18n 里的词句换。
// 一段文字只有每个汉字都认得才换，所以标题、昵称这些不会被翻一半。没有译文的，繁体转字形，其余语言先用英文
class Tongue : public QObject {
    Q_OBJECT
    // 0 是简体中文，不用换；每换一次语言加一
    Q_PROPERTY(int on READ on NOTIFY changed)
    Q_PROPERTY(QString language READ language NOTIFY changed)
    // 不是汉字的语言：字长，排版要留宽一点
    Q_PROPERTY(bool foreign READ foreign NOTIFY changed)
public:
    explicit Tongue(Prefs *prefs, QObject *parent = nullptr);
    // C++ 写的文字组件直接找它，不经过脚本
    static inline Tongue *self = nullptr;
    int on() const { return m_on; }
    QString language() const { return m_language; }
    bool foreign() const { return m_on && !m_language.startsWith("zh") && m_language != "yue" && m_language != "lolcat"; }
    Q_INVOKABLE QString say(const QString &text) const;

signals:
    void changed();

private:
    struct Book { QHash<QString, QString> words; QRegularExpression pattern; };
    static Book open(const QString &language);
    static QString turn(const Book &book, const QString &text);
    void follow();
    Prefs *m_prefs;
    QString m_language = "zh-CN";
    Book m_mine, m_spare;
    mutable QHash<QString, QString> m_said;
    bool m_western = false;
    int m_on = 0, m_count = 0;
};
