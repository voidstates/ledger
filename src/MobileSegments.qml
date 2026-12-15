import QtQuick

Row {
    id: bar
    required property LedgerPalette colors
    required property real fraction
    property color fill: colors.accent
    height: 10
    spacing: 2
    Repeater {
        model: 36
        delegate: Rectangle {
            required property int index
            width: Math.max(0, (bar.width - 35 * bar.spacing) / 36)
            height: bar.height
            color: bar.colors.panel
            Rectangle {
                height: parent.height
                width: parent.width * Math.max(0, Math.min(1, bar.fraction * 36 - parent.index))
                color: bar.fill
            }
        }
    }
}
