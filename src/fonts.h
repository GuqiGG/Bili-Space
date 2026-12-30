#pragma once
class QString;

// 缺字时去哪几个字体里找，直接告诉 Qt。
// 不说的话，第一次碰到主字体里没有的字，Qt 会把系统里装的字体文件全打开登记一遍：
// 装了几百个字体的电脑要一秒多，还多占几十 MB
namespace fonts {
// 只登记用得到的那几十个字体，不去翻系统里装的全部。要在第一次用字体以前喊
void gather();
void teach(const QString &display);
}
