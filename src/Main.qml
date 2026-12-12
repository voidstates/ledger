import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1280
    height: 825
    minimumWidth: 860
    minimumHeight: 640
    visible: true
    title: "Ledger"
    color: planningPage ? planCanvas : theme.background
    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.background: theme.background
    Material.foreground: theme.foreground
    Material.accent: theme.accent

    readonly property var model: workspace.view
    readonly property color surface: Qt.tint(theme.background, Qt.alpha(theme.foreground, 0.045))
    readonly property color rail: Qt.tint(theme.background, Qt.alpha(theme.foreground, 0.075))
    readonly property color line: Qt.tint(theme.background, Qt.alpha(theme.foreground, 0.21))
    readonly property color muted: Qt.tint(theme.background, Qt.alpha(theme.foreground, 0.77))
    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property var pages: [
        { key: "dashboard", title: qsTr("Dashboard"), mark: "▦", group: qsTr("Overview"), subtitle: qsTr("Balances, spending, and upcoming commitments.") },
        { key: "planning", title: qsTr("Monthly Planning"), mark: "▤", subtitle: qsTr("Forecast commitments and track what remains to be paid.") },
        { key: "transactions", title: qsTr("Transactions"), mark: "↕", subtitle: qsTr("Manage income, expenses, transfers, and refunds.") },
        { key: "accounts", title: qsTr("Accounts & Wallets"), mark: "▣", subtitle: qsTr("Balances, assets, liabilities, and reconciliation.") },
        { key: "recurring", title: qsTr("Recurring Expenses"), mark: "⟳", planTitle: qsTr("Recurring"), group: qsTr("Financial management"), subtitle: qsTr("Schedules that generate upcoming commitments.") },
        { key: "budgets", title: qsTr("Budgets"), mark: "▥", subtitle: qsTr("Set category spending limits and see how much remains.") },
        { key: "goals", title: qsTr("Savings Goals"), mark: "◎", subtitle: qsTr("Track progress and plan savings allocations.") },
        { key: "loans", title: qsTr("Loans & Debts"), mark: "◈", subtitle: qsTr("Track principal, interest, and repayments.") },
        { key: "bills", title: qsTr("Bills & Subscriptions"), mark: "▧", planTitle: qsTr("Bills & subs"), subtitle: qsTr("Review payment schedules, renewals, and trials.") },
        { key: "reports", title: qsTr("Reports & Analytics"), mark: "↗", planTitle: qsTr("Reports"), group: qsTr("Insights"), subtitle: qsTr("Compare financial performance across periods and accounts.") },
        { key: "categories", title: qsTr("Categories & Tags"), mark: "◇", group: qsTr("Preferences"), subtitle: qsTr("Organize income, spending, and transaction tags.") },
        { key: "settings", title: qsTr("Settings"), mark: "⚙", subtitle: qsTr("Local preferences, data import, and backups.") }
    ]
    property int currentPage: 0
    property bool sidebarCollapsed: false
    property bool expandCompactSidebar: false
    readonly property bool compactSidebar: sidebarCollapsed || (width < 960 && !expandCompactSidebar)
    readonly property bool splitDashboard: width >= 1040
    readonly property string page: pages[currentPage].key
    readonly property bool planningPage: page === "planning"
    readonly property color planCanvas: Qt.tint(theme.light ? "#f4f6ff" : "#191b26", Qt.alpha(theme.background, 0.20))
    readonly property color planInk: theme.light ? theme.foreground : Qt.tint("#c5cff8", Qt.alpha(theme.foreground, 0.28))
    readonly property color planEdge: theme.light ? Qt.tint(planCanvas, Qt.alpha(planInk, 0.33)) : "#424a69"
    readonly property color planMuted: Qt.tint(planCanvas, Qt.alpha(planInk, 0.74))
    readonly property color planBlue: theme.light ? "#345cb0" : "#83a9ff"
    property var transactionSelection: ({})
    property string transactionSearch: ""
    property string transactionType: ""
    property string transactionCategory: ""
    property string transactionAccount: ""
    property string transactionFrom: ""
    property string transactionTo: ""
    property string transactionSort: ""
    property int transactionLimit: 100
    property string reportKind: "Cash flow"
    property string reportFrom: ""
    property string reportTo: ""
    property string reportCategory: ""
    property string reportAccount: ""
    property var reportResult: ({})
    property bool reporting: false
    property string feedback: ""
    property var editorData: ({})
    property var fieldValues: ({})
    property bool dirty: false
    property var newAttachments: []
    property var forecastPreview: []
    property bool allowClose: false
    property var pendingAction: null
    property var detailGroup: ({})
    property var detailTitle: ""
    readonly property bool textInputFocused: !!activeFocusItem && activeFocusItem.cursorPosition !== undefined
    readonly property bool inDialog: editDialog.opened || confirm.opened || details.opened || help.opened || planMonthDialog.opened

    function selectPage(i) {
        currentPage = i
        scroller.ScrollBar.vertical.position = 0
        if (page === "reports")
            refreshReport()
    }
    function refreshReport() {
        if (!workspace.ready || reporting)
            return
        reporting = true
        reportResult = workspace.report(reportKind, reportFrom, reportTo, reportCategory, reportAccount)
        reporting = false
    }
    function success(text) {
        feedback = text
        feedbackTimer.restart()
    }
    function execute(name, data, note) {
        const ok = workspace.perform(name, data || {})
        if (ok)
            success(note || qsTr("Saved."))
        return ok
    }
    function confirmAction(title, message, callback) {
        confirm.title = title
        confirm.description = message
        pendingAction = callback
        confirm.open()
    }
    function openEditor(kind, id, preset) {
        if (dirty && editDialog.opened) {
            confirmAction(qsTr("Discard changes?"), qsTr("The unsaved changes will be lost."), () => {
                dirty = false
                openEditor(kind, id, preset)
            })
            return
        }
        const result = workspace.form(kind, id || "", preset || "")
        if (result.redirect) {
            openEditor(result.redirect, "", "")
            return
        }
        if (result.group) {
            detailGroup = result.group
            detailTitle = result.title
            details.open()
            return
        }
        if (!result.fields) {
            success(qsTr("This action is unavailable for the selected record."))
            return
        }
        if (details.opened)
            details.close()
        const values = {}
        result.fields.forEach(field => values[field.key] = field.value)
        fieldValues = values
        editorData = result
        newAttachments = []
        forecastPreview = editorData.action === "planUpdate" ? workspace.previewFunds(fieldValues) : []
        dirty = false
        editDialog.open()
    }
    function setField(key, value) {
        const copy = Object.assign({}, fieldValues)
        copy[key] = value
        fieldValues = copy
        if (editorData.action === "planUpdate")
            forecastPreview = workspace.previewFunds(fieldValues)
        dirty = true
    }
    function isVisible(spec) {
        if (spec.type === "hidden")
            return false
        if (!spec.visibility)
            return true
        const parts = spec.visibility.split(":")
        return parts[1].split("|").includes(fieldValues[parts[0]])
    }
    function saveEditor() {
        const data = {}
        for (const f of editorData.fields) {
            if (isVisible(f) || f.type === "hidden")
                data[f.key] = fieldValues[f.key]
            if (f.required && isVisible(f) && !String(fieldValues[f.key]).trim()) {
                success(qsTr("Complete all required fields."))
                return
            }
        }
        if (editorData.action === "transaction") {
            data.attachments = (data.removeAttachments ? [] : data.originalAttachments || []).concat(newAttachments)
            delete data.originalAttachments
        }
        if (execute(editorData.action, data)) {
            dirty = false
            editDialog.close()
        }
    }
    function cancelEditor() {
        if (dirty) {
            confirmAction(qsTr("Discard changes?"), qsTr("The unsaved changes will be lost."), () => {
                dirty = false
                editDialog.close()
            })
        } else {
            editDialog.close()
        }
    }
    function action(op) {
        const id = op.id || ""
        const value = op.value || ""
        switch (op.name) {
        case "moreTransactions":
            transactionLimit += 100
            return
        case "accountHistory":
            transactionAccount = id
            transactionSearch = ""
            selectPage(2)
            return
        case "tagSearch":
            transactionAccount = ""
            transactionSearch = value
            selectPage(2)
            return
        case "moveItem":
            execute("planMove", { month: workspace.month, id: id, offset: value })
            return
        case "moveCategory":
            execute("categoryMove", { id: id, offset: value })
            return
        case "scheduleLoan":
            execute("scheduleLoan", { id: id }, qsTr("Repayment schedule saved."))
            return
        case "skip":
            confirmAction(qsTr("Skip this occurrence?"), qsTr("Existing plans keep their saved commitments."), () => execute("skip", { id: id, date: value }))
            return
        default:
            openEditor(op.name, id, value)
        }
    }
    function filteredTransactions() {
        const rows = model.transactions?.rows || []
        const descriptors = new Map((model.transactionFilters || []).map(x => [x.id, x]))
        const query = transactionSearch.toLocaleLowerCase().trim()
        const visibleRows = rows.filter(r => {
            const d = descriptors.get(r.id)
            if (!d)
                return false
            return (!query || (r.cells.join(" ").toLocaleLowerCase() + " " + d.description).includes(query))
                && (!transactionType || d.type === transactionType)
                && (!transactionCategory || d.category === transactionCategory)
                && (!transactionAccount || d.account === transactionAccount || d.to === transactionAccount)
                && (!transactionFrom || d.date >= transactionFrom)
                && (!transactionTo || d.date <= transactionTo)
        })
        if (transactionSort === "Oldest")
            visibleRows.reverse()
        if (transactionSort === "Amount")
            visibleRows.sort((a,b) => descriptors.get(b.id).converted - descriptors.get(a.id).converted)
        const ops = visibleRows.length > transactionLimit ? [{ label: qsTr("Show more"), name: "moreTransactions" }] : []
        return Object.assign({}, model.transactions || {}, { rows: visibleRows.slice(0, transactionLimit), ops: ops })
    }
    function groups() {
        switch (page) {
        case "dashboard": return splitDashboard ? (model.dashboardGroups || []).slice(1) : model.dashboardGroups || []
        case "planning": return []
        case "transactions": return [filteredTransactions(), model.history || {}]
        case "reports": return reportResult.group ? [reportResult.group] : []
        default: return model[page] || []
        }
    }
    function stats() {
        switch (page) {
        case "dashboard": return model.dashboard || []
        case "accounts": return model.balances || []
        case "reports": return reportResult.metrics || []
        default: return []
        }
    }
    function selectRecord(key, enabled) {
        const selected = Object.assign({}, transactionSelection)
        if (enabled)
            selected[key] = true
        else
            delete selected[key]
        transactionSelection = selected
    }

    onClosing: close => {
        if (dirty && !allowClose) {
            close.accepted = false
            confirmAction(qsTr("Discard changes and close?"), qsTr("The unsaved changes will be lost."), () => {
                allowClose = true
                win.close()
            })
        }
    }
    Connections {
        target: workspace
        function onChanged() {
            if (win.page === "reports")
                win.refreshReport()
        }
        function onFileCompleted(message) { win.success(message) }
        function onAttachmentChosen(attachment) {
            if (!editDialog.opened || win.editorData.action !== "transaction")
                return
            const existing = win.fieldValues.removeAttachments ? 0 : (win.fieldValues.originalAttachments || []).length
            if (existing + win.newAttachments.length >= 5) {
                win.success(qsTr("A transaction can have up to five attachments."))
                return
            }
            win.newAttachments = win.newAttachments.concat([attachment])
            win.dirty = true
        }
    }
    Timer { id: feedbackTimer; interval: 4200; onTriggered: win.feedback = "" }
    Shortcut { sequence: "Ctrl+N"; enabled: !win.inDialog; onActivated: win.openEditor("transaction", "", "") }
    Shortcut { sequence: "Ctrl+I"; enabled: !win.inDialog && win.page === "planning" && !!win.model.canEdit; onActivated: win.openEditor("item", "", "Fixed") }
    Shortcut { sequence: "["; enabled: win.planningPage && !win.inDialog && !win.textInputFocused; onActivated: workspace.shiftMonth(-1) }
    Shortcut { sequence: "]"; enabled: win.planningPage && !win.inDialog && !win.textInputFocused; onActivated: workspace.shiftMonth(1) }
    Shortcut { sequence: "J"; enabled: win.planningPage && !win.inDialog && !win.textInputFocused; onActivated: planner.selectRelative(1) }
    Shortcut { sequence: "K"; enabled: win.planningPage && !win.inDialog && !win.textInputFocused; onActivated: planner.selectRelative(-1) }
    Shortcut { sequence: "Ctrl+B"; enabled: !win.inDialog; onActivated: win.selectPage(5) }
    Shortcut { sequence: "Ctrl+P"; enabled: !win.inDialog; onActivated: win.selectPage(1) }
    Shortcut { sequence: "Ctrl+S"; enabled: editDialog.opened && !confirm.opened; onActivated: win.saveEditor() }
    Shortcut {
        sequence: "Ctrl+Z"
        enabled: !win.inDialog && workspace.canUndo && !win.textInputFocused
        onActivated: if (workspace.undo()) win.success(qsTr("Change undone."))
    }
    Shortcut {
        sequence: "Ctrl+Shift+Z"
        enabled: !win.inDialog && workspace.canRedo && !win.textInputFocused
        onActivated: if (workspace.redo()) win.success(qsTr("Change redone."))
    }
    Shortcut { sequence: "Ctrl+Q"; onActivated: win.close() }
    Shortcut { sequence: "Ctrl+W"; onActivated: win.close() }
    Shortcut { sequence: "F1"; enabled: !editDialog.opened && !confirm.opened; onActivated: help.opened ? help.close() : help.open() }

    component PlainLabel: Label {
        textFormat: Text.PlainText
        color: theme.foreground
    }
    component ActionButton: Button {
        Material.roundedScale: theme.radius
    }
    component PrimaryButton: ActionButton {
        id: control
        contentItem: PlainLabel {
            text: control.text
            font: control.font
            color: control.enabled ? theme.accentForeground : win.muted
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            implicitHeight: 36
            radius: theme.radius
            color: control.enabled ? (control.down || control.activeFocus ? Qt.tint(theme.accent, Qt.alpha(theme.background, 0.22)) : theme.accent) : win.line
        }
    }
    component Surface: Rectangle {
        color: win.surface
        border.color: win.line
        radius: theme.radius
    }
    component WindowDialog: Dialog {
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 18
        Material.roundedScale: theme.radius
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.54) }
        background: Rectangle {
            color: theme.background
            border.color: win.line
            radius: theme.radius
        }
    }
    component FilterSelect: ComboBox {
        textRole: "label"
        valueRole: "value"
        Material.roundedScale: theme.radius
        Layout.preferredWidth: 150
    }

    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            anchors.fill: parent
            spacing: 0

            Rectangle {
                Layout.preferredWidth: win.compactSidebar ? 64 : win.planningPage ? 218 : 231
                Layout.leftMargin: win.planningPage ? 12 : 0
                Layout.rightMargin: win.planningPage ? 12 : 0
                Layout.topMargin: win.planningPage ? 19 : 0
                Layout.bottomMargin: win.planningPage ? 18 : 0
                Layout.fillHeight: true
                color: win.planningPage ? win.planCanvas : win.rail
                border.width: win.planningPage ? 2 : 0
                border.color: win.planEdge
                PlainLabel {
                    visible: win.planningPage && !win.compactSidebar
                    x: win.rightToLeft ? parent.width - width - 10 : 10
                    y: -height / 2
                    text: "ledger"
                    leftPadding: 6
                    rightPadding: 6
                    color: win.planBlue
                    font.family: "monospace"
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    background: Rectangle { color: win.planCanvas }
                }
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 11
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52
                        visible: !win.planningPage
                        Rectangle {
                            Layout.preferredWidth: 40
                            Layout.preferredHeight: 40
                            color: theme.accent
                            radius: Math.min(8, theme.radius)
                            PlainLabel {
                                anchors.centerIn: parent
                                text: "▥"
                                color: theme.accentForeground
                                font.pixelSize: 23
                            }
                        }
                        ColumnLayout {
                            visible: !win.compactSidebar
                            spacing: 0
                            PlainLabel { text: "Ledger"; font.pixelSize: 24; font.weight: Font.DemiBold }
                            PlainLabel { text: qsTr("Personal finance"); color: win.muted; font.pixelSize: 12 }
                        }
                        Item { Layout.fillWidth: true }
                    }
                    ScrollView {
                        id: navigation
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: availableWidth
                        clip: true
                        ColumnLayout {
                            width: navigation.availableWidth
                            spacing: 3
                            Repeater {
                                model: win.pages
                                delegate: ColumnLayout {
                                    id: navEntry
                                    required property int index
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 2
                                    PlainLabel {
                                        visible: !!navEntry.modelData.group && !win.compactSidebar && !win.planningPage
                                        topPadding: navEntry.index === 0 ? 5 : 12
                                        bottomPadding: 4
                                        leftPadding: 7
                                        text: navEntry.modelData.group || ""
                                        color: win.muted
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }
                                    ItemDelegate {
                                        id: navButton
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: win.planningPage ? 33 : 36
                                        highlighted: win.currentPage === navEntry.index
                                        Accessible.name: navEntry.modelData.title
                                        ToolTip.visible: win.compactSidebar && hovered
                                        ToolTip.text: navEntry.modelData.title
                                        Material.roundedScale: theme.radius
                                        onClicked: win.selectPage(navEntry.index)
                                        background: Rectangle {
                                            radius: win.planningPage ? 0 : theme.radius
                                            color: navButton.highlighted ? (win.planningPage ? win.planBlue : theme.accent)
                                                   : navButton.hovered || navButton.activeFocus ? win.line : "transparent"
                                        }
                                        contentItem: RowLayout {
                                            spacing: 8
                                            PlainLabel {
                                                visible: !win.planningPage || win.compactSidebar
                                                Layout.preferredWidth: 19
                                                horizontalAlignment: Text.AlignHCenter
                                                text: navEntry.modelData.mark
                                                font.pixelSize: 17
                                                color: win.planningPage ? (navButton.highlighted ? win.planCanvas : win.planInk) : (navButton.highlighted ? theme.accentForeground : win.muted)
                                            }
                                            PlainLabel {
                                                visible: !win.compactSidebar
                                                Layout.fillWidth: true
                                                text: win.planningPage ? (navEntry.modelData.planTitle || navEntry.modelData.title) : navEntry.modelData.title
                                                elide: Text.ElideRight
                                                color: win.planningPage ? (navButton.highlighted ? (theme.light ? "white" : win.planCanvas) : win.planInk)
                                                       : (navButton.highlighted ? theme.accentForeground : theme.foreground)
                                                font.family: win.planningPage ? "monospace" : Qt.application.font.family
                                                font.pixelSize: win.planningPage ? 14 : navButton.font.pixelSize
                                                fontSizeMode: win.planningPage ? Text.HorizontalFit : Text.FixedSize
                                                minimumPixelSize: 11
                                                ToolTip.visible: truncated && navButton.hovered
                                                ToolTip.text: text
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    PlainLabel {
                        visible: win.planningPage && !win.compactSidebar
                        Layout.fillWidth: true
                        leftPadding: 6
                        bottomPadding: 4
                        color: win.planMuted
                        font.family: "monospace"
                        font.pixelSize: 12
                        text: qsTr("Ctrl+N  new transaction\nJ / K   move between sections\n[ / ]   change month")
                        wrapMode: Text.WordWrap
                    }
                    ActionButton {
                        Layout.fillWidth: true
                        text: win.compactSidebar ? "☰" : qsTr("Collapse sidebar")
                        Accessible.name: qsTr("Toggle sidebar")
                        onClicked: {
                            if (win.width < 960) {
                                win.expandCompactSidebar = win.compactSidebar
                                win.sidebarCollapsed = false
                            } else {
                                win.sidebarCollapsed = !win.compactSidebar
                            }
                        }
                    }
                }
            }
            Rectangle { visible: !win.planningPage; Layout.fillHeight: true; Layout.preferredWidth: 1; color: win.line }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 18
                Layout.leftMargin: win.planningPage ? 0 : 18
                LayoutMirroring.enabled: win.rightToLeft
                LayoutMirroring.childrenInherit: true
                spacing: 11

                RowLayout {
                    visible: !win.planningPage
                    Layout.fillWidth: true
                    PlainLabel {
                        Layout.fillWidth: true
                        text: win.model.name || qsTr("Local workspace")
                        color: win.muted
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }
                    ActionButton {
                        text: qsTr("Undo")
                        enabled: workspace.canUndo
                        onClicked: if (workspace.undo()) win.success(qsTr("Change undone."))
                    }
                    ActionButton {
                        text: qsTr("Redo")
                        enabled: workspace.canRedo
                        onClicked: if (workspace.redo()) win.success(qsTr("Change redone."))
                    }
                    ActionButton {
                        text: qsTr("Notifications")
                        onClicked: win.openEditor("notifications", "", "")
                    }
                    ActionButton { text: qsTr("Shortcuts"); onClicked: help.open() }
                    PrimaryButton {
                        text: qsTr("Add transaction")
                        enabled: workspace.ready
                        onClicked: win.openEditor("transaction", "", "")
                    }
                }

                Rectangle { visible: !win.planningPage; Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.line }

                RowLayout {
                    visible: !win.planningPage
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        PlainLabel {
                            objectName: "pageHeading"
                            Layout.fillWidth: true
                            text: win.pages[win.currentPage].title
                            font.pixelSize: 31
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        PlainLabel {
                            Layout.fillWidth: true
                            text: win.pages[win.currentPage].subtitle
                            wrapMode: Text.WordWrap
                            color: win.muted
                        }
                    }
                    RowLayout {
                        visible: ["dashboard","planning","budgets","reports"].includes(win.page)
                        ActionButton {
                            text: win.rightToLeft ? "›" : "‹"
                            Accessible.name: qsTr("Previous month")
                            onClicked: workspace.shiftMonth(-1)
                        }
                        TextField {
                            id: monthField
                            objectName: "financeMonth"
                            Layout.preferredWidth: 98
                            text: workspace.month
                            placeholderText: qsTr("Month")
                            Accessible.name: qsTr("Financial month")
                            Material.roundedScale: theme.radius
                            onAccepted: {
                                workspace.selectMonth(text)
                                text = workspace.month
                            }
                            Connections {
                                target: workspace
                                function onChanged() { if (!monthField.activeFocus) monthField.text = workspace.month }
                            }
                        }
                        ActionButton {
                            text: win.rightToLeft ? "‹" : "›"
                            Accessible.name: qsTr("Next month")
                            onClicked: workspace.shiftMonth(1)
                        }
                    }
                }
                PlainLabel {
                    Layout.fillWidth: true
                    visible: !!workspace.error || !!win.feedback
                    text: workspace.error || win.feedback
                    color: workspace.error ? theme.colors.red || theme.foreground : win.muted
                    wrapMode: Text.WordWrap
                    Accessible.role: Accessible.AlertMessage
                }

                ScrollView {
                    id: scroller
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: availableWidth
                    clip: true
                    ScrollBar.vertical.policy: ScrollBar.AsNeeded

                    ColumnLayout {
                        width: scroller.availableWidth
                        spacing: 12

                        Surface {
                            visible: !!win.model.demo && !win.planningPage
                            Layout.fillWidth: true
                            Layout.preferredHeight: 50
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                PlainLabel {
                                    Layout.fillWidth: true
                                    text: qsTr("Sample workspace")
                                    font.weight: Font.DemiBold
                                }
                                ActionButton {
                                    text: qsTr("Clear sample data")
                                    onClicked: win.confirmAction(qsTr("Clear sample data?"), qsTr("This clears all records in the sample workspace."), () => win.execute("clearDemo", {}))
                                }
                            }
                        }
                        RowLayout {
                            visible: win.page === "dashboard" && workspace.ready
                            Layout.fillWidth: true
                            PlainLabel { Layout.fillWidth: true; text: win.model.monthLabel || ""; color: win.muted }
                            ActionButton {
                                visible: !win.model.hasRecords
                                text: qsTr("Load sample data")
                                onClicked: win.execute("loadDemo", {})
                            }
                            ActionButton { text: qsTr("Open monthly plan"); onClicked: win.selectPage(1) }
                        }
                        PlanningView {
                            id: planner
                            visible: win.planningPage
                            Layout.fillWidth: true
                            model: visible ? win.model : ({})
                            canvas: win.planCanvas
                            ink: win.planInk
                            muted: win.planMuted
                            edge: win.planEdge
                            accent: win.planBlue
                            positive: theme.light ? "#386923" : "#a0d174"
                            caution: theme.light ? "#8c581d" : "#e6b36b"
                            negative: theme.light ? "#ab304e" : "#ff7793"
                            rightToLeft: win.rightToLeft
                            onMonthRequested: {
                                planMonthInput.text = workspace.month
                                planMonthDialog.open()
                            }
                            onEditRequested: (kind, record, preset) => win.openEditor(kind, record, preset)
                            onMutationRequested: (name, data) => win.execute(name, data)
                            onOperationRequested: operation => win.action(operation)
                            onSectionFocused: position => {
                                const flick = scroller.contentItem
                                if (position < flick.contentY || position + 90 > flick.contentY + flick.height)
                                    flick.contentY = Math.max(0, Math.min(position - 4, flick.contentHeight - flick.height))
                            }
                        }

                        FinanceCards {
                            visible: metrics.length > 0
                            Layout.fillWidth: true
                            metrics: win.stats()
                            surface: win.surface
                            line: win.line
                            muted: win.muted
                        }
                        RowLayout {
                            visible: win.page === "dashboard" || (win.page === "reports" && ["Cash flow","Spending trends","Monthly comparison"].includes(win.reportKind))
                            Layout.fillWidth: true
                            spacing: 10
                            FinanceChart {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 2
                                Layout.fillHeight: win.splitDashboard && win.page === "dashboard"
                                points: win.page === "reports" ? win.reportResult.chart || [] : win.model.chart || []
                                surface: win.surface
                                line: win.line
                                muted: win.muted
                            }
                            FinanceTable {
                                visible: win.page === "dashboard" && win.splitDashboard && (win.model.dashboardGroups || []).length > 0
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.alignment: Qt.AlignTop
                                group: (win.model.dashboardGroups || [])[0] || ({})
                                firstWeight: 1.15
                                surface: win.surface
                                line: win.line
                                muted: win.muted
                                onOperated: operation => win.action(operation)
                            }
                        }

                        GridLayout {
                            visible: win.page === "transactions"
                            Layout.fillWidth: true
                            columns: 4
                            TextField {
                                Layout.fillWidth: true
                                placeholderText: qsTr("Search transactions")
                                text: win.transactionSearch
                                Material.roundedScale: theme.radius
                                onTextEdited: win.transactionSearch = text
                            }
                            FilterSelect {
                                Accessible.name: qsTr("Transaction type")
                                model: [
                                    {value:"",label:qsTr("All types")},{value:"Income",label:qsTr("Income")},{value:"Expense",label:qsTr("Expense")},
                                    {value:"Transfer",label:qsTr("Transfer")},{value:"Refund",label:qsTr("Refund")},{value:"Adjustment",label:qsTr("Adjustment")},
                                    {value:"Repayment",label:qsTr("Repayment")}
                                ]
                                currentIndex: Math.max(0, indexOfValue(win.transactionType))
                                onActivated: win.transactionType = currentValue
                            }
                            FilterSelect {
                                Accessible.name: qsTr("Filter by account")
                                model: [{ value:"",label:qsTr("All accounts") }].concat((win.model.accountChoices || []).slice(1))
                                currentIndex: Math.max(0, indexOfValue(win.transactionAccount))
                                onActivated: win.transactionAccount = currentValue
                            }
                            FilterSelect {
                                Accessible.name: qsTr("Filter by category")
                                model: [{ value:"",label:qsTr("All categories") }].concat((win.model.categoryChoices || []).slice(1))
                                currentIndex: Math.max(0, indexOfValue(win.transactionCategory))
                                onActivated: win.transactionCategory = currentValue
                            }
                            TextField {
                                placeholderText: qsTr("From (YYYY-MM-DD)")
                                text: win.transactionFrom
                                Material.roundedScale: theme.radius
                                onTextEdited: win.transactionFrom = text
                            }
                            TextField {
                                placeholderText: qsTr("To (YYYY-MM-DD)")
                                text: win.transactionTo
                                Material.roundedScale: theme.radius
                                onTextEdited: win.transactionTo = text
                            }
                            FilterSelect {
                                model: [{value:"",label:qsTr("Newest first")},{value:"Oldest",label:qsTr("Oldest first")},{value:"Amount",label:qsTr("Highest amount")}]
                                currentIndex: Math.max(0, indexOfValue(win.transactionSort))
                                onActivated: win.transactionSort = currentValue
                            }
                            ActionButton {
                                text: qsTr("Delete selected")
                                enabled: Object.keys(win.transactionSelection).length > 0
                                onClicked: win.confirmAction(qsTr("Delete selected transactions?"), qsTr("The records will be removed from balances and reports."), () => {
                                    if (win.execute("deleteTransactions", { ids: Object.keys(win.transactionSelection) }))
                                        win.transactionSelection = {}
                                })
                            }
                        }
                        GridLayout {
                            visible: win.page === "reports"
                            Layout.fillWidth: true
                            columns: 3
                            ComboBox {
                                Layout.fillWidth: true
                                Accessible.name: qsTr("Report")
                                model: win.model.reportKinds || []
                                Material.roundedScale: theme.radius
                                currentIndex: Math.max(0, (win.model.reportKinds || []).indexOf(win.reportKind))
                                onActivated: { win.reportKind = currentText; win.refreshReport() }
                            }
                            TextField {
                                Layout.fillWidth: true
                                placeholderText: qsTr("From (YYYY-MM-DD)")
                                text: win.reportFrom
                                Material.roundedScale: theme.radius
                                onTextEdited: win.reportFrom = text
                            }
                            TextField {
                                Layout.fillWidth: true
                                placeholderText: qsTr("To (YYYY-MM-DD)")
                                text: win.reportTo
                                Material.roundedScale: theme.radius
                                onTextEdited: win.reportTo = text
                            }
                            FilterSelect {
                                Layout.fillWidth: true
                                Accessible.name: qsTr("Filter by category")
                                model: [{ value:"",label:qsTr("All categories") }].concat((win.model.categoryChoices || []).slice(1))
                                onActivated: win.reportCategory = currentValue
                            }
                            FilterSelect {
                                Layout.fillWidth: true
                                Accessible.name: qsTr("Filter by account")
                                model: [{ value:"",label:qsTr("All accounts") }].concat((win.model.accountChoices || []).slice(1))
                                onActivated: win.reportAccount = currentValue
                            }
                            RowLayout {
                                ActionButton { text: qsTr("Apply filters"); onClicked: win.refreshReport() }
                                ActionButton {
                                    text: qsTr("Export report CSV")
                                    onClicked: workspace.chooseFile("report", { kind: win.reportKind, from: win.reportFrom, to: win.reportTo, category: win.reportCategory, account: win.reportAccount })
                                }
                            }
                        }

                        Repeater {
                            model: win.groups()
                            delegate: FinanceTable {
                                required property int index
                                required property var modelData
                                Layout.fillWidth: true
                                group: modelData
                                selectRows: win.page === "transactions" && index === 0
                                selected: win.transactionSelection
                                surface: win.surface
                                line: win.line
                                muted: win.muted
                                onOperated: operation => win.action(operation)
                                onToggled: (key, enabled) => win.selectRecord(key, enabled)
                            }
                        }

                        Surface {
                            visible: win.page === "settings"
                            Layout.fillWidth: true
                            implicitHeight: settingsBody.implicitHeight + 26

                            ColumnLayout {
                                id: settingsBody
                                anchors.fill: parent
                                anchors.margins: 13
                                spacing: 8
                                PlainLabel { text: qsTr("Local data"); font.pixelSize: 17; font.weight: Font.DemiBold }
                                PlainLabel {
                                    Layout.fillWidth: true
                                    text: qsTr("This workspace is stored on this computer under your Linux account.")
                                    color: win.muted
                                    wrapMode: Text.WordWrap
                                }
                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    ActionButton { text: qsTr("Edit preferences"); onClicked: win.openEditor("settings", "", "") }
                                    ActionButton { text: qsTr("Export transactions CSV"); onClicked: workspace.chooseFile("csvExport", {}) }
                                    ActionButton { text: qsTr("Import transactions CSV"); onClicked: workspace.chooseFile("csvImport", {}) }
                                    ActionButton { text: qsTr("Export workspace backup"); onClicked: workspace.chooseFile("backup", {}) }
                                    ActionButton {
                                        text: qsTr("Restore workspace backup")
                                        onClicked: win.confirmAction(qsTr("Replace this workspace?"), qsTr("Restoring a backup replaces the current records and settings."), () => workspace.chooseFile("restore", {}))
                                    }
                                    ActionButton { text: qsTr("Reload workspace"); onClicked: workspace.reload() }
                                    ActionButton {
                                        visible: !win.model.hasRecords
                                        text: qsTr("Load sample data")
                                        onClicked: win.execute("loadDemo", {})
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    WindowDialog {
        id: planMonthDialog
        title: qsTr("Choose month")
        width: 340
        standardButtons: Dialog.Ok | Dialog.Cancel
        onOpened: {
            planMonthInput.forceActiveFocus()
            planMonthInput.selectAll()
            standardButton(Dialog.Ok).enabled = Qt.binding(() => planMonthInput.acceptableInput)
        }
        onAccepted: if (planMonthInput.acceptableInput) workspace.selectMonth(planMonthInput.text)
        contentItem: TextField {
            id: planMonthInput
            placeholderText: qsTr("Month (YYYY-MM)")
            validator: RegularExpressionValidator { regularExpression: /^(?!0000)[0-9]{4}-(0[1-9]|1[0-2])$/ }
            Material.roundedScale: theme.radius
            onAccepted: if (acceptableInput) planMonthDialog.accept()
        }
    }

    WindowDialog {
        id: editDialog
        objectName: "financeEditor"
        width: Math.min(650, win.width - 36)
        height: Math.min(695, win.height - 85)
        title: win.editorData.title || ""
        closePolicy: Popup.NoAutoClose
        onOpened: {
            const first = fieldRepeater.itemAt(win.editorData.fields.findIndex(field => win.isVisible(field)))
            if (first)
                first.focusControl()
        }
        contentItem: ColumnLayout {
            spacing: 8
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            PlainLabel {
                Layout.fillWidth: true
                visible: text.length > 0
                text: win.editorData.detail || ""
                wrapMode: Text.WordWrap
                color: win.muted
            }
            FinanceCards {
                visible: win.forecastPreview.length > 0
                Layout.fillWidth: true
                metrics: win.forecastPreview
                surface: win.surface
                line: win.line
                muted: win.muted
            }
            ScrollView {
                id: editorScroll
                Layout.fillHeight: true
                Layout.fillWidth: true
                contentWidth: availableWidth
                clip: true
                GridLayout {
                    width: editorScroll.availableWidth
                    columns: 2
                    columnSpacing: 10
                    rowSpacing: 9
                    Repeater {
                        id: fieldRepeater
                        model: win.editorData.fields || []
                        delegate: ColumnLayout {
                            id: field
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.minimumWidth: 0
                            Layout.columnSpan: modelData.type === "notes" || modelData.type === "check" ? 2 : 1
                            visible: win.isVisible(modelData)
                            spacing: 0
                            function focusControl() {
                                if (fieldInput.visible)
                                    fieldInput.forceActiveFocus()
                                else if (fieldChoice.visible)
                                    fieldChoice.forceActiveFocus()
                            }
                            PlainLabel {
                                visible: field.modelData.type !== "check"
                                Layout.fillWidth: true
                                text: field.modelData.label
                                wrapMode: Text.WordWrap
                                color: win.muted
                                font.pixelSize: 12
                            }
                            TextField {
                                id: fieldInput
                                objectName: "financeField_" + field.modelData.key
                                visible: !["check","selection","notes"].includes(field.modelData.type)
                                Layout.fillWidth: true
                                text: String(win.fieldValues[field.modelData.key] ?? "")
                                Accessible.name: field.modelData.label
                                inputMethodHints: ["amount","number"].includes(field.modelData.type) ? Qt.ImhFormattedNumbersOnly : Qt.ImhNone
                                Material.roundedScale: theme.radius
                                onTextEdited: win.setField(field.modelData.key, text)
                            }
                            ComboBox {
                                id: fieldChoice
                                objectName: "financeChoice_" + field.modelData.key
                                visible: field.modelData.type === "selection"
                                Layout.fillWidth: true
                                Accessible.name: field.modelData.label
                                model: field.modelData.options
                                textRole: "label"
                                valueRole: "value"
                                currentIndex: Math.max(0, field.modelData.options.findIndex(choice => choice.value === String(win.fieldValues[field.modelData.key] ?? "")))
                                Material.roundedScale: theme.radius
                                onActivated: win.setField(field.modelData.key, currentValue)
                            }
                            CheckBox {
                                visible: field.modelData.type === "check"
                                Layout.fillWidth: true
                                text: field.modelData.label
                                checked: !!win.fieldValues[field.modelData.key]
                                onToggled: win.setField(field.modelData.key, checked)
                            }
                            TextArea {
                                visible: field.modelData.type === "notes"
                                Layout.fillWidth: true
                                Layout.preferredHeight: 75
                                text: String(win.fieldValues[field.modelData.key] ?? "")
                                Accessible.name: field.modelData.label
                                wrapMode: TextEdit.Wrap
                                Material.roundedScale: theme.radius
                                onTextChanged: if (activeFocus) win.setField(field.modelData.key, text)
                            }
                        }
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: win.editorData.action === "transaction"
                PlainLabel {
                    Layout.fillWidth: true
                    text: qsTr("Attachments: %1").arg((win.fieldValues.removeAttachments ? 0 : (win.fieldValues.originalAttachments || []).length) + win.newAttachments.length)
                }
                ActionButton {
                    text: qsTr("Add attachment")
                    onClicked: workspace.chooseFile("attachment", {})
                }
                ActionButton {
                    id: attachmentButton
                    visible: !!win.fieldValues.originalAttachments && win.fieldValues.originalAttachments.length > 0
                    text: qsTr("Save attachment")
                    onClicked: attachments.open()
                    Menu {
                        id: attachments
                        y: attachmentButton.height
                        Instantiator {
                            model: win.fieldValues.originalAttachments || []
                            delegate: MenuItem {
                                required property int index
                                required property var modelData
                                text: modelData.name
                                onTriggered: workspace.chooseFile("saveAttachment", { id:win.fieldValues.id, index:index, name:modelData.name })
                            }
                            onObjectAdded: (index, object) => attachments.insertItem(index, object)
                            onObjectRemoved: (index, object) => attachments.removeItem(object)
                        }
                    }
                }
            }
            PlainLabel {
                Layout.fillWidth: true
                visible: text.length > 0
                text: workspace.error || win.feedback
                color: workspace.error ? theme.colors.red || theme.foreground : win.muted
                wrapMode: Text.WordWrap
            }
            RowLayout {
                Layout.fillWidth: true
                ActionButton {
                    visible: !!win.editorData.destructive
                    text: qsTr("Delete")
                    onClicked: {
                        const removal = win.editorData.destructive
                        win.confirmAction(qsTr("Delete this record?"), qsTr("This changes your local workspace."), () => {
                            if (win.execute(removal.action, removal.data)) {
                                win.dirty = false
                                editDialog.close()
                            }
                        })
                    }
                }
                Item { Layout.fillWidth: true }
                ActionButton { text: qsTr("Cancel"); onClicked: win.cancelEditor() }
                PrimaryButton { text: win.editorData.label || qsTr("Save"); onClicked: win.saveEditor() }
            }
        }
        Shortcut { sequence: "Escape"; enabled: editDialog.opened && !confirm.opened; onActivated: win.cancelEditor() }
    }

    WindowDialog {
        id: confirm
        property string description: ""
        width: 430
        closePolicy: Popup.CloseOnEscape
        contentItem: ColumnLayout {
            PlainLabel { Layout.fillWidth: true; text: confirm.description; wrapMode: Text.WordWrap }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                ActionButton { text: qsTr("Cancel"); onClicked: confirm.reject() }
                PrimaryButton { text: qsTr("Confirm"); onClicked: confirm.accept() }
            }
        }
        onAccepted: if (win.pendingAction) win.pendingAction()
    }

    WindowDialog {
        id: details
        title: win.detailTitle
        width: Math.min(900, win.width - 30)
        height: Math.min(610, win.height - 65)
        contentItem: ScrollView {
            id: detailScroll
            contentWidth: availableWidth
            FinanceTable {
                width: detailScroll.availableWidth
                group: win.detailGroup
                line: win.line
                surface: win.surface
                muted: win.muted
                onOperated: operation => win.action(operation)
            }
        }
    }

    WindowDialog {
        id: help
        title: qsTr("Keyboard shortcuts")
        width: 360
        contentItem: ColumnLayout {
            Repeater {
                model: [
                    ["Ctrl+N",qsTr("Add transaction")],["Ctrl+P",qsTr("Open monthly plan")],["Ctrl+I",qsTr("Add a commitment")],["Ctrl+B",qsTr("Budgets")],
                    ["Ctrl+S",qsTr("Save record")],["Ctrl+Z / Ctrl+Shift+Z",qsTr("Undo or redo a change")],["Ctrl+Q / Ctrl+W",qsTr("Close Ledger")],["F1",qsTr("Shortcuts")]
                ]
                delegate: RowLayout {
                    required property var modelData
                    PlainLabel { Layout.preferredWidth: 120; text: modelData[0]; color: theme.accent }
                    PlainLabel { Layout.fillWidth: true; text: modelData[1]; wrapMode: Text.WordWrap }
                }
            }
            ActionButton { text: qsTr("Close"); Layout.alignment: Qt.AlignRight; onClicked: help.close() }
        }
    }
}
