import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

RowLayout {
    id: field
    property alias text: editor.text
    property alias placeholderText: editor.placeholderText
    readonly property bool editing: editor.activeFocus || choices.popup.visible
    signal accepted()

    function focusEditor() { editor.forceActiveFocus() }

    spacing: 4
    TextField {
        id: editor
        objectName: field.objectName + "Input"
        Layout.fillWidth: true
        maximumLength: 40
        placeholderTextColor: Qt.tint(theme.background, Qt.alpha(theme.foreground, 0.74))
        Material.roundedScale: theme.radius
        onAccepted: field.accepted()
    }
    ComboBox {
        id: choices
        Layout.preferredWidth: 54
        visible: count > 0
        model: backend.categories
        displayText: ""
        currentIndex: -1
        Material.roundedScale: theme.radius
        Accessible.name: qsTr("Choose a saved category")
        onActivated: field.text = currentText
    }
}
