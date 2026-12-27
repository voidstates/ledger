import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

AbstractButton {
    id: action
    property string symbol: "plus"
    property string label: ""
    implicitWidth: 74
    implicitHeight: 78
    focusPolicy: Qt.StrongFocus
    Accessible.name: label
    background: Rectangle {
        radius: 16
        color: "transparent"
        border.width: action.visualFocus ? 2 : 0
        border.color: LedgerStyle.ink
    }
    contentItem: ColumnLayout {
        spacing: 6
        DesktopIcon {
            name: action.symbol
            Layout.preferredWidth: 48
            Layout.preferredHeight: 48
            Layout.alignment: Qt.AlignHCenter
        }
        LedgerLabel {
            text: action.label
            font.pixelSize: 12
            font.weight: Font.Bold
            Layout.alignment: Qt.AlignHCenter
        }
    }
}
