import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: sidebar
    required property var app
    color: LedgerStyle.paper
    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: LedgerStyle.border }
    ScrollView {
        anchors.fill: parent
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        Flickable {
            objectName: "sidebarFlick"
            contentWidth: width
            contentHeight: Math.max(height, navigation.implicitHeight + 44)
            boundsBehavior: Flickable.StopAtBounds
            ColumnLayout {
                id: navigation
                x: 20
                y: 24
                width: parent.width - 40
                height: Math.max(implicitHeight, parent.height - 48)
                spacing: 7
                LedgerBrand { Layout.topMargin: 2; Layout.bottomMargin: sidebar.height < 680 ? 15 : 29 }
                LedgerLabel { text: qsTr("PERSONAL FINANCE"); font.pixelSize: 9; font.letterSpacing: 1.4; color: LedgerStyle.muted; Layout.leftMargin: 12; Layout.bottomMargin: 10 }
                Repeater {
                    model: [
                        {page: 0, label: qsTr("Home"), icon: "home"},
                        {page: 2, label: qsTr("Monthly plan"), icon: "calendar"},
                        {page: 1, label: qsTr("Transactions"), icon: "activity"},
                        {page: 3, label: qsTr("Accounts"), icon: "wallet"},
                        {page: 5, label: qsTr("Budgets & goals"), icon: "jar"},
                        {page: 9, label: qsTr("Reports"), icon: "chart"},
                        {page: 10, label: qsTr("Backup"), icon: "lock"}
                    ]
                    delegate: AbstractButton {
                        id: nav
                        required property var modelData
                        objectName: "desktopNav" + modelData.page
                        readonly property bool selected: sidebar.app.page === modelData.page || (modelData.page === 5 && [6,7,8].includes(sidebar.app.page)) || (modelData.page === 10 && sidebar.app.page === 4)
                        Layout.fillWidth: true
                        Layout.minimumHeight: 44
                        implicitHeight: 46
                        focusPolicy: Qt.StrongFocus
                        hoverEnabled: true
                        Accessible.name: modelData.label
                        Accessible.role: Accessible.PageTab
                        Accessible.checked: selected
                        onClicked: sidebar.app.page = modelData.page
                        background: Rectangle {
                            radius: height / 2
                            color: nav.selected ? LedgerStyle.ink : nav.hovered ? LedgerStyle.surface : "transparent"
                            border.width: nav.visualFocus ? 2 : 0
                            border.color: nav.selected ? LedgerStyle.neon : LedgerStyle.ink
                            Behavior on color { ColorAnimation { duration: LedgerStyle.motionFast } }
                        }
                        contentItem: RowLayout {
                            spacing: 12
                            LedgerIcon { name: nav.modelData.icon; badge: false; ink: nav.selected ? LedgerStyle.paper : LedgerStyle.muted; Layout.preferredWidth: 22; Layout.preferredHeight: 22; Layout.leftMargin: 14 }
                            LedgerLabel { text: nav.modelData.label; color: nav.selected ? LedgerStyle.paper : LedgerStyle.muted; Layout.fillWidth: true; Layout.rightMargin: 8; font.pixelSize: 12; font.weight: Font.Bold }
                        }
                    }
                }
                Item { Layout.fillHeight: true; Layout.minimumHeight: 18 }
                LedgerCard {
                    visible: sidebar.height > 750
                    Layout.fillWidth: true
                    implicitHeight: privacy.implicitHeight + 30
                    radius: 16
                    ColumnLayout {
                        id: privacy
                        anchors.fill: parent
                        anchors.margins: 15
                        spacing: 8
                        RowLayout {
                            LedgerIcon { name: "lock"; badge: false; Layout.preferredWidth: 16; Layout.preferredHeight: 16 }
                            LedgerLabel { text: qsTr("Private by default."); font.pixelSize: 12; font.weight: Font.Bold; Layout.fillWidth: true }
                        }
                        LedgerLabel { text: qsTr("Your workspace stays local.\nNo account needed."); font.pixelSize: 11; color: LedgerStyle.muted; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone }
                    }
                }
                Rectangle {
                    Layout.topMargin: 10
                    Layout.fillWidth: true
                    implicitHeight: 66
                    radius: 16
                    color: LedgerStyle.surface
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 13
                        spacing: 10
                        Rectangle { implicitWidth: 8; implicitHeight: 8; radius: 4; color: LedgerStyle.neon; border.color: LedgerStyle.ink }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            LedgerLabel { text: sidebar.app.workspaceLabel; font.pixelSize: 12; font.weight: Font.Bold; Layout.fillWidth: true }
                            LedgerLabel { text: qsTr("Offline & private"); font.pixelSize: 10; color: LedgerStyle.muted }
                        }
                        LedgerIcon { name: "chevron-right"; badge: false; Layout.preferredWidth: 16; Layout.preferredHeight: 16 }
                    }
                }
            }
        }
    }
}
