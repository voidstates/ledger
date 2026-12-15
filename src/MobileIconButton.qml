import QtQuick

LedgerButton {
    id: button
    required property string glyph
    implicitWidth: 44
    implicitHeight: 44
    topInset: 0
    bottomInset: 0
    Accessible.name: text
    contentItem: Item {
        LedgerGlyph {
            anchors.centerIn: parent
            symbol: button.glyph
            ink: button.emphasized ? button.colors.accentText : button.colors.accent
            width: 19
            height: width
        }
    }
}
