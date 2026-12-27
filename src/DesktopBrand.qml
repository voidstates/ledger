import QtQuick
import QtQuick.Layouts

RowLayout {
    spacing: 11
    DesktopIcon {
        name: "wallet"
        Layout.preferredWidth: 40
        Layout.preferredHeight: 40
    }
    LedgerLabel {
        text: "ledger"
        font.pixelSize: 25
        font.weight: Font.ExtraBold
        font.letterSpacing: -1.1
    }
}
