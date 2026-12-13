import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

GridLayout {
    id: grid
    required property var metrics
    required property LedgerPalette colors
    Layout.topMargin: 7
    columns: width < 325 ? 1 : width < 810 ? 2 : 4
    columnSpacing: 10
    rowSpacing: 16

    Repeater {
        model: grid.metrics || []
        delegate: LedgerFrame {
            id: tile
            required property var modelData
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            Layout.preferredHeight: 81
            colors: grid.colors
            legend: modelData.label

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 2
                Label {
                    text: tile.modelData.value
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.family: grid.colors.family
                    font.pixelSize: 23
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 13
                    font.weight: Font.DemiBold
                    color: grid.colors.amountTone(tile.modelData.tone || "")
                }
                Label {
                    visible: text.length > 0
                    text: tile.modelData.detail || ""
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    color: grid.colors.muted
                    font.family: grid.colors.family
                    font.pixelSize: 11
                }
            }
        }
    }
}
