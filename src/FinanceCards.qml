import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

GridLayout {
    id: grid
    required property var metrics
    required property color surface
    required property color line
    required property color muted
    columns: width < 810 ? 2 : 4
    columnSpacing: 10
    rowSpacing: 10

    Repeater {
        model: grid.metrics || []
        delegate: Rectangle {
            id: tile
            required property var modelData
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            Layout.preferredHeight: 81
            radius: theme.radius
            color: grid.surface
            border.color: grid.line

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 2
                Label {
                    text: tile.modelData.label
                    Layout.fillWidth: true
                    color: grid.muted
                    elide: Text.ElideRight
                    font.pixelSize: 13
                }
                Label {
                    text: tile.modelData.value
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: 21
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 13
                    font.weight: Font.DemiBold
                    color: tile.modelData.tone === "negative" ? theme.colors.red || theme.foreground
                           : tile.modelData.tone === "positive" ? theme.colors.green || theme.foreground : theme.foreground
                }
                Label {
                    visible: text.length > 0
                    text: tile.modelData.detail || ""
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    color: grid.muted
                    font.pixelSize: 11
                }
            }
        }
    }
}
