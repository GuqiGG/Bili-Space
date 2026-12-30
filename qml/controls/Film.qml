import QtQuick
import BiliSpace
import BiliSpace.Core

// 会动的图。直接从网上放的 GIF 倒不回开头，放一遍就停了；全缓存在内存里又太大。
// 所以 GIF 先存成临时文件再放，退出时一起删掉
AnimatedImage {
    id: film
    property string address
    property string local
    readonly property bool gif: /\.gif$/i.test(address.split("@")[0])
    source: gif ? local : address
    asynchronous: true; mipmap: true; cache: false
    // 地址刚变的时候 gif 还没跟着变，等这一轮算完再问
    onAddressChanged: { local = ""; Qt.callLater(ask) }
    function ask() { if (gif && !local) App.film(address) }
    Connections { target: App; enabled: film.gif; function onFilmed(address, file) { if (address === film.address) film.local = file } }
}
