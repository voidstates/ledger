import QtQuick
import QtQuick.Layouts
import "LedgerIcons.js" as Symbols

Item {
    id: symbol
    property string name: "wallet"
    property bool active: false
    property bool badge: true
    property color fill: LedgerStyle.ink
    property color ink: badge ? LedgerStyle.paper : LedgerStyle.ink
    readonly property string glyph: Symbols.glyph(name)
    implicitWidth: 40
    implicitHeight: 40
    Layout.preferredWidth: 40
    Layout.preferredHeight: 40
    Rectangle {
        anchors.fill: parent
        visible: symbol.badge
        radius: width / 2
        color: symbol.fill
    }
    Text {
        objectName: "materialGlyph"
        anchors.centerIn: parent
        text: symbol.glyph
        color: symbol.ink
        font.family: LedgerStyle.symbols
        font.pixelSize: Math.max(12, Math.min(symbol.width, symbol.height) * (symbol.badge ? 0.54 : 0.88))
        font.weight: Font.Normal
        renderType: Text.QtRendering
    }
    Accessible.ignored: true
}
