import QtQuick
import QtQuick.Layouts

DesktopPanel {
    id: row
    required property var app
    required property var record
    required property string table
    property bool dark: false
    property bool actions: true
    readonly property color foreground: dark ? LedgerStyle.paper : LedgerStyle.ink
    readonly property color secondary: dark ? LedgerStyle.secondaryOnDark : LedgerStyle.muted
    readonly property var posted: table === "plans" && record.transactionId ? backend.data.transactions.find(t => t.id === record.transactionId) : null
    readonly property bool completed: !!posted || !!record._done
    readonly property real used: table === "budgets" ? (record.spent || 0) : (record.saved || 0)
    readonly property bool progress: ["budgets", "goals", "debts"].includes(table)
    readonly property bool over: table === "budgets" && used > record.amount
    padding: 14
    spacing: 10
    radius: 16
    color: completed ? "#DCFCE7" : dark ? "#18181B" : LedgerStyle.surface
    border.width: 0
    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        DesktopIcon {
            name: row.record.icon || (row.record.category ? row.app.iconFor(row.record) : row.table === "bills" ? "subscription" : row.table === "debts" ? "loan" : row.table === "goals" ? "flight" : row.table === "accounts" ? "wallet" : row.record.type === "income" ? "income" : row.record.type === "transfer" ? "transfer" : "expense")
            fill: row.record.type === "income" ? LedgerStyle.neon : row.dark ? LedgerStyle.neon : LedgerStyle.paper
            ink: LedgerStyle.ink
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 4
            LedgerLabel {
                text: row.record.name
                color: row.foreground
                font.pixelSize: 14
                font.weight: Font.Bold
                Layout.fillWidth: true
            }
            LedgerLabel {
                text: row.table === "transactions" ? row.app.labelFor("categories", row.record.category) + " · " + row.app.labelFor("accounts", row.record.account) : row.table === "categories" ? (row.record.kind === "income" ? qsTr("Income category") : row.record.kind === "expense" ? qsTr("Expense category") : qsTr("Income and expenses")) : (row.record.date || row.record.month || row.record.currency || "")
                color: row.secondary
                font.pixelSize: 10
                Layout.fillWidth: true
            }
        }
        LedgerAmount {
            objectName: "desktopRecordAmount" + row.record.id
            visible: row.table !== "categories"
            text: (row.table === "transactions" || row.table === "plans" ? (row.record.type === "income" ? "+" : row.record.type === "expense" ? "−" : "↔ ") : "") + row.app.money(row.table === "accounts" ? row.record.balance : row.table === "debts" ? row.record.amount - row.used : row.record.amount, (row.table === "transactions" ? row.app.currencyFor({
                    account: row.record.account
                }) : row.app.currencyFor(row.record)))
            color: row.foreground
            font.pixelSize: 14
            font.weight: Font.Bold
            Layout.maximumWidth: row.width * 0.44
            elide: Text.ElideRight
        }
        DesktopIconButton {
            visible: row.actions && row.width > 400
            symbol: "edit"
            fill: LedgerStyle.paper
            ink: LedgerStyle.ink
            accessibleLabel: qsTr("Edit %1").arg(row.record.name)
            onClicked: row.app.openEditor(row.table, row.record)
        }
        DesktopIconButton {
            visible: row.actions && row.width > 400
            symbol: "delete"
            fill: LedgerStyle.paper
            ink: LedgerStyle.ink
            accessibleLabel: qsTr("Delete %1").arg(row.record.name)
            onClicked: row.app.askDelete(row.table, row.record.id)
        }
    }
    LedgerProgress {
        visible: row.progress
        Layout.fillWidth: true
        value: row.used / Math.max(1, row.record.amount)
        tint: row.over ? LedgerStyle.ink : LedgerStyle.neon
    }
    LedgerAmount {
        objectName: row.table === "budgets" ? "budgetStatus" + row.record.id : "desktopProgressStatus"
        visible: row.progress
        text: {
            if (row.over)
                return qsTr("Over budget by %1").arg(row.app.money(row.used - row.record.amount, row.record.currency));
            const pattern = row.table === "debts" ? qsTr("%1 of %2 · %3% paid off") : row.table === "goals" ? qsTr("%1 of %2 · %3% funded") : qsTr("%1 of %2 · %3% used");
            return pattern.arg(row.app.money(row.used, row.record.currency)).arg(row.app.money(row.record.amount, row.record.currency)).arg(Math.round(row.used / Math.max(1, row.record.amount) * 100));
        }
        color: row.secondary
        font.pixelSize: 10
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    LedgerLabel {
        visible: !!row.record.tags
        text: row.record.tags || ""
        color: row.secondary
        font.pixelSize: 10
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Flow {
        visible: row.actions
        Layout.fillWidth: true
        spacing: 6
        LedgerLabel {
            visible: row.completed
            text: qsTr("Completed")
            color: "#166534"
            font.pixelSize: 11
            font.weight: Font.Bold
        }
        LedgerButton {
            visible: row.table === "plans"
            objectName: "completePlan" + row.record.id
            text: row.posted ? qsTr("Edit transaction") : qsTr("Record transaction")
            fill: row.posted ? LedgerStyle.paper : LedgerStyle.ink
            font.pixelSize: 10
            onClicked: row.posted ? row.app.openEditor("transactions", row.posted) : row.app.completePlannedItem(row.record)
        }
        LedgerButton {
            visible: row.table === "bills"
            text: qsTr("Record payment")
            fill: LedgerStyle.ink
            font.pixelSize: 10
            onClicked: row.app.askPayment(row.record.id)
        }
        DesktopIconButton {
            visible: row.width <= 400
            symbol: "edit"
            fill: LedgerStyle.paper
            ink: LedgerStyle.ink
            accessibleLabel: qsTr("Edit %1").arg(row.record.name)
            onClicked: row.app.openEditor(row.table, row.record)
        }
        DesktopIconButton {
            visible: row.width <= 400
            symbol: "delete"
            fill: LedgerStyle.paper
            ink: LedgerStyle.ink
            accessibleLabel: qsTr("Delete %1").arg(row.record.name)
            onClicked: row.app.askDelete(row.table, row.record.id)
        }
    }
}
