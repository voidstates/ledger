import QtQuick
import QtQuick.Layouts

LedgerCard {
    id: stat
    property string label: ""
    property string value: ""
    property string icon: "wallet"
    property string caption: ""
    readonly property bool horizontal: width >= 238
    implicitHeight: horizontal ? 130 : 148
    color: LedgerStyle.paper
    GridLayout {
        anchors.fill: parent
        anchors.margins: 18
        columns: stat.horizontal ? 2 : 1
        rowSpacing: 10
        columnSpacing: 14
        LedgerIcon {
            name: stat.icon
            Layout.preferredWidth: stat.horizontal ? 48 : 40
            Layout.preferredHeight: stat.horizontal ? 48 : 40
            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 6
            LedgerLabel { text: stat.label; color: LedgerStyle.muted; font.pixelSize: 12; Layout.fillWidth: true }
            LedgerAmount {
                text: stat.value
                Layout.fillWidth: true
                font.pixelSize: stat.horizontal ? 19 : 16
                font.weight: Font.DemiBold
                fontSizeMode: Text.Fit
                minimumPixelSize: 10
            }
            LedgerLabel { visible: stat.caption !== ""; text: stat.caption; font.pixelSize: 10; color: LedgerStyle.muted; Layout.fillWidth: true }
        }
    }
}
