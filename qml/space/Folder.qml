import QtQuick
import BiliSpace
import BiliSpace.Core

// 收藏夹的封面，后面露出两层
Item {
    id: folder
    property string cover
    property string amount
    height: width * 9 / 16 + 16
    Plate { x: width * .125; width: parent.width * .8; height: 16; radius: 6; plain: true; color: Theme.dark ? "#202023" : "#e9eaec" }
    Plate { x: folder.width * .05; y: 8; width: parent.width * .9; height: 16; radius: 6; plain: true; color: Theme.dark ? "#29292e" : "#dcdee1" }
    Plate { y: 16; width: parent.width; height: width * 9 / 16; radius: 6; plain: true; color: Theme.bone }
    Picture { y: 16; width: parent.width; height: width * 9 / 16; radius: 6; plain: true; address: folder.cover }
    CoverStats { visible: !!folder.amount; width: parent.width; anchors.bottom: parent.bottom; card: ({ length: folder.amount }); px: 13 }
}
