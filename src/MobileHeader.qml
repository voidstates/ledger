import QtQuick
import QtQuick.Layouts

Rectangle {
    id: header
    required property var app
    readonly property bool settings: [4, 10].includes(app.page)
    readonly property bool monthVisible: [0, 1, 2, 9].includes(app.page)
    readonly property string action: app.page === 0 || app.page === 10 ? qsTr("Settings") : app.page === 1 ? qsTr("Add transaction") : app.page === 3 ? qsTr("Add account") : app.page === 4 ? qsTr("Add category") : app.page === 5 ? qsTr("Add budget") : app.page === 6 ? qsTr("Add goal") : [7, 8].includes(app.page) ? qsTr("Add bill") : qsTr("Export CSV")
    implicitHeight: 72 + app.systemTopInset
    color: LedgerStyle.paper
    RowLayout {
        anchors.top: parent.top
        anchors.topMargin: 20 + header.app.systemTopInset
        width: Math.min(parent.width - 40, 408)
        x: (parent.width - width) / 2
        spacing: 8
        DesktopIconButton {
            visible: header.settings
            symbol: "back"
            fill: LedgerStyle.surface
            ink: LedgerStyle.ink
            accessibleLabel: header.app.page === 4 ? qsTr("Back to settings") : qsTr("Back to overview")
            onClicked: header.app.page = header.app.page === 4 ? 10 : 0
        }
        MobileBrand {
            visible: !header.settings
        }
        LedgerLabel {
            visible: header.settings
            text: header.app.page === 4 ? qsTr("Categories") : qsTr("Settings")
            font.pixelSize: 20
            font.weight: Font.ExtraBold
        }
        Item {
            Layout.fillWidth: true
        }
        LedgerButton {
            visible: header.monthVisible
            text: new Date(backend.month + "-15").toLocaleDateString(Qt.locale(translator.language), "MMM yyyy")
            fill: LedgerStyle.surface
            font.pixelSize: 11
            leftPadding: 12
            rightPadding: 12
            Accessible.name: qsTr("Month and currency")
            objectName: "monthPicker"
            onClicked: header.app.openMonthPicker()
        }
        LedgerBadge {
            visible: header.app.page === 6
            text: qsTr("%1 goals").arg(header.app.count(backend.data.goals.length))
        }
        LedgerBadge {
            visible: header.app.page === 10
            text: qsTr("Offline")
        }
        DesktopIconButton {
            visible: header.app.page !== 2
            objectName: header.app.page === 1 ? "addTransaction" : "mobileHeaderAction"
            symbol: header.app.page === 0 || header.app.page === 10 ? "settings" : header.app.page === 9 ? "download" : "plus"
            fill: header.app.page === 10 ? LedgerStyle.neon : LedgerStyle.ink
            accessibleLabel: header.action
            onClicked: {
                if ([0, 10].includes(header.app.page))
                    header.app.page = 10;
                else if (header.app.page === 9)
                    header.app.openFile("export");
                else
                    header.app.openEditor(header.app.page === 1 ? "transactions" : header.app.page === 3 ? "accounts" : header.app.page === 4 ? "categories" : header.app.page === 5 ? "budgets" : header.app.page === 6 ? "goals" : "bills", {});
            }
        }
    }
}
