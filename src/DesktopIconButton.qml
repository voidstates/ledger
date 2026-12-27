import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

AbstractButton {
    id: button
    property real cornerRadius: height / 2
    property string symbol: "plus"
    property color fill: LedgerStyle.ink
    property color ink: fill === LedgerStyle.ink ? LedgerStyle.paper : LedgerStyle.ink
    property string accessibleLabel: ""
    Layout.minimumWidth: 44
    Layout.minimumHeight: 44
    implicitWidth: 44
    implicitHeight: 44
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    Accessible.name: accessibleLabel
    background: Rectangle {
        radius: button.cornerRadius
        color: button.down ? Qt.darker(button.fill, 1.08) : button.fill
        border.width: button.visualFocus ? 2 : 0
        border.color: button.fill === LedgerStyle.ink ? LedgerStyle.neon : LedgerStyle.ink
    }
    contentItem: DesktopIcon {
        name: button.symbol
        badge: false
        ink: button.ink
        width: 24
        height: 24
        scale: 0.6
    }
    ToolTip.visible: hovered && accessibleLabel !== ""
    ToolTip.text: accessibleLabel
}
