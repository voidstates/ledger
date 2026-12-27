import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Popup {
    id: filtersDialog
    required property var app
    signal accountSelected(string account)
    parent: Overlay.overlay
    anchors.centerIn: Overlay.overlay
    width: 360
    padding: 24
    modal: true
    focus: true
    background: Rectangle {
        color: LedgerStyle.paper
        radius: 24
        border.color: LedgerStyle.border
    }
    contentItem: ColumnLayout {
        spacing: 16
        LedgerLabel {
            text: qsTr("Filter transactions")
            font.pixelSize: 19
            font.weight: Font.ExtraBold
        }
        LedgerCombo {
            Layout.fillWidth: true
            model: [
                {
                    id: "",
                    name: qsTr("All accounts")
                }
            ].concat(backend.data.accounts)
            textRole: "name"
            valueRole: "id"
            accessibleLabel: qsTr("Account filter")
            onActivated: filtersDialog.accountSelected(currentValue)
        }
        LedgerButton {
            text: qsTr("Done")
            fill: LedgerStyle.ink
            Layout.fillWidth: true
            onClicked: filtersDialog.close()
        }
    }
}
