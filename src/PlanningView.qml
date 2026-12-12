import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ColumnLayout {
    id: view
    objectName: "planningScreen"
    required property var model
    required property color canvas
    required property color ink
    required property color muted
    required property color edge
    required property color accent
    required property color positive
    required property color caution
    required property color negative
    required property bool rightToLeft
    readonly property var summary: model.planPresentation || ({})
    readonly property bool wide: width >= 790
    readonly property bool singleLineHeader: width >= 1140
    property bool showDetails: false
    property string activeSection: "Fixed"
    signal monthRequested()
    signal sectionFocused(real position)
    signal editRequested(string kind, string record, string preset)
    signal mutationRequested(string name, var data)
    signal operationRequested(var operation)

    spacing: 14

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
        font.family: "monospace"
        font.pixelSize: 14
        color: view.ink
        textFormat: Text.PlainText
    }

    component PlanButton: Button {
        id: control
        implicitHeight: 34
        leftPadding: 9
        rightPadding: 9
        topPadding: 3
        bottomPadding: 3
        contentItem: Mono {
            text: control.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: control.enabled ? view.ink : view.muted
        }
        background: Rectangle {
            border.width: 2
            border.color: control.activeFocus || control.hovered ? view.accent : view.edge
            color: control.down ? Qt.tint(view.canvas, Qt.alpha(view.accent, 0.18)) : view.canvas
        }
    }

    component Frame: Rectangle {
        id: frame
        property string legend: ""
        property bool active: false
        color: view.canvas
        border.color: active ? view.accent : view.edge
        border.width: 2
        Mono {
            x: view.rightToLeft ? frame.width - width - 12 : 12
            y: -height / 2
            text: frame.legend
            visible: text.length > 0
            leftPadding: 6; rightPadding: 6
            color: view.accent
            font.weight: Font.DemiBold
            background: Rectangle { color: view.canvas }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: view.singleLineHeader ? 2 : 1
        rowSpacing: 9
        columnSpacing: 12
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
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
                onClicked: view.monthRequested()
                contentItem: Mono {
                    text: chooseMonth.text
                    font.pixelSize: view.wide ? 25 : 20
                    font.weight: Font.DemiBold
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    color: view.canvas
                    border.color: chooseMonth.activeFocus || chooseMonth.hovered ? view.edge : "transparent"
                }
            }
            PlanButton {
                text: view.rightToLeft ? "‹" : "›"
                Accessible.name: qsTr("Next month")
                onClicked: workspace.shiftMonth(1)
            }
            Mono {
                visible: !!view.model.hasPlan
                text: view.model.canEdit ? qsTr("○ draft") : qsTr("✓ finalized")
                color: view.model.canEdit ? view.caution : view.positive
            }
            Item { Layout.fillWidth: true }
            Mono {
                visible: view.wide
                text: (view.model.demo ? qsTr("demo data") + "  |  " : "") + (view.model.currency || "")
                color: view.muted
            }
            PlanButton {
                id: alerts
                text: qsTr("Alerts (%1)").arg((view.model.notifications?.rows || []).length)
                onClicked: view.editRequested("notifications", "", "")
            }
        }

        RowLayout {
            Layout.fillWidth: !view.singleLineHeader
            Layout.alignment: view.singleLineHeader ? Qt.AlignRight : Qt.AlignLeft
            spacing: 8
            PlanButton {
                visible: !!view.model.hasPlan
                enabled: !!view.model.canEdit
                text: qsTr("+ Add expense")
                onClicked: view.editRequested("item", "", "Fixed")
            }
            PlanButton {
                visible: !view.model.hasPlan && !!view.model.previous
                text: qsTr("Duplicate %1").arg(view.summary.previousMonth || "")
                onClicked: view.mutationRequested("planCreate", { month: workspace.month, copy: true })
            }
            PlanButton {
                visible: !view.model.hasPlan
                enabled: workspace.ready
                text: qsTr("Create monthly plan")
                onClicked: view.mutationRequested("planCreate", { month: workspace.month })
            }
            PlanButton {
                visible: !!view.model.hasPlan
                text: view.model.canEdit ? qsTr("Finalize plan") : qsTr("Revise plan")
                onClicked: view.mutationRequested("planStatus", { month: workspace.month, status: view.model.canEdit ? "Finalized" : "Draft" })
            }
            PlanButton {
                id: optionsButton
                visible: !!view.model.hasPlan
                text: qsTr("Plan options")
                onClicked: optionsMenu.open()
                Menu {
                    id: optionsMenu
                    y: optionsButton.height
                    MenuItem {
                        text: qsTr("Expected funds")
                        enabled: !!view.model.canEdit
                        onTriggered: view.editRequested("funds", "", "")
                    }
                    MenuItem {
                        text: qsTr("Generate recurring")
                        enabled: !!view.model.canEdit
                        onTriggered: view.mutationRequested("planGenerate", { month: workspace.month })
                    }
                    MenuItem {
                        text: view.showDetails ? qsTr("Hide plan details") : qsTr("Show plan details")
                        onTriggered: view.showDetails = !view.showDetails
                    }
                }
            }
            Item { visible: !view.singleLineHeader; Layout.fillWidth: true }
        }
    }

    Mono {
        visible: !view.model.hasPlan && workspace.ready
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: qsTr("Start a plan for this month to track income and upcoming expenses.")
        color: view.muted
    }

    GridLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        columns: view.width >= 920 ? 4 : 2
        rowSpacing: 17
        columnSpacing: 12
        visible: !!view.model.hasPlan

        Repeater {
            model: [
                { title: qsTr("expected income"), value: view.summary.income, detail: qsTr("+ %1 opening = %2").arg(view.summary.opening || "0").arg(view.summary.available || "0"), tone: view.ink },
                { title: qsTr("planned expenses"), value: view.summary.planned, detail: qsTr("%1 paid so far").arg(view.summary.paid || "0"), tone: view.ink },
                { title: qsTr("still to pay"), value: view.summary.due, detail: qsTr("on active plan items"), tone: view.caution },
                { title: qsTr("projected balance"), value: view.summary.projected, detail: qsTr("plan said %1").arg(view.summary.original || "0"), tone: view.summary.negative ? view.negative : view.positive }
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
                        color: view.muted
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

    Repeater {
        id: sectionsRepeater
        model: (view.model.planGroups || []).filter(section => section.kind !== "Savings" || section.rows.length)
        delegate: Frame {
            id: section
            required property var modelData
            Layout.fillWidth: true
            Layout.topMargin: 2
            implicitHeight: Math.max(115, rows.implicitHeight + 31)
            active: view.activeSection === modelData.kind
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
                            color: view.muted
                            text: modelData.label
                            elide: Text.ElideRight
                        }
                    }
                    Item { Layout.preferredWidth: 29 }
                }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: view.edge }

                Mono {
                    visible: section.modelData.rows.length === 0
                    Layout.fillWidth: true
                    topPadding: 7
                    text: qsTr("No expenses here.")
                    color: view.muted
                }
                Repeater {
                    model: section.modelData.rows
                    delegate: RowLayout {
                        id: expense
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 8

                        Mono {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 2.2
                            Layout.minimumWidth: 0
                            text: expense.modelData.name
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
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1.2
                            Layout.minimumWidth: 0
                            implicitHeight: 30
                            TextField {
                                id: expected
                                objectName: "planExpectedField"
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(parent.width, 126)
                                height: 26
                                text: activeFocus && !readOnly ? expense.modelData.inline || expense.modelData.expected : expense.modelData.expected
                                readOnly: !expense.modelData.inline
                                font.family: "monospace"
                                font.pixelSize: 14
                                color: view.ink
                                horizontalAlignment: Text.AlignRight
                                leftPadding: 4
                                rightPadding: 4
                                topPadding: 2
                                bottomPadding: 2
                                selectByMouse: true
                                Accessible.name: qsTr("Expected amount for %1").arg(expense.modelData.name)
                                background: Rectangle {
                                    color: view.canvas
                                    border.color: expected.activeFocus ? view.accent : view.edge
                                    border.width: 1
                                }
                                property string pending: ""
                                onTextEdited: pending = text
                                onEditingFinished: {
                                    const value = pending
                                    pending = ""
                                    if (!readOnly && value.length > 0 && value !== expense.modelData.inline)
                                        view.mutationRequested("planInline", { month: workspace.month, id: expense.modelData.id, expected: value })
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
                            color: expense.modelData.over || expense.modelData.status === "Overdue" ? view.negative
                                 : expense.modelData.status === "Paid" ? view.positive
                                 : expense.modelData.status === "Cancelled" ? view.muted : view.caution
                            elide: Text.ElideRight
                            ToolTip.visible: statusHover.hovered
                            ToolTip.text: text + " · " + qsTr("%1 remaining").arg(expense.modelData.remaining)
                            HoverHandler { id: statusHover }
                        }
                        ToolButton {
                            id: rowActions
                            Layout.preferredWidth: 29
                            Layout.preferredHeight: 28
                            text: "⋯"
                            visible: expense.modelData.actions.length > 0
                            Accessible.name: qsTr("Actions for %1").arg(expense.modelData.name)
                            onClicked: {
                                view.activeSection = section.modelData.kind
                                menu.open()
                            }
                            Menu {
                                id: menu
                                y: rowActions.height
                                Instantiator {
                                    model: expense.modelData.actions
                                    delegate: MenuItem {
                                        required property var modelData
                                        text: modelData.label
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
        visible: !!view.model.hasPlan
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        font.pixelSize: 13
        color: view.muted
        text: qsTr("Unplanned this month: %1. Projected = %2 current + %3 income due − %4 to pay.")
            .arg(view.summary.unplanned || "0").arg(view.summary.current || "0")
            .arg(view.summary.pendingIncome || "0").arg(view.summary.due || "0")
    }

    FinanceCards {
        visible: view.showDetails && !!view.model.hasPlan
        Layout.fillWidth: true
        metrics: view.model.comparisons || []
        surface: view.canvas
        line: view.edge
        muted: view.muted
    }
    FinanceTable {
        visible: view.showDetails && !!view.model.hasPlan
        Layout.fillWidth: true
        group: view.model.planUpcoming || ({})
        surface: view.canvas
        line: view.edge
        muted: view.muted
        onOperated: operation => view.operationRequested(operation)
    }
}
