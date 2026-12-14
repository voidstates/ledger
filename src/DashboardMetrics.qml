import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: metrics
    required property LedgerPalette colors
    required property var entries
    property string currency: ""
    spacing: 8

    Repeater {
        model: metrics.entries
        delegate: ColumnLayout {
            id: metric
            required property var modelData
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            spacing: 5
            Label {
                Layout.fillWidth: true
                text: metric.modelData.label
                color: metrics.colors.muted
                font.family: metrics.colors.family
                font.pixelSize: 11
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 9
                elide: Text.ElideRight
            }
            Label {
                Layout.fillWidth: true
                readonly property string amount: metric.modelData.value || "—"
                readonly property string prefix: metrics.currency + " "
                text: amount.startsWith(prefix) ? amount.slice(prefix.length) : amount
                textFormat: Text.PlainText
                color: metric.modelData.tone || metrics.colors.ink
                font.family: metrics.colors.family
                font.pixelSize: 16
                font.weight: Font.DemiBold
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 10
                elide: Text.ElideRight
            }
        }
    }
}
