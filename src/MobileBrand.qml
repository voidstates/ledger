import QtQuick
import QtQuick.Layouts

RowLayout {
    spacing: 8
    DesktopIcon {
        name: "wallet"
        Layout.preferredWidth: 36
        Layout.preferredHeight: 36
    }
    LedgerLabel {
        text: "ledger"
        font.pixelSize: 20
        font.weight: Font.ExtraBold
        font.letterSpacing: -0.8
    }
    Rectangle {
        implicitWidth: 7
        implicitHeight: 7
        radius: 4
        color: LedgerStyle.neon
        border.color: LedgerStyle.ink
        Accessible.name: qsTr("Offline & private")
    }
}
