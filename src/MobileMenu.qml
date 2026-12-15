import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property LedgerPalette colors
    property string workplace: ""
    property string balance: ""
    property int accountCount: 0
    property bool connected: false
    signal switchRequested(Item anchor)
    signal accountsRequested()
    signal settingsRequested()
    signal allRequested()
    signal logoutRequested()
    spacing: 14

    component Caption: Label {
        color: page.colors.ink
        font.family: page.colors.family
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    component Destination: ItemDelegate {
        id: link
        required property string glyph
        required property string title
        required property string subtitle
        Layout.fillWidth: true
        implicitHeight: 52
        padding: 0
        text: title
        Accessible.description: subtitle
        background: Rectangle { color: link.down || link.activeFocus ? page.colors.hover : "transparent" }
        contentItem: RowLayout {
            spacing: 10
            Rectangle {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                color: page.colors.panel
                LedgerGlyph {
                    anchors.centerIn: parent
                    symbol: link.glyph
                    ink: page.colors.accent
                    width: 18
                    height: width
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 3
                Caption { Layout.fillWidth: true; text: link.title; font.pixelSize: 14 }
                Caption { Layout.fillWidth: true; text: link.subtitle; color: page.colors.muted; font.pixelSize: 11 }
            }
            Caption { text: "›"; font.pixelSize: 20 }
        }
    }

    MobilePageHeader {
        Layout.fillWidth: true
        colors: page.colors
        title: qsTr("More")
        headingName: "mobileMenuHeading"
        subtitle: qsTr("Accounts and settings")
    }
    MobileSection {
        Layout.fillWidth: true
        colors: page.colors
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Rectangle {
                Layout.preferredWidth: 46
                Layout.preferredHeight: 46
                color: page.colors.accent
                Caption {
                    anchors.centerIn: parent
                    text: page.workplace.trim().split(/\s+/).slice(0, 2).map(word => Array.from(word)[0] || "").join("").toLocaleUpperCase()
                    color: page.colors.accentText
                    font.pixelSize: 16
                    font.bold: true
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 3
                Caption { Layout.fillWidth: true; text: page.workplace; font.pixelSize: 15; font.bold: true }
                Caption { Layout.fillWidth: true; text: qsTr("Workplace"); color: page.colors.muted; font.pixelSize: 11 }
            }
            LedgerButton {
                id: switchButton
                colors: page.colors
                text: qsTr("Switch")
                implicitHeight: 42
                Accessible.name: qsTr("Switch workplace")
                onClicked: page.switchRequested(switchButton)
            }
        }
    }
    MobileSection {
        Layout.fillWidth: true
        colors: page.colors
        legend: qsTr("Menu")
        legendGlyph: "list"
        Destination {
            glyph: "bank"
            title: qsTr("Accounts")
            subtitle: qsTr("%n accounts", "", page.accountCount) + (page.balance ? " · " + page.balance : "")
            onClicked: page.accountsRequested()
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: page.colors.edge }
        Destination {
            objectName: "mobileMenuSettings"
            glyph: "settings"
            title: qsTr("Settings")
            subtitle: qsTr("Currency, notifications, security")
            onClicked: page.settingsRequested()
        }
    }
    LedgerButton {
        objectName: "mobileAllSections"
        Layout.fillWidth: true
        colors: page.colors
        text: qsTr("All sections")
        implicitHeight: 44
        onClicked: page.allRequested()
    }
    LedgerButton {
        id: logout
        visible: page.connected
        Layout.fillWidth: true
        Layout.topMargin: 18
        implicitHeight: 48
        colors: page.colors
        text: qsTr("Log out of Google Drive")
        onClicked: page.logoutRequested()
        contentItem: Caption {
            text: logout.text
            color: page.colors.negative
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            color: logout.down ? page.colors.hover : page.colors.canvas
            border.color: page.colors.negative
            border.width: 2
        }
    }
}
