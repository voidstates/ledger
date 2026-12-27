import QtQuick

Rectangle {
    id: badge
    property string text: ""
    property color tint: LedgerStyle.surface
    implicitWidth: label.implicitWidth + 20
    implicitHeight: 28
    radius: 14
    color: tint
    LedgerLabel {
        id: label
        anchors.centerIn: parent
        text: badge.text
        color: badge.tint.r * 0.299 + badge.tint.g * 0.587 + badge.tint.b * 0.114 < 0.42 ? LedgerStyle.paper : LedgerStyle.ink
        font.pixelSize: 11
        font.weight: Font.Bold
    }
    Accessible.name: text
}
