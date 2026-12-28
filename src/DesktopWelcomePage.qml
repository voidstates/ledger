import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: welcome
    required property var app
    color: LedgerStyle.paper
    ScrollView {
        anchors.fill: parent
        clip: true
        contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        Flickable {
            id: view
            contentWidth: width
            contentHeight: Math.max(height, layout.implicitHeight + 64)
            boundsBehavior: Flickable.StopAtBounds
            ColumnLayout {
                id: layout
                width: Math.min(view.width, 1152) - 96
                x: (view.width - width) / 2
                y: 32
                height: Math.max(implicitHeight, view.height - 64)
                spacing: 40
                RowLayout {
                    Layout.fillWidth: true
                    DesktopBrand {}
                    Item {
                        Layout.fillWidth: true
                    }
                    LedgerProgress {
                        Layout.preferredWidth: 160
                        implicitHeight: 6
                        value: 1 / 3
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    LedgerBadge {
                        text: qsTr("Offline & private")
                    }
                }
                Item {
                    Layout.fillHeight: true
                    Layout.minimumHeight: 10
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: welcome.width > 1000 ? 2 : 1
                    columnSpacing: 48
                    rowSpacing: 32
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        spacing: 24
                        LedgerBadge {
                            text: qsTr("Personal finance, rethought")
                        }
                        LedgerLabel {
                            text: qsTr("Your money.\nPrivate on this device.")
                            font.pixelSize: welcome.width > 1100 ? 60 : 42
                            font.weight: Font.ExtraBold
                            font.letterSpacing: -1.6
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                        LedgerLabel {
                            text: qsTr("Track accounts, monthly plans, upcoming bills, and savings goals in one offline-first workspace. No cloud account required.")
                            color: LedgerStyle.muted
                            font.pixelSize: 16
                            lineHeight: 1.4
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                        LedgerLabel {
                            visible: backend.error !== ""
                            text: backend.error
                            Layout.fillWidth: true
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 12
                            LedgerButton {
                                objectName: "startOffline"
                                text: qsTr("Get started")
                                Accessible.name: qsTr("Start offline")
                                fill: LedgerStyle.neon
                                implicitHeight: 56
                                onClicked: {
                                    welcome.app.welcoming = false;
                                    welcome.app.page = 0;
                                }
                            }
                            LedgerButton {
                                text: qsTr("Restore from backup")
                                fill: LedgerStyle.ink
                                implicitHeight: 56
                                onClicked: {
                                    welcome.app.welcoming = false;
                                    welcome.app.openFile("restore");
                                }
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        implicitHeight: 460
                        radius: 24
                        color: LedgerStyle.surface
                        ColumnLayout {
                            anchors.centerIn: parent
                            width: parent.width - 64
                            spacing: 22
                            DesktopPanel {
                                Layout.fillWidth: true
                                color: LedgerStyle.neon
                                rotation: -2
                                border.width: 0
                                RowLayout {
                                    Layout.fillWidth: true
                                    LedgerLabel {
                                        text: qsTr("Net balance")
                                        font.pixelSize: 12
                                        Layout.fillWidth: true
                                    }
                                    LedgerBadge {
                                        text: backend.currency
                                        tint: LedgerStyle.paper
                                    }
                                }
                                LedgerAmount {
                                    text: (backend.summary.balance / 100).toLocaleString(Qt.locale(translator.language), "f", 2)
                                    font.pixelSize: 30
                                    font.weight: Font.Bold
                                    Layout.fillWidth: true
                                    fontSizeMode: Text.Fit
                                    minimumPixelSize: 18
                                }
                                LedgerLabel {
                                    text: qsTr("%1 accounts · 100% local").arg(welcome.app.count(backend.data.accounts.length))
                                    font.pixelSize: 12
                                    Layout.fillWidth: true
                                }
                            }
                            DesktopPanel {
                                Layout.fillWidth: true
                                color: LedgerStyle.ink
                                rotation: 2
                                border.width: 0
                                padding: 20
                                RowLayout {
                                    Layout.fillWidth: true
                                    DesktopIcon {
                                        name: "lock"
                                        fill: LedgerStyle.neon
                                        ink: LedgerStyle.ink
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
                                            text: qsTr("No bank logins required")
                                            color: LedgerStyle.secondaryOnDark
                                            font.pixelSize: 12
                                            Layout.fillWidth: true
                                        }
                                    }
                                }
                            }
                            DesktopPanel {
                                Layout.fillWidth: true
                                rotation: -1
                                padding: 20
                                RowLayout {
                                    Layout.fillWidth: true
                                    LedgerLabel {
                                        text: qsTr("Monthly plan")
                                        font.pixelSize: 12
                                        Layout.fillWidth: true
                                    }
                                    LedgerAmount {
                                        text: backend.month
                                        font.pixelSize: 12
                                    }
                                }
                                LedgerProgress {
                                    Layout.fillWidth: true
                                    value: backend.summary.plannedExpense > 0 ? backend.summary.expense / backend.summary.plannedExpense : 0
                                }
                            }
                        }
                    }
                }
                Item {
                    Layout.fillHeight: true
                    Layout.minimumHeight: 10
                }
                RowLayout {
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: qsTr("Ledger · Offline-first personal finance")
                        font.pixelSize: 12
                        color: LedgerStyle.muted
                        Layout.fillWidth: true
                    }
                    LedgerLabel {
                        text: qsTr("Export anytime to CSV or JSON")
                        font.pixelSize: 12
                        color: LedgerStyle.muted
                    }
                }
            }
        }
    }
}
