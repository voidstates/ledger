import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: plan
    required property var app
    property int filter: 0
    readonly property var plans: backend.data.plans.filter(r => r.month === backend.month && r.currency === backend.currency)
    readonly property var bills: backend.data.bills.filter(r => r.date.slice(0, 7) === backend.month && r.currency === backend.currency)
    readonly property var entries: plans.map(r => Object.assign({
            _table: "plans"
        }, r)).concat(bills.map(r => Object.assign({
            _table: "bills",
            type: "expense"
        }, r))).filter(r => !filter || r.type === (filter === 1 ? "income" : "expense")).sort((a, b) => (a.date || a.month).localeCompare(b.date || b.month))
    readonly property real unallocated: backend.summary.plannedIncome - backend.summary.plannedExpense
    readonly property real ratio: backend.summary.expense / Math.max(1, backend.summary.plannedExpense)
    readonly property int remainingDays: {
        const parts = backend.month.split("-");
        const days = new Date(Number(parts[0]), Number(parts[1]), 0).getDate();
        return backend.month < app.today.slice(0, 7) ? 0 : backend.month === app.today.slice(0, 7) ? days - Number(app.today.slice(8)) + 1 : days;
    }
    spacing: 16
    MobileHero {
        Layout.fillWidth: true
        label: qsTr("Left to budget")
        value: plan.app.money(plan.unallocated)
        badge: qsTr("%1% spent").arg(Math.round(plan.ratio * 100))
        subtitle: qsTr("Monthly plan · %1").arg(backend.month)
        LedgerProgress {
            Layout.fillWidth: true
            value: plan.ratio
            color: LedgerStyle.paper
            tint: LedgerStyle.ink
        }
        RowLayout {
            Layout.fillWidth: true
            LedgerAmount {
                text: qsTr("%1 spent").arg(plan.app.money(backend.summary.expense))
                font.pixelSize: 10
                Layout.fillWidth: true
            }
            LedgerAmount {
                text: qsTr("%1 planned").arg(plan.app.money(backend.summary.plannedExpense))
                font.pixelSize: 10
            }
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
                    label: qsTr("Planned income"),
                    value: backend.summary.plannedIncome,
                    icon: "income"
                },
                {
                    label: qsTr("Planned spend"),
                    value: backend.summary.plannedExpense,
                    icon: "expense"
                },
                {
                    label: qsTr("Upcoming bills"),
                    value: plan.bills.reduce((s, r) => s + r.amount, 0),
                    icon: "receipt"
                },
                {
                    label: qsTr("Safe daily pace"),
                    value: plan.remainingDays && backend.summary.plannedExpense ? Math.max(0, backend.summary.plannedExpense - backend.summary.expense) / plan.remainingDays : null,
                    icon: "calendar"
                }
            ]
            delegate: MobileMetric {
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                label: modelData.label
                value: modelData.value === null ? "—" : plan.app.money(modelData.value)
                symbol: modelData.icon
            }
        }
    }
    MobilePanel {
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            LedgerLabel {
                text: qsTr("Upcoming")
                font.pixelSize: 16
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
            }
            LedgerButton {
                text: qsTr("Add upcoming")
                fill: LedgerStyle.neon
                font.pixelSize: 11
                onClicked: plan.app.openEditor("plans", {})
            }
        }
        DesktopSegment {
            Layout.fillWidth: true
            options: [qsTr("All"), qsTr("Income"), qsTr("Expenses")]
            currentIndex: plan.filter
            onSelected: function (index) {
                plan.filter = index;
            }
        }
        Repeater {
            model: plan.entries
            delegate: MobilePanel {
                required property var modelData
                Layout.fillWidth: true
                padding: 12
                radius: 16
                color: LedgerStyle.surface
                border.width: 0
                MobileFinanceRow {
                    Layout.fillWidth: true
                    app: plan.app
                    record: modelData
                    table: modelData._table
                }
            }
        }
        LedgerLabel {
            visible: !plan.entries.length
            text: qsTr("Add expected income or a payment with its due date.")
            color: LedgerStyle.muted
            font.pixelSize: 12
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 48
            radius: 16
            color: LedgerStyle.ink
            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                LedgerLabel {
                    text: qsTr("Net planned")
                    color: LedgerStyle.secondaryOnDark
                    font.pixelSize: 11
                    Layout.fillWidth: true
                }
                LedgerAmount {
                    text: plan.app.money(plan.unallocated)
                    color: LedgerStyle.neon
                    font.pixelSize: 12
                }
            }
        }
    }
    MobilePanel {
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            LedgerLabel {
                text: qsTr("Categories")
                font.pixelSize: 16
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
            }
            LedgerBadge {
                text: qsTr("%1 active").arg(plan.app.count(backend.summary.budgets.length))
            }
        }
        Repeater {
            model: backend.summary.budgets
            delegate: MobilePanel {
                required property var modelData
                Layout.fillWidth: true
                padding: 14
                radius: 16
                color: LedgerStyle.surface
                border.width: 0
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: modelData.name
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        Layout.fillWidth: true
                    }
                    LedgerAmount {
                        text: plan.app.money(modelData.spent) + " / " + plan.app.money(modelData.amount)
                        font.pixelSize: 10
                        Layout.maximumWidth: parent.width * 0.56
                        elide: Text.ElideRight
                    }
                }
                LedgerProgress {
                    Layout.fillWidth: true
                    value: modelData.spent / Math.max(1, modelData.amount)
                }
                LedgerLabel {
                    visible: modelData.spent > modelData.amount
                    text: qsTr("Over budget")
                    font.pixelSize: 11
                }
            }
        }
        LedgerLabel {
            visible: !backend.summary.budgets.length
            text: qsTr("Category limits appear here when you add a budget.")
            color: LedgerStyle.muted
            font.pixelSize: 12
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        LedgerLabel {
            text: qsTr("Add or remove spending categories anytime in Settings.")
            color: LedgerStyle.muted
            font.pixelSize: 11
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
    }
}
