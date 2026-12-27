import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property var app
    readonly property bool billsView: [7, 8].includes(app.page)
    readonly property bool budgetView: app.page === 5
    readonly property var goals: backend.data.goals.filter(r => r.currency === backend.currency)
    readonly property var bills: backend.data.bills.filter(r => r.currency === backend.currency).slice().sort((a, b) => a.date.localeCompare(b.date))
    readonly property var debts: backend.data.debts.filter(r => r.currency === backend.currency)
    readonly property var budgets: backend.summary.budgets
    readonly property var featured: goals[0] || null
    readonly property real limit: budgets.reduce((s, r) => s + r.amount, 0)
    readonly property real spent: budgets.reduce((s, r) => s + r.spent, 0)
    readonly property real due: bills.filter(r => r.date.slice(0, 7) === backend.month).reduce((s, r) => s + r.amount, 0)
    readonly property real paid: backend.data.transactions.filter(t => t.tags === "bill" && t.date.slice(0, 7) === backend.month && t.date <= app.today && app.currencyFor({
            account: t.account
        }) === backend.currency).reduce((s, t) => s + t.amount, 0)
    spacing: 16
    MobileHero {
        visible: page.billsView || page.budgetView
        Layout.fillWidth: true
        label: page.billsView ? qsTr("Monthly obligations") : qsTr("Monthly budget")
        badge: page.billsView ? qsTr("%1 bills · %2 loans").arg(page.app.count(page.bills.length)).arg(page.app.count(page.debts.length)) : qsTr("%1 limits").arg(page.app.count(page.budgets.length))
        value: page.app.money(page.billsView ? page.paid + page.due : page.limit)
        subtitle: page.billsView ? qsTr("%1 paid · %2 left").arg(page.app.money(page.paid)).arg(page.app.money(page.due)) : qsTr("%1 spent · %2 left").arg(page.app.money(page.spent)).arg(page.app.money(page.limit - page.spent))
    }
    GridLayout {
        visible: page.billsView
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 12
        MobileMetric {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            showIcon: false
            label: qsTr("Recurring bills")
            value: page.app.money(page.bills.filter(r => r.frequency !== "once").reduce((s, r) => s + r.amount, 0))
        }
        MobileMetric {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            showIcon: false
            label: qsTr("Total debt")
            value: page.app.money(backend.summary.debt)
        }
    }
    MobilePanel {
        visible: !page.billsView && !page.budgetView
        Layout.fillWidth: true
        color: LedgerStyle.ink
        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            LedgerRing {
                value: page.featured ? page.featured.saved / Math.max(1, page.featured.amount) : 0
                Layout.preferredWidth: 64
                Layout.preferredHeight: 64
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 5
                LedgerLabel {
                    text: qsTr("Featured goal")
                    color: LedgerStyle.secondaryOnDark
                    font.pixelSize: 11
                }
                LedgerLabel {
                    text: page.featured ? page.featured.name : qsTr("Your next goal")
                    color: LedgerStyle.paper
                    font.pixelSize: 20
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
            DesktopIconButton {
                symbol: "flight"
                fill: LedgerStyle.ink
                ink: LedgerStyle.neon
                accessibleLabel: page.featured ? qsTr("Edit %1").arg(page.featured.name) : qsTr("Add goal")
                onClicked: page.app.openEditor("goals", page.featured || {})
            }
        }
    }
    DesktopSegment {
        visible: !page.billsView
        Layout.fillWidth: true
        options: [qsTr("Goals"), qsTr("Budgets")]
        currentIndex: page.budgetView ? 1 : 0
        onSelected: function (index) {
            page.app.page = index ? 5 : 6;
        }
    }
    Repeater {
        model: !page.billsView && !page.budgetView ? page.goals.slice(1) : []
        delegate: MobilePanel {
            required property var modelData
            Layout.fillWidth: true
            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: qsTr("Savings goal")
                        font.pixelSize: 11
                        color: LedgerStyle.muted
                    }
                    LedgerLabel {
                        text: modelData.name
                        font.pixelSize: 16
                        font.weight: Font.ExtraBold
                        Layout.fillWidth: true
                    }
                }
                LedgerBadge {
                    text: page.app.percent(modelData.saved / Math.max(1, modelData.amount) * 100)
                    tint: LedgerStyle.neon
                }
                DesktopIconButton {
                    symbol: "edit"
                    fill: LedgerStyle.surface
                    ink: LedgerStyle.ink
                    accessibleLabel: qsTr("Edit %1").arg(modelData.name)
                    onClicked: page.app.openEditor("goals", modelData)
                }
            }
            LedgerProgress {
                Layout.fillWidth: true
                value: modelData.saved / Math.max(1, modelData.amount)
            }
            RowLayout {
                Layout.fillWidth: true
                LedgerAmount {
                    text: page.app.money(modelData.saved) + " / " + page.app.money(modelData.amount)
                    font.pixelSize: 11
                    Layout.fillWidth: true
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 9
                }
                LedgerAmount {
                    text: qsTr("%1 left").arg(page.app.money(Math.max(0, modelData.amount - modelData.saved)))
                    color: LedgerStyle.muted
                    font.pixelSize: 10
                }
            }
        }
    }
    MobilePanel {
        visible: page.budgetView
        Layout.fillWidth: true
        LedgerLabel {
            text: qsTr("Category budgets")
            font.pixelSize: 16
            font.weight: Font.ExtraBold
        }
        Repeater {
            model: page.budgets
            delegate: MobilePanel {
                required property var modelData
                Layout.fillWidth: true
                color: LedgerStyle.surface
                border.width: 0
                radius: 16
                padding: 14
                spacing: 10
                MobileFinanceRow {
                    Layout.fillWidth: true
                    app: page.app
                    record: modelData
                    table: "budgets"
                }
                LedgerProgress {
                    Layout.fillWidth: true
                    value: modelData.spent / Math.max(1, modelData.amount)
                }
                LedgerAmount {
                    objectName: "budgetStatus" + modelData.id
                    text: modelData.spent > modelData.amount ? qsTr("Over budget by %1").arg(page.app.money(modelData.spent - modelData.amount)) : qsTr("%1 spent · %2 left").arg(page.app.money(modelData.spent)).arg(page.app.money(modelData.amount - modelData.spent))
                    font.pixelSize: 10
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
        }
        LedgerLabel {
            visible: !page.budgets.length
            text: qsTr("Set a monthly spending limit for a category.")
            color: LedgerStyle.muted
            font.pixelSize: 12
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        LedgerButton {
            text: qsTr("Add budget")
            fill: LedgerStyle.ink
            onClicked: page.app.openEditor("budgets", {})
        }
    }
    MobilePanel {
        visible: page.billsView
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            LedgerLabel {
                text: qsTr("Bills & subscriptions")
                font.pixelSize: 16
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
            }
            LedgerLabel {
                text: qsTr("%1 active").arg(page.app.count(page.bills.length))
                font.pixelSize: 11
                color: LedgerStyle.muted
            }
        }
        Repeater {
            model: page.bills
            delegate: MobileFinanceRow {
                required property var modelData
                Layout.fillWidth: true
                app: page.app
                record: modelData
                table: "bills"
            }
        }
        LedgerLabel {
            visible: !page.bills.length
            text: qsTr("No bills recorded yet")
            color: LedgerStyle.muted
            font.pixelSize: 12
        }
    }
    MobilePanel {
        visible: page.billsView
        Layout.fillWidth: true
        color: LedgerStyle.ink
        RowLayout {
            Layout.fillWidth: true
            LedgerLabel {
                text: qsTr("Loans & debt")
                color: LedgerStyle.paper
                font.pixelSize: 16
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
            }
            LedgerBadge {
                text: qsTr("%1 active").arg(page.app.count(page.debts.length))
                tint: LedgerStyle.neon
            }
        }
        Repeater {
            model: page.debts
            delegate: ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 8
                MobileFinanceRow {
                    Layout.fillWidth: true
                    app: page.app
                    record: modelData
                    table: "debts"
                    dark: true
                }
                LedgerProgress {
                    Layout.fillWidth: true
                    color: "#27272A"
                    value: modelData.saved / Math.max(1, modelData.amount)
                }
            }
        }
        LedgerLabel {
            visible: !page.debts.length
            text: qsTr("Track outstanding balances and manual repayment progress.")
            color: LedgerStyle.secondaryOnDark
            font.pixelSize: 12
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        LedgerButton {
            text: qsTr("Add loan")
            fill: LedgerStyle.neon
            onClicked: page.app.openEditor("debts", {})
        }
    }
    LedgerEmpty {
        visible: !page.billsView && !page.budgetView && !page.goals.length
        Layout.fillWidth: true
        title: qsTr("Name your next goal")
        detail: qsTr("Set a target and update your saved amount.")
        action: qsTr("Add goal")
        onTriggered: page.app.openEditor("goals", {})
    }
}
