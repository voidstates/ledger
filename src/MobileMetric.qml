import QtQuick
import QtQuick.Layouts

MobilePanel {
    id: metric
    property string label: ""
    property string value: ""
    property string symbol: "wallet"
    property bool showIcon: true
    padding: 16
    spacing: 12
    DesktopIcon {
        visible: metric.showIcon
        name: metric.symbol
        Layout.preferredWidth: 40
        Layout.preferredHeight: 40
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        spacing: 4
        LedgerLabel {
            text: metric.label
            color: LedgerStyle.muted
            font.pixelSize: 12
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        LedgerAmount {
            text: metric.value
            font.pixelSize: 16
            font.weight: Font.Bold
            Layout.fillWidth: true
            fontSizeMode: Text.Fit
            minimumPixelSize: 10
        }
    }
}
