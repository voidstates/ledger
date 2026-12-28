import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: welcome
    required property var app
    color: LedgerStyle.paper
    ScrollView {
        objectName: "welcomeScroll"
        anchors.fill: parent
        clip: true
        contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        Flickable {
            id: view
            contentWidth: width
            contentHeight: Math.max(height, body.implicitHeight + 48 + welcome.app.systemTopInset + welcome.app.systemBottomInset)
            boundsBehavior: Flickable.StopAtBounds
            ColumnLayout {
                id: body
                width: Math.min(view.width - 48, 400)
                x: (view.width - width) / 2
                y: 24 + welcome.app.systemTopInset
                height: Math.max(implicitHeight, view.height - 48 - welcome.app.systemTopInset - welcome.app.systemBottomInset)
                spacing: 24
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    LedgerProgress {
                        Layout.fillWidth: true
                        implicitHeight: 6
                        value: 1 / 3
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        MobileBrand {}
                        Item {
                            Layout.fillWidth: true
                        }
                        LedgerBadge {
                            text: qsTr("Offline")
                        }
                    }
                }
                Item {
                    Layout.fillHeight: true
                    Layout.minimumHeight: 0
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 24
                    MobilePanel {
                        Layout.fillWidth: true
                        color: LedgerStyle.surface
                        border.width: 0
                        spacing: 16
                        MobilePanel {
                            Layout.fillWidth: true
                            color: LedgerStyle.neon
                            border.width: 0
                            padding: 16
                            rotation: -2
                            spacing: 8
                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    LedgerLabel {
                                        text: qsTr("Net balance")
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                    }
                                    LedgerAmount {
                                        text: welcome.app.money(backend.summary.balance)
                                        font.pixelSize: 24
                                        font.weight: Font.Bold
                                        Layout.fillWidth: true
                                        fontSizeMode: Text.Fit
                                        minimumPixelSize: 15
                                    }
                                }
                                DesktopIcon {
                                    name: "investment"
                                    fill: LedgerStyle.paper
                                    ink: LedgerStyle.ink
                                }
                            }
                        }
                        MobilePanel {
                            Layout.fillWidth: true
                            color: LedgerStyle.ink
                            border.width: 0
                            padding: 16
                            rotation: 2
                            RowLayout {
                                Layout.fillWidth: true
                                DesktopIcon {
                                    name: "lock"
                                    fill: LedgerStyle.neon
                                    ink: LedgerStyle.ink
                                    Layout.preferredWidth: 36
                                    Layout.preferredHeight: 36
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    LedgerLabel {
                                        text: qsTr("Saved on this device")
                                        color: LedgerStyle.paper
                                        font.pixelSize: 13
                                        font.weight: Font.Bold
                                        Layout.fillWidth: true
                                    }
                                    LedgerLabel {
                                        text: qsTr("No cloud account required")
                                        color: LedgerStyle.secondaryOnDark
                                        font.pixelSize: 11
                                        Layout.fillWidth: true
                                    }
                                }
                            }
                        }
                    }
                    LedgerLabel {
                        text: qsTr("Your money.\nPrivate on this device.")
                        font.pixelSize: 30
                        font.weight: Font.ExtraBold
                        font.letterSpacing: -0.9
                        horizontalAlignment: Text.AlignHCenter
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                    LedgerLabel {
                        text: qsTr("Track accounts, monthly plans, bills, and savings goals in one offline workspace.")
                        color: LedgerStyle.muted
                        font.pixelSize: 14
                        lineHeight: 1.25
                        horizontalAlignment: Text.AlignHCenter
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                }
                Item {
                    Layout.fillHeight: true
                    Layout.minimumHeight: 0
                }
                LedgerLabel {
                    visible: backend.error !== ""
                    text: backend.error
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    font.pixelSize: 12
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    LedgerButton {
                        objectName: "startOffline"
                        text: qsTr("Get started")
                        Accessible.name: qsTr("Start offline")
                        fill: LedgerStyle.neon
                        Layout.fillWidth: true
                        implicitHeight: 52
                        onClicked: {
                            welcome.app.welcoming = false;
                            welcome.app.page = 0;
                        }
                    }
                    LedgerButton {
                        text: qsTr("Restore from backup")
                        fill: LedgerStyle.ink
                        Layout.fillWidth: true
                        implicitHeight: 50
                        onClicked: {
                            welcome.app.welcoming = false;
                            welcome.app.openFile("restore");
                        }
                    }
                }
            }
        }
    }
}
