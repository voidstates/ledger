import QtQuick
import QtQuick.Layouts

LedgerCard {
    id: stat
    property string label: ""
    property string value: ""
    property string icon: "wallet"
    property string caption: ""
    implicitHeight: LedgerStyle.compactLayout ? 132 : 148
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 7
        RowLayout {
            Layout.fillWidth: true
            LedgerIcon {
                name: stat.icon
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
            }
            Item {
                Layout.fillWidth: true
            }
            LedgerLabel {
                text: stat.caption
                font.pixelSize: 10
                color: LedgerStyle.muted
            }
        }
        LedgerLabel {
            text: stat.label
            color: LedgerStyle.muted
            Layout.fillWidth: true
            font.pixelSize: 12
        }
        LedgerLabel {
            text: stat.value
            Layout.fillWidth: true
            font.pixelSize: 25
            font.weight: Font.ExtraBold
            fontSizeMode: Text.Fit
            minimumPixelSize: 16
        }
    }
}
