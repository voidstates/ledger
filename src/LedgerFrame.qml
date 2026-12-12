import QtQuick
import QtQuick.Controls

Rectangle {
    id: frame
    required property LedgerPalette colors
    property string legend: ""
    property bool emphasized: false

    color: colors.canvas
    border.color: emphasized ? colors.accent : colors.edge
    border.width: 2

    Label {
        anchors.left: parent.left
        anchors.leftMargin: 12
        y: -height / 2
        width: Math.min(implicitWidth, Math.max(0, frame.width - 24))
        visible: frame.legend.length > 0
        text: frame.legend
        textFormat: Text.PlainText
        elide: Text.ElideRight
        leftPadding: 6
        rightPadding: 6
        color: frame.colors.accent
        font.family: frame.colors.family
        font.pixelSize: 14
        font.weight: Font.DemiBold
        background: Rectangle { color: frame.colors.canvas }
    }
}
