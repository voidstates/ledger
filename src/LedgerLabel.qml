import QtQuick
import QtQuick.Controls.Basic

Label {
    textFormat: Text.PlainText
    color: LedgerStyle.ink
    font.family: LedgerStyle.family
    font.pixelSize: 14
    font.weight: Font.Medium
    elide: Text.ElideRight
    Accessible.role: Accessible.StaticText
    Accessible.name: text
}
