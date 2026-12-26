import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Button {
    id: control
    Layout.minimumHeight: 44
    Layout.minimumWidth: 44
    property color fill: highlighted ? LedgerStyle.orange : LedgerStyle.paper
    property color ink: LedgerStyle.ink
    property bool outlined: false
    implicitHeight: 46
    implicitWidth: Math.max(46, contentItem.implicitWidth + 32)
    padding: 14
    topPadding: 10
    bottomPadding: 10
    font.family: LedgerStyle.family
    font.pixelSize: 13
    font.weight: Font.Bold
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true
    Accessible.name: text
    background: Rectangle {
        radius: height / 2
        color: control.down ? Qt.darker(control.fill, 1.08) : control.fill
        opacity: control.enabled ? 1 : 0.5
        border.width: control.visualFocus ? 3 : control.outlined ? 1.5 : 0
        border.color: control.visualFocus ? LedgerStyle.violet : LedgerStyle.ink
    }
    contentItem: Text {
        textFormat: Text.PlainText
        text: control.text
        font: control.font
        color: control.ink
        opacity: control.enabled ? 1 : 0.55
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
