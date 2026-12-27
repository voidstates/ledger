import QtQuick
import QtQuick.Layouts

LedgerCard {
    id: row
    required property var app
    required property var record
    required property string table
    property bool actions: true
    readonly property var recordedTransaction: table === "plans" && record.transactionId ? backend.data.transactions.find(r => r.id === record.transactionId) : null
    readonly property bool completed: !!recordedTransaction
    readonly property bool progress: ["budgets", "goals", "debts"].includes(table)
    readonly property real used: table === "budgets" ? (record.spent || 0) : (record.saved || 0)
    readonly property bool overBudget: table === "budgets" && used > record.amount
    implicitHeight: content.implicitHeight + 36
    color: overBudget ? "#FFF0F4" : LedgerStyle.card
    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            LedgerIcon {
                name: row.record.icon || (["transactions", "plans", "budgets", "bills"].includes(row.table) && row.record.category ? row.app.iconFor(row.record) : row.table === "bills" ? "subscription" : row.table === "debts" ? "loan" : row.table === "plans" ? "calendar" : row.table === "budgets" ? "jar" : "wallet")
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5
                LedgerLabel {
                    text: row.record.name
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                    font.pixelSize: 15
                }
                LedgerLabel {
                    text: row.table === "transactions" ? row.record.date + " · " + row.app.labelFor("accounts", row.record.account) : row.table === "categories" ? (row.record.parent ? row.app.labelFor("categories", row.record.parent) : qsTr("Top-level category")) : row.record.date || row.record.month || row.app.currencyFor(row.record)
                    color: LedgerStyle.muted
                    font.pixelSize: 11
                    Layout.fillWidth: true
                }
            }
            LedgerLabel {
                visible: row.table !== "categories"
                text: (row.table === "transactions" ? (row.record.type === "income" ? "+" : row.record.type === "expense" ? "−" : "↔ ") : "") + row.app.money(row.table === "accounts" ? row.record.balance : row.table === "debts" ? row.record.amount - (row.record.saved || 0) : row.record.amount, row.app.currencyFor(row.record))
                Layout.maximumWidth: row.width * 0.43
                font.pixelSize: row.app.mobile ? 18 : 22
                font.weight: Font.ExtraBold
                fontSizeMode: Text.Fit
                minimumPixelSize: 13
            }
            Rectangle {
                visible: row.table === "categories"
                implicitWidth: 25
                implicitHeight: 25
                radius: 8
                border.color: LedgerStyle.ink
                border.width: 1.5
                color: /^#[0-9a-fA-F]{6}$/.test(row.record.color || "") ? row.record.color : LedgerStyle.blue
                Accessible.name: row.record.color || qsTr("Default color")
            }
        }
        RowLayout {
            visible: ["transactions", "bills", "plans", "categories"].includes(row.table)
            Layout.fillWidth: true
            LedgerBadge {
                text: row.table === "transactions" ? row.app.typeText(row.record.type) : row.table === "categories" ? (row.record.kind === "income" ? qsTr("Income") : row.record.kind === "expense" ? qsTr("Expenses") : qsTr("Income and expenses")) : row.table === "plans" ? (row.completed ? (row.recordedTransaction.date > row.app.today ? qsTr("Scheduled") : row.record.type === "income" ? qsTr("Received") : qsTr("Paid")) : qsTr("Planned")) : row.record.date < row.app.today ? qsTr("Overdue") : qsTr("Upcoming")
                tint: row.table === "transactions" ? (row.record.type === "income" ? LedgerStyle.mint : row.record.type === "expense" ? LedgerStyle.pink : LedgerStyle.blue) : row.table === "bills" && row.record.date < row.app.today ? LedgerStyle.pink : LedgerStyle.butter
            }
            LedgerLabel {
                visible: row.table === "transactions" || row.table === "bills"
                text: row.app.labelFor("categories", row.record.category)
                font.pixelSize: 11
                color: LedgerStyle.muted
                Layout.fillWidth: true
            }
            Item {
                Layout.fillWidth: true
            }
        }
        LedgerProgress {
            visible: row.progress
            Layout.fillWidth: true
            value: row.used / Math.max(1, row.record.amount || 0)
            tint: row.overBudget ? LedgerStyle.red : row.table === "goals" ? LedgerStyle.violet : LedgerStyle.green
        }
        LedgerLabel {
            objectName: row.table === "budgets" ? "budgetStatus" + row.record.id : "progressStatus"
            visible: row.progress
            text: row.overBudget ? qsTr("Over budget by %1").arg(row.app.money(row.used - row.record.amount, row.record.currency)) : row.table === "budgets" ? qsTr("%1 spent · %2 left").arg(row.app.money(row.used, row.record.currency)).arg(row.app.money(row.record.amount - row.used, row.record.currency)) : row.table === "debts" ? qsTr("Repaid: %1 of %2").arg(row.app.money(row.used, row.record.currency)).arg(row.app.money(row.record.amount, row.record.currency)) : qsTr("Saved: %1 of %2").arg(row.app.money(row.used, row.record.currency)).arg(row.app.money(row.record.amount, row.record.currency))
            Layout.fillWidth: true
            color: row.overBudget ? LedgerStyle.red : LedgerStyle.muted
            font.pixelSize: 11
            font.weight: row.overBudget ? Font.Bold : Font.Medium
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        LedgerLabel {
            visible: !!row.record.tags
            text: row.record.tags || ""
            Layout.fillWidth: true
            color: LedgerStyle.muted
            font.pixelSize: 11
            maximumLineCount: 2
            wrapMode: Text.Wrap
        }
        Flow {
            visible: row.actions
            Layout.fillWidth: true
            spacing: 8
            LedgerButton {
                visible: row.table === "plans"
                objectName: "completePlan" + row.record.id
                text: row.completed ? qsTr("Edit transaction") : qsTr("Record transaction")
                fill: row.completed ? LedgerStyle.mint : LedgerStyle.yellow
                font.pixelSize: 11
                onClicked: row.completed ? row.app.openEditor("transactions", row.recordedTransaction) : row.app.completePlannedItem(row.record)
            }
            LedgerButton {
                visible: row.table === "bills"
                text: qsTr("Record payment")
                fill: LedgerStyle.yellow
                font.pixelSize: 11
                onClicked: row.app.askPayment(row.record.id)
            }
            LedgerButton {
                text: qsTr("Edit")
                font.pixelSize: 11
                Accessible.name: qsTr("Edit %1").arg(row.record.name)
                onClicked: row.app.openEditor(row.table, row.record)
            }
            LedgerButton {
                text: qsTr("Delete")
                ink: LedgerStyle.red
                font.pixelSize: 11
                Accessible.name: qsTr("Delete %1").arg(row.record.name)
                onClicked: row.app.askDelete(row.table, row.record.id)
            }
        }
    }
}
