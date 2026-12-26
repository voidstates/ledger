import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: sidebar
    required property var app
    color: LedgerStyle.ink
    ScrollView {
        anchors.fill: parent
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        Flickable {
            objectName: "sidebarFlick"
            contentWidth: width
            contentHeight: Math.max(height, navigation.implicitHeight + 36)
            boundsBehavior: Flickable.StopAtBounds
            ColumnLayout {
        id: navigation
        x: 18
        y: 18
        width: parent.width - 36
        height: Math.max(implicitHeight, parent.height - 36)
        spacing: sidebar.height < 720 ? 6 : 10
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: sidebar.height < 720 ? 8 : 12
            Layout.bottomMargin: sidebar.height < 720 ? 16 : 26
            LedgerIcon {
                name: "wallet"
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42
            }
            LedgerLabel {
                text: "ledger"
                color: "#FFFFFF"
                font.pixelSize: 32
                font.weight: Font.ExtraBold
                font.letterSpacing: -1
            }
            Item {
                Layout.fillWidth: true
            }
        }
        LedgerLabel {
            text: qsTr("YOUR LITTLE MONEY WORLD")
            color: "#B8B8C3"
            font.pixelSize: 9
            font.letterSpacing: 1.3
            Layout.leftMargin: 10
            Layout.bottomMargin: 10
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
                    page: 5,
                    label: qsTr("Budgets & savings"),
                    icon: "jar"
                },
                {
                    page: 9,
                    label: qsTr("Reports"),
                    icon: "chart"
                },
                {
                    page: 4,
                    label: qsTr("Categories"),
                    icon: "basket"
                },
                {
                    page: 10,
                    label: qsTr("Backup & workspaces"),
                    icon: "lock"
                }
            ]
            delegate: AbstractButton {
                id: nav
                required property var modelData
                objectName: "desktopNav" + modelData.page
                focusPolicy: Qt.StrongFocus
                readonly property bool selected: sidebar.app.page === modelData.page || (modelData.page === 5 && [6, 7, 8].includes(sidebar.app.page))
                Layout.fillWidth: true
                implicitHeight: sidebar.height < 720 ? 44 : 50
                Layout.minimumHeight: 44
                Accessible.name: modelData.label
                Accessible.role: Accessible.PageTab
                Accessible.checked: selected
                hoverEnabled: true
                onClicked: {
                    sidebar.app.page = modelData.page;
                    sidebar.app.search = "";
                }
                background: Rectangle {
                    Behavior on color { ColorAnimation { duration: LedgerStyle.motionFast } }
                    radius: 16
                    color: nav.selected ? LedgerStyle.yellow : nav.hovered ? "#29292F" : "transparent"
                    border.width: nav.visualFocus ? 2 : 0
                    border.color: LedgerStyle.paper
                }
                contentItem: RowLayout {
                    spacing: 10
                    LedgerIcon {
                        name: nav.modelData.icon
                        active: nav.selected
                        Layout.preferredWidth: 29
                        Layout.preferredHeight: 29
                        Layout.leftMargin: 12
                    }
                    LedgerLabel {
                        text: nav.modelData.label
                        color: nav.selected ? LedgerStyle.ink : "#F2F3F7"
                        Layout.fillWidth: true
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        maximumLineCount: 2
                        Layout.rightMargin: 7
                    }
                }
                ToolTip.visible: hovered
                ToolTip.text: modelData.label
            }
        }
        Item {
            Layout.fillHeight: true
        }
        Rectangle {
            visible: sidebar.height > 730
            Layout.fillWidth: true
            implicitHeight: 150
            radius: 20
            color: "#292B35"
            LedgerMascot {
                pose: "padlock"
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: 90
                height: 86
                opacity: 0.85
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 7
                LedgerLabel {
                    text: qsTr("Only you.\nAlways yours.")
                    color: "#FFFFFF"
                    font.pixelSize: 18
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                    elide: Text.ElideNone
                }
                Item {
                    Layout.fillHeight: true
                }
                LedgerLabel {
                    text: qsTr("Offline by design")
                    color: "#D7DBE7"
                    font.pixelSize: 10
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 12
            LedgerIcon {
                name: "folder"
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
            }
            ColumnLayout {
                spacing: 2
                LedgerLabel {
                    text: sidebar.app.workspaceLabel
                    color: "#FFFFFF"
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.maximumWidth: 145
                }
                LedgerLabel {
                    text: qsTr("Local workspace")
                    color: "#B8B8C3"
                    font.pixelSize: 10
                }
            }
        }
    }
        }
    }
}
