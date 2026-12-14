import QtQuick
import QtQuick.Controls

Rectangle {
    id: frame
    required property LedgerPalette colors
    property string legend: ""
    property string legendGlyph: ""
    property bool emphasized: false
    property int legendInset: 12
    property int legendPadding: 6
    property int legendSize: 14

    color: colors.canvas
    border.color: emphasized ? colors.accent : colors.edge
    border.width: 2

    Label {
        anchors.left: parent.left
        anchors.leftMargin: frame.legendInset
        y: -height / 2
        width: Math.min(implicitWidth, Math.max(0, frame.width - 2 * frame.legendInset))
        visible: frame.legend.length > 0
        text: frame.legend
        textFormat: Text.PlainText
        elide: Text.ElideRight
        leftPadding: frame.legendPadding + (frame.legendGlyph ? 20 : 0)
        rightPadding: frame.legendPadding
        color: frame.colors.accent
        font.family: frame.colors.family
        font.pixelSize: frame.legendSize
        font.weight: Font.DemiBold
        background: Rectangle { color: frame.colors.canvas }
        LedgerGlyph {
            anchors.left: parent.left
            anchors.leftMargin: frame.legendPadding
            anchors.verticalCenter: parent.verticalCenter
            visible: !!frame.legendGlyph
            symbol: frame.legendGlyph
            ink: frame.colors.accent
            width: 14
            height: width
        }
    }
}
