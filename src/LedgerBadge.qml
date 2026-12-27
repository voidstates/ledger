import QtQuick

Rectangle {
    id: badge
    property string text: ""
    property color tint: LedgerStyle.mint
    implicitWidth: label.implicitWidth + 20
    implicitHeight: 28
    radius: 14
    color: tint
    LedgerLabel {
        id: label
        anchors.centerIn: parent
        text: badge.text
        font.pixelSize: 11
        font.weight: Font.Bold
    }
    Accessible.name: text
}
