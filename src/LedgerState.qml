import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

LedgerCard {
    id: statePanel
    property bool busy: false
    property string heading: ""
    property string detail: ""
    property string action: ""
    signal retry
    implicitHeight: body.implicitHeight + 40
    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12
        BusyIndicator {
            visible: statePanel.busy
            running: statePanel.busy && statePanel.visible
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 44
            implicitHeight: 44
        }
        LedgerIcon {
            visible: !statePanel.busy
            name: "warning"
            Layout.alignment: Qt.AlignHCenter
        }
        LedgerLabel {
            text: statePanel.heading
            font.pixelSize: 19
            font.weight: Font.Bold
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        LedgerLabel {
            text: statePanel.detail
            font.pixelSize: 12
            color: LedgerStyle.muted
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        LedgerButton {
            visible: statePanel.action !== ""
            text: statePanel.action
            fill: LedgerStyle.ink
            Layout.alignment: Qt.AlignHCenter
            onClicked: statePanel.retry()
        }
    }
}
