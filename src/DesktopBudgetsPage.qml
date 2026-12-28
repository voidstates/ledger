import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property var app
    readonly property bool billsView: [7, 8].includes(app.page)
    readonly property var goals: backend.data.goals.filter(r => r.currency === backend.currency && (!app.search || r.name.toLowerCase().includes(app.search.toLowerCase())))
    readonly property var bills: app.recentRecords(backend.data.bills.filter(r => r.currency === backend.currency && (!app.search || r.name.toLowerCase().includes(app.search.toLowerCase()))))
    readonly property var debts: app.recentRecords(backend.data.debts.filter(r => r.currency === backend.currency && (!app.search || r.name.toLowerCase().includes(app.search.toLowerCase()))))
    readonly property var budgets: backend.summary.budgets.filter(r => !app.search || r.name.toLowerCase().includes(app.search.toLowerCase()))
    readonly property real saved: goals.reduce((s, r) => s + r.saved, 0)
    readonly property real target: goals.reduce((s, r) => s + r.amount, 0)
    readonly property real limit: budgets.reduce((s, r) => s + r.amount, 0)
    readonly property real spent: budgets.reduce((s, r) => s + r.spent, 0)
    readonly property real due: bills.filter(r => r.date.slice(0, 7) === backend.month).reduce((s, r) => s + r.amount, 0)
    readonly property real paid: backend.data.transactions.filter(t => t.tags === "bill" && t.date.slice(0, 7) === backend.month && t.date <= app.today && app.currencyFor(t) === backend.currency).reduce((s, t) => s + t.amount, 0)
    readonly property var featured: goals[0] || null
    spacing: 24
    GridLayout {
        Layout.fillWidth: true
        columns: page.width > 850 ? 2 : 1
        rowSpacing: 16
        columnSpacing: 16
        DesktopHero {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 5
            implicitHeight: page.billsView ? 218 : 280
            label: page.billsView ? qsTr("Monthly obligations") : qsTr("Total saved")
            badge: page.billsView ? qsTr("%1 bills · %2 debts").arg(page.app.count(page.bills.length)).arg(page.app.count(page.debts.length)) : qsTr("%1% funded").arg(Math.round(page.saved / Math.max(1, page.target) * 100))
            value: page.app.money(page.billsView ? page.paid + page.due : page.saved)
            subtitle: page.billsView ? qsTr("%1 paid · %2 remaining").arg(page.app.money(page.paid)).arg(page.app.money(page.due)) : qsTr("Across %1 active savings goals").arg(page.app.count(page.goals.length))
            LedgerProgress {
                visible: !page.billsView
                Layout.fillWidth: true
                value: page.saved / Math.max(1, page.target)
                color: LedgerStyle.paper
                tint: LedgerStyle.ink
            }
            LedgerAmount {
                visible: !page.billsView
                text: qsTr("%1 left to target").arg(page.app.money(Math.max(0, page.target - page.saved)))
                font.pixelSize: 10
                Layout.fillWidth: true
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 7
            spacing: 16
            DesktopPanel {
                visible: !page.billsView
                Layout.fillWidth: true
                color: LedgerStyle.ink
                padding: 20
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    LedgerRing {
                        value: page.featured ? page.featured.saved / Math.max(1, page.featured.amount) : 0
                        Layout.preferredWidth: 64
                        Layout.preferredHeight: 64
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        LedgerLabel {
                            text: qsTr("Featured goal")
                            color: LedgerStyle.secondaryOnDark
                            font.pixelSize: 10
                        }
                        LedgerLabel {
                            text: page.featured ? page.featured.name : qsTr("What comes next?")
                            color: LedgerStyle.paper
                            font.pixelSize: 18
                            font.weight: Font.ExtraBold
                            Layout.fillWidth: true
                        }
                        LedgerAmount {
                            text: page.featured ? page.app.money(page.featured.saved) + " / " + page.app.money(page.featured.amount) : qsTr("Set a savings target")
                            color: LedgerStyle.secondaryOnDark
                            font.pixelSize: 10
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                    }
                    LedgerButton {
                        text: page.featured ? qsTr("Update progress") : qsTr("Add goal")
                        fill: LedgerStyle.neon
                        font.pixelSize: 10
                        onClicked: page.app.openEditor("goals", page.featured || {})
                    }
                }
            }
            GridLayout {
                Layout.fillWidth: true
                columns: page.billsView ? 3 : 2
                columnSpacing: 16
                rowSpacing: 16
                Repeater {
                    model: page.billsView ? [
                        {
                            label: qsTr("Recurring bills"),
                            value: page.app.money(page.bills.filter(r => r.frequency !== "once").reduce((s, r) => s + r.amount, 0)),
                            icon: "subscription"
                        },
                        {
                            label: qsTr("Total debt"),
                            value: page.app.money(backend.summary.debt),
                            icon: "loan"
                        },
                        {
                            label: qsTr("Next due"),
                            value: page.bills.length ? page.bills.map(r => r.date).sort()[0] : "—",
                            icon: "calendar"
                        }
                    ] : [
                        {
                            label: qsTr("Monthly budget"),
                            value: page.app.money(page.spent) + " / " + page.app.money(page.limit),
                            icon: "budget"
                        },
                        {
                            label: qsTr("Budget remaining"),
                            value: page.app.money(page.limit - page.spent),
                            icon: "check"
                        }
                    ]
                    delegate: DesktopMetric {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        implicitHeight: page.billsView ? 218 : 120
                        vertical: page.billsView
                        label: modelData.label
                        value: modelData.value
                        symbol: modelData.icon
                    }
                }
            }
        }
    }
    LedgerField {
        Layout.fillWidth: true
        implicitHeight: 44
        Layout.minimumHeight: 44
        placeholderText: page.billsView ? qsTr("Search bills or debts…") : qsTr("Search budgets or goals…")
        text: page.app.search
        onTextEdited: page.app.search = text
        Accessible.name: qsTr("Search budgets, goals, bills, and debts")
    }
    GridLayout {
        Layout.fillWidth: true
        columns: page.width > 850 ? 2 : 1
        rowSpacing: 16
        columnSpacing: 16
        DesktopPanel {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: page.billsView ? 7 : 6
            RowLayout {
                Layout.fillWidth: true
                LedgerLabel {
                    text: page.billsView ? qsTr("Bills & subscriptions") : qsTr("Savings goals")
                    font.pixelSize: 18
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                }
                LedgerBadge {
                    text: qsTr("%1 active").arg(page.app.count(page.billsView ? page.bills.length : page.goals.length))
                }
                DesktopIconButton {
                    symbol: "plus"
                    accessibleLabel: page.billsView ? qsTr("Add bill") : qsTr("Add goal")
                    onClicked: page.app.openEditor(page.billsView ? "bills" : "goals", {})
                }
            }
            Repeater {
                model: page.billsView ? page.bills : page.goals
                delegate: DesktopRecord {
                    required property var modelData
                    Layout.fillWidth: true
                    app: page.app
                    record: modelData
                    table: page.billsView ? "bills" : "goals"
                }
            }
            LedgerEmpty {
                visible: !(page.billsView ? page.bills.length : page.goals.length)
                Layout.fillWidth: true
                title: page.billsView ? qsTr("Keep due dates in view") : qsTr("Name your next goal")
                detail: page.billsView ? qsTr("Add a bill, subscription, or one-time payment.") : qsTr("Set a target and update your saved amount.")
                action: page.billsView ? qsTr("Add bill") : qsTr("Add goal")
                onTriggered: page.app.openEditor(page.billsView ? "bills" : "goals", {})
            }
        }
        DesktopPanel {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: page.billsView ? 5 : 6
            color: page.billsView ? LedgerStyle.ink : LedgerStyle.paper
            RowLayout {
                Layout.fillWidth: true
                LedgerLabel {
                    text: page.billsView ? qsTr("Loans & debt") : qsTr("Category budgets")
                    color: page.billsView ? LedgerStyle.paper : LedgerStyle.ink
                    font.pixelSize: 18
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                }
                DesktopIconButton {
                    symbol: "plus"
                    fill: page.billsView ? LedgerStyle.neon : LedgerStyle.ink
                    accessibleLabel: page.billsView ? qsTr("Add loan") : qsTr("Add budget")
                    onClicked: page.app.openEditor(page.billsView ? "debts" : "budgets", {})
                }
            }
            Repeater {
                model: page.billsView ? page.debts : page.budgets
                delegate: DesktopRecord {
                    required property var modelData
                    Layout.fillWidth: true
                    app: page.app
                    record: modelData
                    table: page.billsView ? "debts" : "budgets"
                    dark: page.billsView
                }
            }
            LedgerLabel {
                visible: !(page.billsView ? page.debts.length : page.budgets.length)
                text: page.billsView ? qsTr("No debts recorded. Add a loan to track its outstanding balance and repayment progress.") : qsTr("Add a category budget to compare real spending against your limit.")
                color: page.billsView ? LedgerStyle.secondaryOnDark : LedgerStyle.muted
                font.pixelSize: 12
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            LedgerLabel {
                text: page.billsView ? qsTr("Repayment progress is entered manually. No bank payments are made.") : qsTr("Spending uses direct category assignments in the selected month and currency.")
                color: page.billsView ? LedgerStyle.secondaryOnDark : LedgerStyle.muted
                font.pixelSize: 10
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }
}
