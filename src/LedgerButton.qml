import QtQuick
import QtQuick.Controls

Button {
    id: control
    required property LedgerPalette colors
    property bool emphasized: false

    implicitHeight: 34
    leftPadding: 9
    rightPadding: 9
    topPadding: 3
    bottomPadding: 3
    font.family: colors.family
    font.pixelSize: 14

    contentItem: Label {
        text: control.text
        textFormat: Text.PlainText
        font: control.font
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: !control.enabled ? control.colors.muted
             : control.emphasized ? control.colors.accentText : control.colors.ink
    }

    background: Rectangle {
        border.width: 2
        border.color: control.activeFocus || control.hovered || (control.enabled && control.emphasized)
                      ? control.colors.accent : control.colors.edge
        color: !control.enabled ? control.colors.canvas
             : control.emphasized && !control.down ? control.colors.accent
             : control.down ? control.colors.down
             : control.hovered ? control.colors.hover : control.colors.canvas
    }
}
