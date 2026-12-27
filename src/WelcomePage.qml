import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: welcome
    required property var app
    color: LedgerStyle.paper
    objectName: "welcomePage"
    ScrollView {
        anchors.fill: parent
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        Flickable {
            id: welcomeFlick
            contentWidth: width
            contentHeight: Math.max(height, welcomeGrid.implicitHeight + 64)
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            GridLayout {
                id: welcomeGrid
                x: (welcomeFlick.width - width) / 2
                y: Math.max(24, (welcomeFlick.height - implicitHeight) / 2)
                width: Math.min(welcomeFlick.width - 40, 960)
                columns: welcome.app.mobile ? 1 : 2
                columnSpacing: 54
                rowSpacing: 14
                LedgerCard {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: welcome.app.mobile ? 250 : 430
                    color: LedgerStyle.blue
                    LedgerMascot {
                        pose: "waving"
                        anchors.centerIn: parent
                        width: parent.width * 0.85
                        height: parent.height * (welcome.app.mobile ? 0.74 : 0.87)
                        anchors.verticalCenterOffset: welcome.app.mobile ? -14 : 0
                    }
                    LedgerLabel {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottomMargin: 22
                        text: qsTr("A little friend for your finances.")
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: welcome.app.mobile ? 14 : 22
                    RowLayout {
                        LedgerIcon {
                            name: "wallet"
                        }
                        LedgerLabel {
                            text: "ledger"
                            font.pixelSize: 32
                            font.weight: Font.ExtraBold
                            font.letterSpacing: -1
                        }
                    }
                    LedgerLabel {
                        text: qsTr("Your money.\nYour own little world.")
                        Layout.fillWidth: true
                        font.pixelSize: welcome.app.mobile ? 32 : 44
                        font.weight: Font.ExtraBold
                        wrapMode: Text.WordWrap
                        elide: Text.ElideNone
                        lineHeight: 1.05
                    }
                    LedgerLabel {
                        text: qsTr("Plan a little. Save a little. Feel a lot better. Your finances stay right here on your device.")
                        Layout.fillWidth: true
                        color: LedgerStyle.muted
                        wrapMode: Text.WordWrap
                        elide: Text.ElideNone
                        font.pixelSize: 15
                    }
                    LedgerLabel {
                        visible: backend.error !== ""
                        text: backend.error
                        color: LedgerStyle.red
                        font.pixelSize: 12
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                    LedgerButton {
                        objectName: "startOffline"
                        text: qsTr("Start offline")
                        highlighted: true
                        Layout.fillWidth: true
                        implicitHeight: 54
                        onClicked: {
                            welcome.app.welcoming = false;
                            welcome.app.page = 0;
                        }
                    }
                    LedgerButton {
                        text: qsTr("Sign in with Google")
                        enabled: false
                        outlined: true
                        Layout.fillWidth: true
                        implicitHeight: 50
                        Accessible.description: qsTr("Google sign-in is not available in this version.")
                    }
                    LedgerLabel {
                        text: qsTr("Google sign-in is not available in this version.")
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        color: LedgerStyle.muted
                        font.pixelSize: 11
                        elide: Text.ElideNone
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        LedgerIcon {
                            name: "lock"
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                        }
                        LedgerLabel {
                            text: qsTr("No cloud. No tracking. No account needed.")
                            font.pixelSize: 11
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                    }
                }
            }
        }
    }
}
