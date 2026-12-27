import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
    id: row
    required property var app
    required property var record
    required property string table
    property bool actions: true
    property bool dark: false
    readonly property color foreground: dark ? LedgerStyle.paper : LedgerStyle.ink
    readonly property color secondary: dark ? LedgerStyle.secondaryOnDark : LedgerStyle.muted
    readonly property var posted: table === "plans" && record.transactionId ? backend.data.transactions.find(t => t.id === record.transactionId) : null
    Layout.minimumWidth: 0
    spacing: 8
    RowLayout {
        Layout.minimumWidth: 0
        Layout.fillWidth: true
        spacing: 8
        DesktopIcon {
            name: row.record.icon || (row.record.category ? row.app.iconFor(row.record) : row.table === "accounts" ? "wallet" : row.table === "bills" ? "subscription" : row.table === "debts" ? "loan" : row.record.type === "income" ? "income" : "expense")
            fill: row.record.type === "income" ? LedgerStyle.neon : row.dark ? "#27272A" : LedgerStyle.surface
            ink: row.record.type === "income" ? LedgerStyle.ink : row.foreground
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 4
            LedgerLabel {
                text: row.record.name
                color: row.foreground
                font.pixelSize: 13
                font.weight: Font.Bold
                Layout.fillWidth: true
            }
            LedgerLabel {
                text: (row.posted || row.record._done ? qsTr("Completed") + " · " : "") + (row.table === "transactions" ? row.app.labelFor("categories", row.record.category) + " · " + row.app.labelFor("accounts", row.record.account) : row.table === "accounts" ? row.record.currency : row.table === "categories" ? (row.record.parent ? row.app.labelFor("categories", row.record.parent) : row.record.kind === "income" ? qsTr("Income") : row.record.kind === "expense" ? qsTr("Expenses") : qsTr("Shared")) : (row.record.date || row.record.month || ""))
                color: row.secondary
                font.pixelSize: 10
                Layout.fillWidth: true
            }
        }
        LedgerAmount {
            visible: row.table !== "categories"
            objectName: "mobileRecordAmount" + row.record.id
            text: (row.table === "transactions" || row.table === "plans" ? (row.record.type === "income" ? "+" : row.record.type === "expense" ? "−" : "↔ ") : "") + row.app.money(row.table === "accounts" ? row.record.balance : row.table === "debts" ? row.record.amount - (row.record.saved || 0) : row.record.amount, row.table === "transactions" ? row.app.currencyFor({
                account: row.record.account
            }) : row.app.currencyFor(row.record))
            color: row.foreground
            font.pixelSize: 11
            font.weight: Font.Bold
            Layout.maximumWidth: Math.min(128, Math.max(80, (row.app.width - 128) * 0.43))
            elide: Text.ElideRight
        }
        DesktopIconButton {
            id: menuButton
            visible: row.actions
            symbol: "more"
            fill: "transparent"
            ink: row.secondary
            accessibleLabel: qsTr("Actions for %1").arg(row.record.name)
            onClicked: menu.open()
        }
    }
    LedgerButton {
        visible: row.table === "plans" && row.actions
        objectName: "completePlan" + row.record.id
        text: row.posted ? qsTr("Edit transaction") : qsTr("Record transaction")
        fill: row.posted ? LedgerStyle.surface : LedgerStyle.ink
        font.pixelSize: 11
        onClicked: row.posted ? row.app.openEditor("transactions", row.posted) : row.app.completePlannedItem(row.record)
    }
    Menu {
        id: menu
        parent: Overlay.overlay
        width: 220
        x: Math.max(12, Math.min(row.app.width - width - 12, menuButton.mapToItem(Overlay.overlay, 0, 0).x))
        y: Math.max(row.app.systemTopInset + 8, Math.min(row.app.height - implicitHeight - row.app.systemBottomInset - 12, menuButton.mapToItem(Overlay.overlay, 0, menuButton.height).y))
        background: Rectangle {
            color: LedgerStyle.paper
            radius: 16
            border.color: LedgerStyle.border
        }
        MenuItem {
            implicitHeight: 48
            visible: row.table === "bills"
            text: qsTr("Record payment")
            contentItem: LedgerLabel {
                text: parent.text
                font.pixelSize: 13
                verticalAlignment: Text.AlignVCenter
                leftPadding: 12
            }
            onTriggered: row.app.askPayment(row.record.id)
        }
        MenuItem {
            implicitHeight: 48
            text: qsTr("Edit")
            contentItem: LedgerLabel {
                text: parent.text
                font.pixelSize: 13
                verticalAlignment: Text.AlignVCenter
                leftPadding: 12
            }
            onTriggered: row.app.openEditor(row.table, row.record)
        }
        MenuItem {
            implicitHeight: 48
            text: qsTr("Delete")
            contentItem: LedgerLabel {
                text: parent.text
                font.pixelSize: 13
                verticalAlignment: Text.AlignVCenter
                leftPadding: 12
            }
            onTriggered: row.app.askDelete(row.table, row.record.id)
        }
    }
}
