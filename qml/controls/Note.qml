import QtQuick
import BiliSpace

Item {
    id: note
    property string text
    property string title
    property real z1: 1
    implicitHeight: column.implicitHeight + 24 * z1
    Plate { anchors.fill: parent; radius: 12 * note.z1; color: Theme.field }
    Column {
        id: column
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 * note.z1; leftMargin: 15 * note.z1; rightMargin: 15 * note.z1 }
        Label { visible: note.title; text: note.title; px: 11 * note.z1; line: 20.9 * note.z1 }
        Label { width: parent.width; text: note.text; color: Theme.muted; px: 11 * note.z1; line: 20.9 * note.z1; wrapMode: Text.Wrap }
    }
}
