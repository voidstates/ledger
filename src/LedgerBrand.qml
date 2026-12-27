import QtQuick
import QtQuick.Layouts

RowLayout {
    property bool compact: false
    spacing: 9
    LedgerIcon { name: "wallet"; Layout.preferredWidth: parent.compact ? 36 : 40; Layout.preferredHeight: parent.compact ? 36 : 40 }
    LedgerLabel { text: "ledger"; font.pixelSize: parent.compact ? 23 : 26; font.weight: Font.ExtraBold; font.letterSpacing: -1.2 }
    Rectangle { implicitWidth: 7; implicitHeight: 7; radius: 4; color: LedgerStyle.neon; border.color: LedgerStyle.ink; border.width: 1; Accessible.name: qsTr("Local workspace available") }
}
