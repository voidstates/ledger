import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: home
    required property var app
    readonly property var accounts: backend.summary.accounts
    readonly property var goal: backend.data.goals.find(g => g.currency === backend.currency) || null
    readonly property var bills: backend.data.bills.filter(b => b.currency === backend.currency).slice().sort((a, b) => a.date.localeCompare(b.date))
    spacing: 16
    MobileHero {
        Layout.fillWidth: true
        label: qsTr("Total balance")
        badge: home.app.hideBalances ? "••••" : (backend.summary.net >= 0 ? "+" : "") + home.app.money(backend.summary.net)
        value: home.app.hideBalances ? "••••••" : home.app.money(backend.summary.balance)
        amountObjectName: "balance"
        subtitle: qsTr("All %1 accounts · %2").arg(backend.currency).arg(new Date(backend.month + "-15").toLocaleDateString(Qt.locale(translator.language), "MMMM yyyy"))
        RowLayout {
            spacing: 10
            LedgerButton {
                text: qsTr("Monthly plan")
                fill: LedgerStyle.ink
                font.pixelSize: 12
                onClicked: home.app.page = 2
            }
            LedgerButton {
                objectName: "toggleBalance"
                text: home.app.hideBalances ? qsTr("Show") : qsTr("Hide")
                font.pixelSize: 12
                Accessible.name: home.app.hideBalances ? qsTr("Show balances") : qsTr("Hide balances")
                onClicked: home.app.hideBalances = !home.app.hideBalances
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 4
        columnSpacing: 4
        MobileQuickAction {
            Layout.fillWidth: true
            symbol: "plus"
            label: qsTr("Add")
            Accessible.name: qsTr("Add transaction")
            onClicked: home.app.openEditor("transactions", {})
        }
        MobileQuickAction {
            Layout.fillWidth: true
            symbol: "activity"
            label: qsTr("Activity")
            onClicked: home.app.page = 1
        }
        MobileQuickAction {
            Layout.fillWidth: true
            symbol: "savings"
            label: qsTr("Budgets")
            onClicked: home.app.page = 5
        }
        MobileQuickAction {
            Layout.fillWidth: true
            symbol: "lock"
            label: qsTr("Backup")
            Accessible.name: qsTr("Backup & categories")
            onClicked: home.app.page = 10
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 12
        rowSpacing: 12
        Repeater {
            model: [
                {
                    label: qsTr("Income"),
                    amount: backend.summary.income,
                    icon: "income"
                },
                {
                    label: qsTr("Expenses"),
                    amount: backend.summary.expense,
                    icon: "expense"
                },
                {
                    label: qsTr("Monthly savings"),
                    amount: backend.summary.net,
                    icon: "savings"
                },
                {
                    label: qsTr("Net worth"),
                    amount: backend.summary.netWorth,
                    icon: "investment"
                }
            ]
            delegate: MobileMetric {
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                label: modelData.label
                value: home.app.hideBalances ? "••••" : home.app.money(modelData.amount)
                symbol: modelData.icon
            }
        }
    }
    MobileCashflow {
        app: home.app
        Layout.fillWidth: true
    }
    RowLayout {
        Layout.fillWidth: true
        LedgerLabel {
            text: qsTr("Your pockets")
            font.pixelSize: 14
            font.weight: Font.ExtraBold
            Layout.fillWidth: true
        }
        LedgerLabel {
            text: qsTr("%1 active").arg(home.app.count(home.accounts.length))
            color: LedgerStyle.muted
            font.pixelSize: 11
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 12
        rowSpacing: 12
        Repeater {
            model: home.accounts.slice(0, 2)
            delegate: MobilePanel {
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                padding: 16
                spacing: 12
                color: LedgerStyle.surface
                border.width: 0
                DesktopIcon {
                    name: modelData.icon || "wallet"
                    badge: false
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                }
                LedgerLabel {
                    text: modelData.name
                    color: LedgerStyle.muted
                    font.pixelSize: 11
                    Layout.fillWidth: true
                }
                LedgerAmount {
                    text: home.app.hideBalances ? "••••" : home.app.money(modelData.balance, modelData.currency)
                    font.pixelSize: 13
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 10
                }
            }
        }
    }
    Repeater {
        model: home.accounts.slice(2)
        delegate: MobilePanel {
            required property var modelData
            Layout.fillWidth: true
            padding: 16
            color: LedgerStyle.surface
            border.width: 0
            MobileFinanceRow {
                Layout.fillWidth: true
                app: home.app
                record: modelData
                table: "accounts"
                actions: false
            }
        }
    }
    LedgerButton {
        visible: !home.accounts.length
        text: qsTr("Add account")
        fill: LedgerStyle.ink
        onClicked: home.app.openEditor("accounts", {})
    }
    MobilePanel {
        Layout.fillWidth: true
        color: LedgerStyle.ink
        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            LedgerRing {
                value: home.goal ? home.goal.saved / Math.max(1, home.goal.amount) : 0
                Layout.preferredWidth: 64
                Layout.preferredHeight: 64
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 5
                LedgerLabel {
                    text: qsTr("Savings goal")
                    color: LedgerStyle.secondaryOnDark
                    font.pixelSize: 11
                }
                LedgerLabel {
                    text: home.goal ? home.goal.name : qsTr("Your next goal")
                    color: LedgerStyle.paper
                    font.pixelSize: 18
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                }
                LedgerAmount {
                    text: home.goal ? (home.app.hideBalances ? "••••" : home.app.money(home.goal.saved) + " / " + home.app.money(home.goal.amount)) : qsTr("Set a savings target")
                    color: LedgerStyle.secondaryOnDark
                    font.pixelSize: 10
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
            DesktopIconButton {
                symbol: "flight"
                fill: LedgerStyle.ink
                ink: LedgerStyle.neon
                accessibleLabel: qsTr("Savings goals")
                onClicked: home.app.page = 6
            }
        }
    }
    MobilePanel {
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            LedgerLabel {
                text: qsTr("Upcoming payments")
                font.pixelSize: 16
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
            }
            LedgerBadge {
                text: qsTr("%1 due").arg(home.app.count(home.bills.length))
                tint: LedgerStyle.neon
            }
        }
        LedgerAmount {
            text: home.app.hideBalances ? "••••" : home.app.money(home.bills.reduce((s, b) => s + b.amount, 0))
            color: LedgerStyle.muted
            font.pixelSize: 11
            Layout.fillWidth: true
        }
        Repeater {
            model: home.bills.slice(0, 3)
            delegate: MobilePanel {
                required property var modelData
                Layout.fillWidth: true
                padding: 12
                radius: 16
                color: LedgerStyle.surface
                border.width: 0
                MobileFinanceRow {
                    Layout.fillWidth: true
                    app: home.app
                    record: modelData
                    table: "bills"
                    actions: false
                }
            }
        }
        LedgerLabel {
            visible: !home.bills.length
            text: qsTr("No upcoming payments")
            color: LedgerStyle.muted
            font.pixelSize: 12
        }
        LedgerButton {
            text: qsTr("Manage bills")
            onClicked: home.app.page = 7
        }
    }
}
