import QtQuick
import QtQuick.Layouts

RowLayout {
    id: choices
    required property LedgerPalette colors
    required property var options
    required property string value
    signal selected(string value)
    spacing: 0
    Repeater {
        model: choices.options
        delegate: LedgerButton {
            required property var modelData
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            Layout.preferredHeight: 38
            colors: choices.colors
            topInset: 0
            bottomInset: 0
            leftPadding: 2
            rightPadding: 2
            text: modelData.label
            font.pixelSize: 12
            enabled: modelData.enabled !== false
            emphasized: choices.value === modelData.value
            Accessible.selected: emphasized
            onClicked: choices.selected(modelData.value)
        }
    }
}
