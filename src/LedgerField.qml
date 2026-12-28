import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

TextField {
    id: control
    Layout.minimumHeight: 54
    Layout.minimumWidth: 44
    implicitHeight: 54
    leftPadding: 16
    rightPadding: 16
    color: LedgerStyle.ink
    selectionColor: LedgerStyle.surface
    selectedTextColor: LedgerStyle.ink
    placeholderTextColor: LedgerStyle.muted
    font.family: LedgerStyle.family
    font.pixelSize: 15
    font.weight: Font.DemiBold
    selectByMouse: true
    Accessible.name: placeholderText
    background: Rectangle {
        radius: LedgerStyle.fieldRadius
        color: LedgerStyle.surface
        border.width: control.activeFocus ? 2.5 : 1
        border.color: control.activeFocus ? LedgerStyle.ink : LedgerStyle.border
    }
}
