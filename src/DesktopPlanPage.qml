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
        }, r))).filter(r => (!filter || r.type === (filter === 1 ? "income" : "expense")) && (!app.search || r.name.toLowerCase().includes(app.search.toLowerCase()))).sort((a, b) => (a.date || a.month).localeCompare(b.date || b.month))
    readonly property real dueTotal: bills.reduce((s, r) => s + r.amount, 0)
    readonly property real unallocated: backend.summary.plannedIncome - backend.summary.plannedExpense
    readonly property real spentRatio: backend.summary.expense / Math.max(1, backend.summary.plannedExpense)
    readonly property var next: backend.data.plans.filter(r => r.month === app.monthKey(1) && r.currency === backend.currency)
    readonly property int daysRemaining: {
        if (backend.month < app.today.slice(0, 7))
            return 0;
        const parts = backend.month.split("-");
        const days = new Date(Number(parts[0]), Number(parts[1]), 0).getDate();
        return backend.month === app.today.slice(0, 7) ? days - Number(app.today.slice(8)) + 1 : days;
    }
    spacing: 24
    GridLayout {
        Layout.fillWidth: true
        columns: plan.width > 850 ? 2 : 1
        rowSpacing: 16
        columnSpacing: 16
        DesktopHero {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 5
            implicitHeight: 256
            label: qsTr("Left to budget")
            badge: qsTr("%1% spent").arg(Math.round(plan.spentRatio * 100))
            value: plan.app.money(plan.unallocated)
            subtitle: qsTr("Monthly plan · %1").arg(backend.month)
            LedgerProgress {
                Layout.fillWidth: true
                value: plan.spentRatio
                tint: LedgerStyle.ink
                color: LedgerStyle.paper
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
            Layout.minimumWidth: 0
            Layout.preferredWidth: 7
            columns: 2
            rowSpacing: 16
            columnSpacing: 16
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
                        value: plan.dueTotal,
                        icon: "receipt"
                    },
                    {
                        label: qsTr("Safe daily pace"),
                        value: plan.daysRemaining && backend.summary.plannedExpense ? Math.max(0, backend.summary.plannedExpense - backend.summary.expense) / plan.daysRemaining : null,
                        icon: "calendar"
                    }
                ]
                delegate: DesktopMetric {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    implicitHeight: 120
                    label: modelData.label
                    value: modelData.value === null ? "—" : plan.app.money(modelData.value)
                    symbol: modelData.icon
                }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: plan.width > 850 ? 2 : 1
        rowSpacing: 16
        columnSpacing: 16
        DesktopPanel {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 7
            RowLayout {
                Layout.fillWidth: true
                LedgerLabel {
                    text: qsTr("Upcoming")
                    font.pixelSize: 18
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
                options: [qsTr("All"), qsTr("Income"), qsTr("Expenses")]
                currentIndex: plan.filter
                onSelected: function (index) {
                    plan.filter = index;
                }
            }
            Repeater {
                model: plan.entries
                delegate: DesktopRecord {
                    required property var modelData
                    Layout.fillWidth: true
                    app: plan.app
                    record: modelData
                    table: modelData._table
                }
            }
            LedgerLabel {
                visible: !plan.entries.length
                text: qsTr("No expected entries yet. Add income or a payment with its full due date.")
                color: LedgerStyle.muted
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.pixelSize: 12
                Layout.fillWidth: true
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
                        text: qsTr("Planned income − expenses")
                        color: LedgerStyle.secondaryOnDark
                        font.pixelSize: 10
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
        DesktopPanel {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 5
            RowLayout {
                Layout.fillWidth: true
                LedgerLabel {
                    text: qsTr("Categories")
                    font.pixelSize: 18
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                }
                LedgerBadge {
                    text: qsTr("%1 active").arg(plan.app.count(backend.summary.budgets.length))
                }
            }
            Repeater {
                model: backend.summary.budgets
                delegate: DesktopRecord {
                    required property var modelData
                    Layout.fillWidth: true
                    app: plan.app
                    record: modelData
                    table: "budgets"
                    actions: false
                }
            }
            LedgerLabel {
                visible: !backend.summary.budgets.length
                text: qsTr("Set category limits in Budgets & goals to track planned spending here.")
                font.pixelSize: 12
                color: LedgerStyle.muted
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            LedgerLabel {
                text: qsTr("Add or remove categories anytime in Settings.")
                font.pixelSize: 11
                color: LedgerStyle.muted
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            LedgerButton {
                text: qsTr("Manage categories")
                onClicked: plan.app.page = 4
            }
        }
    }
    DesktopPanel {
        Layout.fillWidth: true
        color: LedgerStyle.surface
        border.width: 0
        RowLayout {
            Layout.fillWidth: true
            LedgerLabel {
                text: qsTr("Next month forecast")
                font.pixelSize: 16
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
            }
            LedgerAmount {
                text: plan.app.money(plan.next.reduce((s, r) => s + (r.type === "income" ? r.amount : -r.amount), 0))
                font.pixelSize: 18
            }
            LedgerButton {
                text: qsTr("Open next month")
                onClicked: backend.month = plan.app.monthKey(1)
            }
        }
        LedgerLabel {
            text: qsTr("Forecast uses existing income and expense plans for %1.").arg(plan.app.monthKey(1))
            font.pixelSize: 11
            color: LedgerStyle.muted
            Layout.fillWidth: true
        }
    }
}
