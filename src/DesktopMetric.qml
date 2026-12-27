import QtQuick
import QtQuick.Layouts

LedgerCard {
    id: tile
    property string label: ""
    property string value: ""
    property string symbol: "wallet"
    property bool vertical: false
    implicitHeight: vertical ? 178 : 120
    GridLayout {
        anchors.fill: parent
        anchors.margins: 20
        columns: tile.vertical ? 1 : 2
        rowSpacing: 16
        columnSpacing: 14
        DesktopIcon {
            name: tile.symbol
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 7
            LedgerLabel {
                text: tile.label
                color: LedgerStyle.muted
                font.pixelSize: 12
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            LedgerAmount {
                text: tile.value
                font.pixelSize: tile.vertical ? 18 : 20
                font.weight: Font.Bold
                Layout.fillWidth: true
                fontSizeMode: Text.Fit
                minimumPixelSize: 11
            }
        }
    }
}
