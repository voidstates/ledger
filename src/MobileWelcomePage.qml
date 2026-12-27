import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: welcome
    required property var app
    objectName: "welcomePage"
    color: LedgerStyle.paper
    ScrollView {
        anchors.fill: parent
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        Flickable {
            id: flick
            contentWidth: width
            contentHeight: Math.max(height, body.implicitHeight + 64)
            boundsBehavior: Flickable.StopAtBounds
            GridLayout {
                id: body
                x: (flick.width - width) / 2
                y: Math.max(26, (flick.height - implicitHeight) / 2)
                width: Math.min(flick.width - 40, 930)
                columns: welcome.app.mobile ? 1 : 2
                columnSpacing: 48
                rowSpacing: 20
                LedgerCard {
                    visible: !welcome.app.mobile
                    color: LedgerStyle.neon
                    border.width: 0
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 410
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 32
                        spacing: 16
                        LedgerIcon { name: "wallet"; Layout.preferredWidth: 56; Layout.preferredHeight: 56 }
                        Item { Layout.fillHeight: true }
                        LedgerLabel { text: qsTr("Private.\nBy design."); font.pixelSize: 42; font.weight: Font.ExtraBold; font.letterSpacing: -1.5; Layout.fillWidth: true; elide: Text.ElideNone }
                        LedgerLabel { text: qsTr("Your workspace. Your control."); font.pixelSize: 13; Layout.fillWidth: true }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 20
                    LedgerBrand {}
                    LedgerLabel { text: qsTr("Your money.\nIn focus."); font.pixelSize: welcome.app.mobile ? 36 : 42; font.weight: Font.ExtraBold; font.letterSpacing: -1.3; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
                    LedgerLabel { text: qsTr("Plan your month, manage your accounts, and track your progress. Everything starts with a private, offline workspace."); color: LedgerStyle.muted; font.pixelSize: 14; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
                    LedgerLabel { visible: backend.error !== ""; text: backend.error; font.pixelSize: 12; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
                    LedgerButton { objectName: "startOffline"; text: qsTr("Start offline"); fill: LedgerStyle.ink; Layout.fillWidth: true; implicitHeight: 54; onClicked: { welcome.app.welcoming = false; welcome.app.page = 0; } }
                    LedgerButton { text: qsTr("Backup & workspaces"); outlined: true; Layout.fillWidth: true; implicitHeight: 50; onClicked: { welcome.app.welcoming = false; welcome.app.page = 10; } }
                    RowLayout {
                        Layout.fillWidth: true
                        LedgerIcon { name: "lock"; badge: false; Layout.preferredWidth: 18; Layout.preferredHeight: 18 }
                        LedgerLabel { text: qsTr("No cloud. No tracking. No account needed."); font.pixelSize: 11; color: LedgerStyle.muted; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
                    }
                }
            }
        }
    }
}
