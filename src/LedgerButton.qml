import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Button {
    id: control
    Layout.minimumHeight: 44
    Layout.minimumWidth: 44
    property color fill: highlighted ? LedgerStyle.ink : LedgerStyle.paper
    property color ink: fill.r * 0.299 + fill.g * 0.587 + fill.b * 0.114 < 0.42 ? LedgerStyle.paper : LedgerStyle.ink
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
    scale: LedgerStyle.motionEnabled && down ? 0.96 : LedgerStyle.motionEnabled && hovered ? 1 : 1
    Behavior on scale { NumberAnimation { duration: LedgerStyle.motionFast; easing.type: Easing.OutCubic } }
    Accessible.name: text
    background: Rectangle {
        radius: height / 2
        color: control.down ? Qt.darker(control.fill, 1.08) : control.hovered ? Qt.darker(control.fill, 1.025) : control.fill
        Behavior on color { ColorAnimation { duration: LedgerStyle.motionFast } }
        opacity: control.enabled ? 1 : 0.5
        border.width: control.visualFocus ? 2 : control.outlined || control.fill === LedgerStyle.paper ? 1 : 0
        border.color: control.visualFocus ? LedgerStyle.ink : LedgerStyle.border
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
