import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: plan
    required property LedgerPalette colors
    required property var model
    readonly property var overview: model.planPresentation || ({})
    readonly property var activePlan: (model.planCards || []).find(card => card.id === model.activePlanId)
    property string expenseFilter: ""
    signal monthRequested()
    signal planRequested(string planId)
    signal editRequested(string kind, string record, string preset)
    signal detailsRequested()
    spacing: 19
    function amount(value: string): string {
        const prefix = model.currency + " "
        return value.startsWith(prefix) ? value.slice(prefix.length) : value
    }
    component Mono: Label {
        color: plan.colors.ink
        font.family: plan.colors.family
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    component PlanFrame: LedgerFrame {
        colors: plan.colors
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        visible: !!plan.activePlan
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 10
        spacing: 8
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 0
            ToolButton {
                id: planPicker
                objectName: "mobilePlanSwitcher"
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                padding: 0
                text: plan.activePlan?.name || qsTr("Plan")
                Accessible.name: qsTr("Choose plan")
                onClicked: planMenu.open()
                contentItem: RowLayout {
                    spacing: 6
                    Mono { text: planPicker.text; Layout.maximumWidth: Math.max(0, planPicker.width - 23); font.pixelSize: 21; font.bold: true }
                    Mono { text: "⌄"; color: plan.colors.accent; font.pixelSize: 18 }
                    Item { Layout.fillWidth: true }
                }
                background: Rectangle { color: planPicker.activeFocus || planPicker.down ? plan.colors.hover : "transparent" }
                Menu {
                    id: planMenu
                    Instantiator {
                        model: plan.model.planCards || []
                        delegate: MenuItem {
                            required property var modelData
                            text: modelData.name
                            onTriggered: plan.planRequested(modelData.id)
                        }
                        onObjectAdded: (index, item) => planMenu.insertItem(index, item)
                        onObjectRemoved: (index, item) => planMenu.removeItem(item)
                    }
                    MenuItem { text: qsTr("Choose month"); onTriggered: plan.monthRequested() }
                    MenuItem { text: qsTr("Create monthly plan"); onTriggered: plan.editRequested("newPlan", "", "") }
                    MenuItem { text: qsTr("Plan options"); visible: !!plan.activePlan; onTriggered: plan.detailsRequested() }
                }
            }
            Mono {
                Layout.fillWidth: true
                text: qsTr("Plan · %1").arg(plan.model.monthLabel || "")
                color: plan.colors.muted
                font.pixelSize: 12
            }
        }
        LedgerButton {
            colors: plan.colors
            objectName: "mobileEditPlan"
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44
            enabled: !!plan.activePlan
            Accessible.name: qsTr("Edit plan")
            onClicked: plan.model.canEdit ? plan.editRequested("funds", "", "") : plan.detailsRequested()
            contentItem: Item {
                LedgerGlyph { anchors.centerIn: parent; symbol: "pencil"; ink: plan.colors.accent; width: 18; height: width }
            }
        }
        LedgerButton {
            id: plus
            colors: plan.colors
            objectName: "mobilePlanAdd"
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44
            emphasized: true
            text: "+"
            Accessible.name: plan.activePlan ? qsTr("Add to plan") : qsTr("Create monthly plan")
            onClicked: plan.activePlan ? addMenu.open() : plan.editRequested("newPlan", "", "")
            Menu {
                id: addMenu
                MenuItem { text: qsTr("Add income"); enabled: !!plan.model.canEdit; onTriggered: plan.editRequested("planIncome", "", "") }
                MenuItem { text: qsTr("Add expense"); enabled: !!plan.model.canEdit; onTriggered: plan.editRequested("item", "", "Fixed") }
                MenuItem { text: qsTr("Create monthly plan"); onTriggered: plan.editRequested("newPlan", "", "") }
            }
        }
    }
    Mono { visible: !plan.activePlan; Layout.fillWidth: true; text: qsTr("No saved plan for this month."); color: plan.colors.muted; wrapMode: Text.Wrap }
    PlanFrame {
        legend: qsTr("Overview")
        legendGlyph: "target"
        implicitHeight: overviewBody.implicitHeight + 34
        ColumnLayout {
            id: overviewBody
            anchors.fill: parent
            anchors.margins: 15
            anchors.topMargin: 21
            spacing: 13
            DashboardMetrics {
                Layout.fillWidth: true
                colors: plan.colors
                entries: [
                    {label: qsTr("Expected income"), value: plan.overview.income, tone: plan.colors.positive},
                    {label: qsTr("Planned expense"), value: plan.overview.planned, tone: plan.colors.caution}
                ]
            }
            DashboardMetrics {
                Layout.fillWidth: true
                colors: plan.colors
                entries: [
                    {label: qsTr("Still to pay"), value: plan.overview.due, tone: plan.colors.caution},
                    {label: qsTr("Projected balance"), value: plan.overview.original}
                ]
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: plan.colors.edge }
            RowLayout {
                Layout.fillWidth: true
                Mono { Layout.fillWidth: true; text: qsTr("Paid this month"); color: plan.colors.muted; font.pixelSize: 11 }
                Mono { text: qsTr("%1 of %2").arg(plan.overview.paid || "—").arg(plan.overview.planned || "—"); color: plan.colors.positive; font.pixelSize: 11 }
            }
            MobileSegments { Layout.fillWidth: true; colors: plan.colors; fraction: plan.overview.paidProgress || 0 }
        }
    }
    DashboardCategories {
        id: categoryIcons
        visible: !!plan.activePlan
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        colors: plan.colors
        spending: plan.model.planCategories || ({})
        currency: plan.model.currency || ""
        caption: qsTr("planned")
        emptyText: qsTr("No planned expenses.")
    }
    PlanFrame {
        legend: qsTr("Expected income")
        legendGlyph: "transactions"
        implicitHeight: incomeBody.implicitHeight + 35
        ColumnLayout {
            id: incomeBody
            anchors.fill: parent
            anchors.margins: 15
            anchors.topMargin: 21
            spacing: 4
            RowLayout {
                Layout.fillWidth: true
                Mono { Layout.fillWidth: true; text: qsTr("Total"); color: plan.colors.muted; font.capitalization: Font.AllUppercase; font.pixelSize: 11 }
                Mono { text: plan.overview.income || "—"; color: plan.colors.positive; font.bold: true }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: plan.colors.edge }
            Mono { visible: !(plan.model.planIncome?.rows || []).length; text: qsTr("No expected income."); color: plan.colors.muted }
            Repeater {
                model: plan.model.planIncome?.rows || []
                MobileSummaryRow {
                    required property var modelData
                    Layout.fillWidth: true
                    colors: plan.colors
                    title: modelData.cells[0]
                    subtitle: modelData.cells[1] === "—" ? "" : modelData.cells[1]
                    amount: plan.amount(modelData.cells[2])
                    glyph: "wallet"
                    onClicked: {
                        const action = modelData.actions[0]
                        if (action && action.name !== "incomePayments")
                            plan.editRequested(action.name, action.id, action.value)
                        else
                            plan.detailsRequested()
                    }
                }
            }
        }
    }
    PlanFrame {
        legend: qsTr("Expected expenses")
        legendGlyph: "trend"
        implicitHeight: expensesBody.implicitHeight + 36
        ColumnLayout {
            id: expensesBody
            anchors.fill: parent
            anchors.margins: 15
            anchors.topMargin: 21
            spacing: 9
            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                Repeater {
                    model: [{label: qsTr("All"), key: ""}, {label: qsTr("Fixed"), key: "Fixed"}, {label: qsTr("One time"), key: "One-time"}]
                    LedgerButton {
                        required property var modelData
                        colors: plan.colors
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: 34
                        text: modelData.label
                        emphasized: plan.expenseFilter === modelData.key
                        onClicked: plan.expenseFilter = modelData.key
                    }
                }
            }
            readonly property var groups: (plan.model.planGroups || []).filter(group => group.kind !== "Savings" && group.rows.length && (!plan.expenseFilter || group.kind === plan.expenseFilter))
            Mono { visible: !expensesBody.groups.length; text: qsTr("No planned expenses."); color: plan.colors.muted }
            Repeater {
                model: expensesBody.groups
                delegate: ColumnLayout {
                    id: expenseGroup
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 3
                    RowLayout {
                        Layout.fillWidth: true
                        Mono {
                            Layout.fillWidth: true
                            text: expenseGroup.modelData.kind === "One-time" ? qsTr("One time") : expenseGroup.modelData.kind === "Fixed" ? qsTr("Fixed") : qsTr("Variable")
                            color: plan.colors.muted
                            font.capitalization: Font.AllUppercase
                            font.pixelSize: 11
                        }
                        Mono { text: expenseGroup.modelData.total; color: plan.colors.caution; font.bold: true }
                    }
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: plan.colors.edge }
                    Repeater {
                        model: expenseGroup.modelData.rows
                        MobileSummaryRow {
                            required property var modelData
                            Layout.fillWidth: true
                            colors: plan.colors
                            title: modelData.name
                            subtitle: modelData.due || ""
                            amount: modelData.expected
                            glyph: categoryIcons.categoryGlyph(modelData.category)
                            tone: plan.colors.caution
                            onClicked: plan.model.canEdit ? plan.editRequested("item", modelData.id, "") : plan.detailsRequested()
                        }
                    }
                }
            }
        }
    }
}
