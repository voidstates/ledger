import QtQuick
import QtQuick.Layouts
import "DesktopIcons.js" as Symbols

Item {
    id: symbol
    property string name: "wallet"
    property bool badge: true
    property color fill: LedgerStyle.ink
    property color ink: badge ? LedgerStyle.paper : LedgerStyle.ink
    implicitWidth: 40
    implicitHeight: 40
    Layout.preferredWidth: 40
    Layout.preferredHeight: 40
    FontLoader {
        id: iconFont
        source: "qrc:/fonts/DesktopSymbols.ttf"
    }
    Rectangle {
        anchors.fill: parent
        visible: symbol.badge
        radius: width / 2
        color: symbol.fill
    }
    Text {
        anchors.centerIn: parent
        text: Symbols.glyph(symbol.name)
        color: symbol.ink
        font.family: iconFont.name
        font.pixelSize: Math.max(12, Math.min(symbol.width, symbol.height) * (symbol.badge ? 0.54 : 0.88))
        font.weight: Font.Normal
    }
    Accessible.ignored: true
}
