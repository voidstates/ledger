import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ColumnLayout {
    id: view
    objectName: "planningScreen"
    required property var model
    required property LedgerPalette colors
    required property bool rightToLeft
    readonly property var summary: model.planPresentation || ({})
    readonly property bool wide: width >= 790
    readonly property bool narrow: width < 480
    readonly property var cards: model.planCards || []
    readonly property string selectedPlanId: model.activePlanId || ""
    property string openedPlanId: ""
    readonly property bool detailsOpen: openedPlanId !== "" && openedPlanId === selectedPlanId
    property bool showDetails: false
    property string activeSection: "Fixed"
    signal monthRequested()
    signal planNavigation()
    signal sectionFocused(real position)
    signal editRequested(string kind, string record, string preset)
    signal mutationRequested(string name, var data)
    signal operationRequested(var operation)

    spacing: 14

    onSelectedPlanIdChanged: {
        if (openedPlanId && openedPlanId !== selectedPlanId)
            closePlan()
    }
    onVisibleChanged: {
        if (!visible && openedPlanId)
            closePlan()
    }

    function openPlan(planId) {
        workspace.selectPlan(planId)
        if (selectedPlanId !== planId)
            return
        activeSection = "Fixed"
        showDetails = false
        openedPlanId = planId
        planNavigation()
        backButton.forceActiveFocus()
    }

    function closePlan() {
        openedPlanId = ""
        planNavigation()
        if (visible)
            createPlanButton.forceActiveFocus()
    }

    function selectRelative(step) {
        const sections = (model.planGroups || []).filter(section => section.kind !== "Savings" || section.rows.length)
        const position = sections.findIndex(section => section.kind === activeSection)
        const next = sections[position + step]
        if (next) {
            activeSection = next.kind
            const panel = sectionsRepeater.itemAt(position + step)
            if (panel) {
                panel.forceActiveFocus()
                sectionFocused(panel.mapToItem(view.parent, 0, 0).y)
            }
        }
    }

    function statusLabel(record) {
        if (record.over)
            return qsTr("! paid, %1 over").arg(record.over)
        switch (record.status) {
        case "Paid": return qsTr("✓ paid")
        case "Pending": return qsTr("○ pending")
        case "Partially paid": return qsTr("◐ partial")
        case "Overdue": return qsTr("! overdue")
        default: return qsTr("– cancelled")
        }
    }

    function dateLabel(date) {
        return date ? new Date(date + "T12:00:00").toLocaleDateString(Qt.locale(translator.language), "dd MMM") : "—"
    }

    component Mono: Label {
        font.family: view.colors.family
        font.pixelSize: 14
        color: view.colors.ink
        textFormat: Text.PlainText
    }

    component PlanButton: LedgerButton {
        colors: view.colors
        implicitHeight: view.narrow ? 44 : 34
    }
    component Frame: LedgerFrame {
        colors: view.colors
    }

    GridLayout {
        visible: !view.detailsOpen
        Layout.fillWidth: true
        columns: 1
        rowSpacing: 9
        columnSpacing: 12
        GridLayout {
            Layout.fillWidth: true
            columns: view.narrow ? 3 : 7
            columnSpacing: 8
            rowSpacing: 8
            PlanButton {
                text: view.rightToLeft ? "›" : "‹"
                Accessible.name: qsTr("Previous month")
                onClicked: workspace.shiftMonth(-1)
            }
            ToolButton {
                id: chooseMonth
                objectName: "planningMonth"
                text: view.model.monthLabel || workspace.month
                Accessible.name: qsTr("Choose month")
                Layout.fillWidth: view.narrow
                onClicked: view.monthRequested()
                contentItem: Mono {
                    text: chooseMonth.text
                    font.pixelSize: view.wide ? 25 : 20
                    font.weight: Font.DemiBold
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    color: view.colors.canvas
                    border.color: chooseMonth.activeFocus || chooseMonth.hovered ? view.colors.edge : "transparent"
                }
            }
            PlanButton {
                text: view.rightToLeft ? "‹" : "›"
                Accessible.name: qsTr("Next month")
                onClicked: workspace.shiftMonth(1)
            }
            Item { visible: !view.narrow; Layout.fillWidth: true }
            Mono {
                visible: view.wide
                text: (view.model.demo ? qsTr("demo data") + "  |  " : "") + (view.model.currency || "")
                color: view.colors.muted
            }
            PlanButton {
                id: createPlanButton
                objectName: "addMonthlyPlan"
                Layout.columnSpan: view.narrow ? 2 : 1
                enabled: workspace.ready
                emphasized: true
                text: qsTr("Create monthly plan")
                onClicked: view.editRequested("newPlan", "", "")
            }
            PlanButton {
                id: alerts
                text: qsTr("Alerts (%1)").arg((view.model.notifications?.rows || []).length)
                onClicked: view.editRequested("notifications", "", "")
            }
        }
    }

    GridLayout {
        visible: !view.detailsOpen && view.cards.length > 0
        Layout.fillWidth: true
        columns: view.width >= 900 ? 3 : view.width >= 480 ? 2 : 1
        columnSpacing: 10
        rowSpacing: 8

        Repeater {
            model: view.cards
            delegate: Button {
                id: planCard
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                objectName: "planCard_" + modelData.id
                padding: 12
                text: modelData.name
                onClicked: view.openPlan(modelData.id)

                background: Frame {
                    emphasized: planCard.activeFocus
                    color: planCard.hovered ? view.colors.hover : view.colors.canvas
                }
                contentItem: ColumnLayout {
                    spacing: 5
                    RowLayout {
                        Layout.fillWidth: true
                        Mono {
                            Layout.fillWidth: true
                            text: planCard.modelData.name
                            font.bold: true
                            elide: Text.ElideRight
                            ToolTip.visible: truncated && planCard.hovered
                            ToolTip.text: text
                        }
                        Mono {
                            text: planCard.modelData.status === "Draft" ? qsTr("○ draft") : qsTr("✓ finalized")
                            color: planCard.modelData.status === "Draft" ? view.colors.caution : view.colors.positive
                            font.pixelSize: 12
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Repeater {
                            model: [
                                { label: qsTr("Expenses"), value: planCard.modelData.planned, tone: view.colors.ink },
                                { label: qsTr("projected balance"), value: planCard.modelData.balance,
                                  tone: planCard.modelData.negative ? view.colors.negative : view.colors.positive }
                            ]
                            delegate: ColumnLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.minimumWidth: 0
                                spacing: 2
                                Mono {
                                    Layout.fillWidth: true
                                    text: modelData.label
                                    elide: Text.ElideRight
                                    color: view.colors.muted
                                    font.pixelSize: 11
                                }
                                Mono {
                                    Layout.fillWidth: true
                                    text: modelData.value
                                    color: modelData.tone
                                    font.pixelSize: 13
                                    minimumPixelSize: 10
                                    fontSizeMode: Text.HorizontalFit
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    ColumnLayout {
        visible: view.detailsOpen
        Layout.fillWidth: true
        spacing: 8
        PlanButton {
            id: backButton
            objectName: "backToPlanCards"
            text: qsTr("Back to plans")
            onClicked: view.closePlan()
        }
        Mono {
            objectName: "planDetailsHeading"
            Layout.fillWidth: true
            text: view.cards.find(card => card.id === view.openedPlanId)?.name || ""
            elide: Text.ElideRight
            font.pixelSize: 25
            font.bold: true
            Accessible.role: Accessible.Heading
        }
        Mono {
            Layout.fillWidth: true
            text: view.model.monthLabel || ""
            color: view.colors.muted
        }
    }

    Flow {
        visible: view.detailsOpen
        Layout.fillWidth: true
        spacing: 8
        PlanButton {
            enabled: !!view.model.canEdit
            objectName: "addPlanIncome"
            text: qsTr("Add income")
            onClicked: view.editRequested("planIncome", "", "")
        }
        PlanButton {
            visible: !!view.model.hasPlan
            enabled: !!view.model.canEdit
            objectName: "addPlanExpense"
            text: qsTr("+ Add expense")
            onClicked: view.editRequested("item", "", "Fixed")
        }
        PlanButton {
            visible: !!view.model.hasPlan
            text: view.model.canEdit ? qsTr("Finalize plan") : qsTr("Revise plan")
            onClicked: view.mutationRequested("planStatus", { month: workspace.month, planId: view.selectedPlanId, status: view.model.canEdit ? "Finalized" : "Draft" })
        }
        PlanButton {
            id: optionsButton
            objectName: "monthlyPlanOptions"
            visible: !!view.model.hasPlan
            text: "⋯"
            Accessible.name: qsTr("Plan options")
            ToolTip.visible: hovered && !optionsMenu.opened
            ToolTip.text: qsTr("Plan options")
            onClicked: optionsMenu.open()
            Menu {
                id: optionsMenu
                objectName: "monthlyPlanMenu"
                x: optionsButton.mirrored ? optionsButton.width - width : 0
                y: optionsButton.height
                implicitWidth: 216
                margins: 4
                padding: 4
                background: LedgerFrame { colors: view.colors }
                MenuItem {
                    objectName: "editMonthlyPlan"
                    text: qsTr("Edit plan")
                    implicitHeight: 32
                    enabled: !!view.model.canEdit
                    Accessible.description: enabled ? "" : qsTr("Revise this plan to make changes.")
                    onTriggered: view.editRequested("funds", "", "")
                }
                MenuItem {
                    objectName: "deleteMonthlyPlan"
                    text: qsTr("Delete plan")
                    implicitHeight: 32
                    enabled: !!view.model.canEdit && !view.model.planInUse
                    Accessible.description: enabled ? "" : view.model.canEdit
                        ? qsTr("Unlink recorded payments and contributions first.")
                        : qsTr("Revise this plan to make changes.")
                    onTriggered: view.operationRequested({ name: "deletePlan", planId: view.selectedPlanId })
                }
                MenuItem {
                    text: qsTr("Generate recurring")
                    implicitHeight: 32
                    enabled: !!view.model.canEdit
                    onTriggered: view.mutationRequested("planGenerate", { month: workspace.month, planId: view.selectedPlanId })
                }
                MenuItem {
                    text: view.showDetails ? qsTr("Hide plan details") : qsTr("Show plan details")
                    implicitHeight: 32
                    onTriggered: view.showDetails = !view.showDetails
                }
            }
        }
    }
    Mono {
        visible: !view.model.hasPlan && workspace.ready
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: qsTr("Start a plan for this month to track income and upcoming expenses.")
        color: view.colors.muted
    }

    GridLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        columns: view.width >= 920 ? 4 : 2
        rowSpacing: 17
        columnSpacing: 12
        visible: view.detailsOpen

        Repeater {
            model: [
                { title: qsTr("expected income"), value: view.summary.income, detail: qsTr("+ %1 opening = %2").arg(view.summary.opening || "0").arg(view.summary.available || "0"), tone: view.colors.ink },
                { title: qsTr("planned expenses"), value: view.summary.planned, detail: qsTr("%1 paid so far").arg(view.summary.paid || "0"), tone: view.colors.ink },
                { title: qsTr("still to pay"), value: view.summary.due, detail: qsTr("on active plan items"), tone: view.colors.caution },
                { title: qsTr("projected balance"), value: view.summary.projected, detail: qsTr("plan said %1").arg(view.summary.original || "0"), tone: view.summary.negative ? view.colors.negative : view.colors.positive }
            ]
            delegate: Frame {
                id: metric
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                Layout.preferredHeight: 85
                legend: modelData.title
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 3
                    Mono {
                        Layout.fillWidth: true
                        text: metric.modelData.value || "—"
                        color: metric.modelData.tone
                        font.pixelSize: 27
                        minimumPixelSize: 14
                        fontSizeMode: Text.HorizontalFit
                        font.weight: Font.Bold
                    }
                    Mono {
                        Layout.fillWidth: true
                        text: metric.modelData.detail
                        color: view.colors.muted
                        elide: Text.ElideRight
                        font.pixelSize: 12
                        ToolTip.visible: truncated && detailHover.hovered
                        ToolTip.text: text
                        HoverHandler { id: detailHover }
                    }
                }
            }
        }
    }

    FinanceTable {
        visible: view.detailsOpen && (group.rows || []).length > 0
        Layout.fillWidth: true
        group: view.model.planIncome || ({})
        colors: view.colors
        onOperated: operation => view.operationRequested(operation)
    }

    Repeater {
        id: sectionsRepeater
        model: view.detailsOpen
            ? (view.model.planGroups || []).filter(section => section.kind !== "Savings" || section.rows.length)
            : []
        delegate: Frame {
            id: section
            required property var modelData
            Layout.fillWidth: true
            Layout.topMargin: 2
            implicitHeight: Math.max(115, rows.implicitHeight + 31)
            emphasized: view.activeSection === modelData.kind
            legend: (modelData.kind === "Fixed" ? qsTr("fixed") : modelData.kind === "Variable" ? qsTr("variable")
                     : modelData.kind === "One-time" ? qsTr("one-time") : qsTr("savings")) + " " + modelData.total
            onActiveFocusChanged: if (activeFocus) view.activeSection = modelData.kind

            ColumnLayout {
                id: rows
                anchors.fill: parent
                anchors.margins: 13
                anchors.topMargin: 19
                spacing: 2

                RowLayout {
                    visible: !view.narrow
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: [
                            { label: qsTr("expense"), weight: 2.2 }, { label: qsTr("due"), weight: 1 },
                            { label: qsTr("expected"), weight: 1.2 }, { label: qsTr("actual"), weight: 1.2 },
                            { label: qsTr("status"), weight: 1.6 }
                        ]
                        delegate: Mono {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: modelData.weight
                            Layout.minimumWidth: 0
                            color: view.colors.muted
                            text: modelData.label
                            elide: Text.ElideRight
                        }
                    }
                    Item { Layout.preferredWidth: 29 }
                }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: view.colors.edge }

                Mono {
                    visible: section.modelData.rows.length === 0
                    Layout.fillWidth: true
                    topPadding: 7
                    text: qsTr("No expenses here.")
                    color: view.colors.muted
                }
                Repeater {
                    model: section.modelData.rows
                    delegate: GridLayout {
                        id: expense
                        columns: view.narrow ? 2 : 6
                        required property var modelData
                        Layout.fillWidth: true
                        columnSpacing: 8
                        rowSpacing: 4

                        Mono {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 2.2
                            Layout.minimumWidth: 0
                            text: expense.modelData.name
                            wrapMode: view.narrow ? Text.Wrap : Text.NoWrap
                            elide: Text.ElideRight
                            ToolTip.visible: rowHover.hovered
                            ToolTip.text: expense.modelData.name + " · " + expense.modelData.detail
                            HoverHandler { id: rowHover }
                        }
                        Mono {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.minimumWidth: 0
                            text: view.dateLabel(expense.modelData.due)
                            elide: Text.ElideRight
                        }
                        Mono { visible: view.narrow; text: qsTr("expected"); color: view.colors.muted }
                        Mono { visible: view.narrow; text: qsTr("actual"); color: view.colors.muted }
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1.2
                            Layout.minimumWidth: 0
                            implicitHeight: view.narrow ? 44 : 30
                            TextField {
                                id: expected
                                objectName: "planExpectedField"
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(parent.width, 126)
                                height: view.narrow ? 44 : 26
                                inputMethodHints: Qt.ImhFormattedNumbersOnly
                                text: activeFocus && !readOnly ? expense.modelData.inline || expense.modelData.expected : expense.modelData.expected
                                readOnly: !expense.modelData.inline
                                font.family: view.colors.family
                                font.pixelSize: 14
                                color: view.colors.ink
                                horizontalAlignment: Text.AlignRight
                                leftPadding: 4
                                rightPadding: 4
                                topPadding: 2
                                bottomPadding: 2
                                selectByMouse: true
                                Accessible.name: qsTr("Expected amount for %1").arg(expense.modelData.name)
                                background: Rectangle {
                                    color: view.colors.canvas
                                    border.color: expected.activeFocus ? view.colors.accent : view.colors.edge
                                    border.width: 1
                                }
                                property string pending: ""
                                onTextEdited: pending = text
                                onEditingFinished: {
                                    const value = pending
                                    pending = ""
                                    if (!readOnly && value.length > 0 && value !== expense.modelData.inline)
                                        view.mutationRequested("planInline", { month: workspace.month, planId: expense.modelData.planId, id: expense.modelData.id, expected: value })
                                }
                                onActiveFocusChanged: if (activeFocus) view.activeSection = section.modelData.kind
                            }
                        }
                        Mono {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1.2
                            Layout.minimumWidth: 0
                            font.pixelSize: 14
                            minimumPixelSize: 11
                            fontSizeMode: Text.HorizontalFit
                            horizontalAlignment: Text.AlignRight
                            text: expense.modelData.actual
                        }
                        Mono {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1.6
                            Layout.minimumWidth: 0
                            text: view.statusLabel(expense.modelData)
                            color: expense.modelData.over || expense.modelData.status === "Overdue" ? view.colors.negative
                                 : expense.modelData.status === "Paid" ? view.colors.positive
                                 : expense.modelData.status === "Cancelled" ? view.colors.muted : view.colors.caution
                            elide: Text.ElideRight
                            ToolTip.visible: statusHover.hovered
                            ToolTip.text: text + " · " + qsTr("%1 remaining").arg(expense.modelData.remaining)
                            HoverHandler { id: statusHover }
                        }
                        ToolButton {
                            id: rowActions
                            readonly property var actions: view.model.canEdit
                                ? [{ label: qsTr("Edit"), name: "item", id: expense.modelData.id, value: section.modelData.kind },
                                   { label: qsTr("Delete"), name: "deleteCommitment", id: expense.modelData.id,
                                     value: expense.modelData.name, planId: expense.modelData.planId, disabledReason: expense.modelData.inUse
                                         ? qsTr("Unlink recorded payments and contributions first.") : "" }].concat(expense.modelData.actions)
                                : expense.modelData.actions
                            objectName: "rowOptions_" + expense.modelData.id
                            Layout.preferredWidth: view.narrow ? 44 : 29
                            Layout.preferredHeight: view.narrow ? 44 : 28
                            text: "⋯"
                            visible: actions.length > 0
                            Accessible.name: qsTr("Actions for %1").arg(expense.modelData.name)
                            onClicked: {
                                view.activeSection = section.modelData.kind
                                menu.open()
                            }
                            Menu {
                                id: menu
                                objectName: "rowMenu_" + expense.modelData.id
                                x: rowActions.mirrored ? 0 : rowActions.width - width
                                y: rowActions.height
                                implicitWidth: 216
                                margins: 4
                                padding: 4
                                background: LedgerFrame { colors: view.colors }
                                Instantiator {
                                    model: rowActions.actions
                                    delegate: MenuItem {
                                        required property var modelData
                                        objectName: "menuAction_" + modelData.name
                                        text: modelData.label
                                        enabled: !modelData.disabledReason
                                        Accessible.description: modelData.disabledReason || ""
                                        implicitHeight: 32
                                        font.family: view.colors.family
                                        onTriggered: view.operationRequested(modelData)
                                    }
                                    onObjectAdded: (index, item) => menu.insertItem(index, item)
                                    onObjectRemoved: (index, item) => menu.removeItem(item)
                                }
                            }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }
        }
    }

    Mono {
        visible: view.detailsOpen
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        font.pixelSize: 13
        color: view.colors.muted
        text: view.cards.length > 1
            ? qsTr("Plan balance = %1 assigned funds − %2 paid − %3 to pay.")
                .arg(view.summary.forecastFunds || "0").arg(view.summary.paid || "0").arg(view.summary.due || "0")
            : qsTr("Unplanned this month: %1. Projected = %2 current + %3 income due − %4 to pay.")
                .arg(view.summary.unplanned || "0").arg(view.summary.current || "0")
                .arg(view.summary.pendingIncome || "0").arg(view.summary.due || "0")
    }

    FinanceCards {
        visible: view.detailsOpen && view.showDetails
        Layout.fillWidth: true
        metrics: view.model.comparisons || []
        colors: view.colors
    }
    FinanceTable {
        visible: view.detailsOpen && view.showDetails
        Layout.fillWidth: true
        group: view.model.planUpcoming || ({})
        colors: view.colors
        onOperated: operation => view.operationRequested(operation)
    }
}
