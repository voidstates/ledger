import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: field
    required property LedgerPalette colors
    required property string label
    property alias value: input.text
    property string hint: ""
    property alias fieldName: input.objectName
    property alias inputHints: input.inputMethodHints
    signal edited(string text)
    spacing: 5

    Label {
        Layout.fillWidth: true
        text: field.label
        font.family: field.colors.family
        font.pixelSize: 11
        font.capitalization: Font.AllUppercase
        color: field.colors.muted
        elide: Text.ElideRight
    }
    TextField {
        id: input
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredHeight: 44
        font.family: field.colors.family
        font.pixelSize: 14
        color: field.colors.ink
        placeholderText: text.length ? "" : field.hint
        placeholderTextColor: field.colors.muted
        Accessible.name: field.label
        background: LedgerFrame { colors: field.colors; emphasized: input.activeFocus }
        onTextEdited: field.edited(text)
    }
}
