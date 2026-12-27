import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: sidebar
    required property var app
    color: LedgerStyle.paper
    Rectangle {
        anchors.right: parent.right
        width: 1
        height: parent.height
        color: LedgerStyle.border
    }
    ScrollView {
        anchors.fill: parent
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        Flickable {
            objectName: "sidebarFlick"
            contentWidth: width
            contentHeight: Math.max(height, navigation.implicitHeight + 48)
            boundsBehavior: Flickable.StopAtBounds
            ColumnLayout {
                id: navigation
                x: 24
                y: 24
                width: parent.width - 48
                height: Math.max(implicitHeight, parent.height - 48)
                spacing: 6
                DesktopBrand {
                    Layout.bottomMargin: 26
                }
                Repeater {
                    model: [
                        {
                            page: 0,
                            label: qsTr("Home"),
                            icon: "home"
                        },
                        {
                            page: 2,
                            label: qsTr("Monthly plan"),
                            icon: "calendar"
                        },
                        {
                            page: 1,
                            label: qsTr("Transactions"),
                            icon: "activity"
                        },
                        {
                            page: 3,
                            label: qsTr("Accounts"),
                            icon: "wallet"
                        },
                        {
                            page: 7,
                            label: qsTr("Bills & debt"),
                            icon: "receipt"
                        },
                        {
                            page: 5,
                            label: qsTr("Budgets & goals"),
                            icon: "savings"
                        },
                        {
                            page: 9,
                            label: qsTr("Reports"),
                            icon: "chart"
                        },
                        {
                            page: 10,
                            label: qsTr("Settings"),
                            icon: "settings"
                        }
                    ]
                    delegate: AbstractButton {
                        id: nav
                        required property var modelData
                        objectName: "desktopNav" + modelData.page
                        readonly property bool selected: sidebar.app.page === modelData.page || modelData.page === 7 && sidebar.app.page === 8 || modelData.page === 5 && sidebar.app.page === 6 || modelData.page === 10 && sidebar.app.page === 4
                        Layout.fillWidth: true
                        implicitHeight: 44
                        Layout.minimumHeight: 44
                        focusPolicy: Qt.StrongFocus
                        hoverEnabled: true
                        Accessible.name: modelData.label
                        Accessible.role: Accessible.PageTab
                        Accessible.checked: selected
                        onClicked: sidebar.app.page = modelData.page
                        background: Rectangle {
                            radius: 24
                            color: nav.selected ? LedgerStyle.ink : nav.hovered ? LedgerStyle.surface : "transparent"
                            border.width: nav.visualFocus ? 2 : 0
                            border.color: LedgerStyle.neon
                            Behavior on color {
                                ColorAnimation {
                                    duration: LedgerStyle.motionFast
                                }
                            }
                        }
                        contentItem: RowLayout {
                            spacing: 12
                            DesktopIcon {
                                name: nav.modelData.icon
                                badge: false
                                ink: nav.selected ? LedgerStyle.paper : LedgerStyle.muted
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20
                                Layout.leftMargin: 16
                            }
                            LedgerLabel {
                                text: nav.modelData.label
                                color: nav.selected ? LedgerStyle.paper : LedgerStyle.muted
                                font.pixelSize: 14
                                font.weight: Font.Bold
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
                Item {
                    Layout.fillHeight: true
                    Layout.minimumHeight: 24
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 70
                    radius: 16
                    color: LedgerStyle.surface
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12
                        Rectangle {
                            implicitWidth: 9
                            implicitHeight: 9
                            radius: 5
                            color: LedgerStyle.neon
                            border.color: LedgerStyle.ink
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            LedgerLabel {
                                text: sidebar.app.workspaceLabel
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                Layout.fillWidth: true
                            }
                            LedgerLabel {
                                text: qsTr("Offline & private")
                                font.pixelSize: 10
                                color: LedgerStyle.muted
                            }
                        }
                    }
                }
            }
        }
    }
}
