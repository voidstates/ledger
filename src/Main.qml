import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: android ? Screen.width : 1280
    height: android ? Screen.height : 825
    minimumWidth: android ? 0 : 860
    minimumHeight: android ? 0 : 640
    readonly property bool android: Qt.platform.os === "android"
    readonly property bool phoneLayout: width < 640
    visible: true
    title: "Ledger"
    color: appColors.canvas
    font.family: appColors.family
    Material.theme: appColors.light ? Material.Light : Material.Dark
    Material.background: appColors.canvas
    Material.foreground: appColors.ink
    Material.accent: appColors.accent

    FontLoader { id: ledgerFont; source: "qrc:/fonts/JetBrainsMono.ttf" }
    LedgerPalette {
        id: appColors
        desktopTheme: theme
        appearance: win.model.appearance || "system"
        family: ledgerFont.status === FontLoader.Ready ? ledgerFont.name : "monospace"
    }
    property var googleDrive: null
    readonly property var model: workspace.view
    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property var pages: [
        { key: "dashboard", title: qsTr("Dashboard"), mark: "▦", subtitle: qsTr("Balances, spending, and upcoming commitments.") },
        { key: "planning", title: qsTr("Monthly Planning"), mark: "▤", subtitle: qsTr("Forecast commitments and track what remains to be paid.") },
        { key: "transactions", title: qsTr("Transactions"), mark: "↕", subtitle: qsTr("Manage income, expenses, transfers, and refunds.") },
        { key: "accounts", title: qsTr("Accounts & Wallets"), mark: "▣", subtitle: qsTr("Balances, assets, liabilities, and reconciliation.") },
        { key: "recurring", title: qsTr("Recurring Expenses"), mark: "⟳", compactTitle: qsTr("Recurring"), subtitle: qsTr("Schedules that generate upcoming commitments.") },
        { key: "budgets", title: qsTr("Budgets"), mark: "▥", subtitle: qsTr("Set category spending limits and see how much remains.") },
        { key: "goals", title: qsTr("Savings Goals"), mark: "◎", subtitle: qsTr("Track progress and plan savings allocations.") },
        { key: "loans", title: qsTr("Loans & Debts"), mark: "◈", subtitle: qsTr("Track principal, interest, and repayments.") },
        { key: "bills", title: qsTr("Bills & Subscriptions"), mark: "▧", compactTitle: qsTr("Bills & subs"), subtitle: qsTr("Review payment schedules, renewals, and trials.") },
        { key: "reports", title: qsTr("Reports & Analytics"), mark: "↗", compactTitle: qsTr("Reports"), subtitle: qsTr("Compare financial performance across periods and accounts.") },
        { key: "categories", title: qsTr("Categories & Tags"), mark: "◇", subtitle: qsTr("Organize income, spending, and transaction tags.") },
        { key: "settings", title: qsTr("Settings"), mark: "⚙", subtitle: qsTr("Local preferences, data import, and backups.") },
        { key: "menu", title: qsTr("Menu"), subtitle: qsTr("Accounts and settings") }
    ]
    readonly property int menuPage: pages.length - 1
    property int currentPage: 0
    readonly property bool phoneTransactions: phoneLayout && page === "transactions" && !mobileTransactionTools
    readonly property bool phoneReports: phoneLayout && page === "reports"
    readonly property bool phoneMenu: phoneLayout && page === "menu"
    property bool mobileTransactionTools: false
    onPhoneLayoutChanged: if (!phoneLayout && currentPage === menuPage) selectPage(0)
    property bool sidebarCollapsed: false
    property bool expandCompactSidebar: false
    readonly property bool compactSidebar: sidebarCollapsed || (width < 960 && !expandCompactSidebar)
    readonly property bool splitDashboard: width >= 1040
    readonly property string page: pages[currentPage].key
    readonly property bool planningPage: page === "planning"
    property bool mobilePlanDetails: false
    property bool mobileCategoryTools: false
    readonly property bool phoneCategories: phoneLayout && page === "categories" && !mobileCategoryTools
    readonly property bool phoneHome: phoneLayout && page === "dashboard"
    property var transactionSelection: ({})
    property string transactionSearch: ""
    property string transactionType: ""
    property string transactionCategory: ""
    property string transactionAccount: ""
    property string transactionFrom: ""
    property string transactionTo: ""
    property string transactionSort: ""
    property int transactionLimit: 100
    property string categorySearch: ""
    property bool showTags: false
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
    property string mobileCreationKind: ""
    property bool allTransactionCategories: false
    property bool dirty: false
    property var newAttachments: []
    property bool showTransactionDetails: false
    property var forecastPreview: []
    property bool allowClose: false
    property var pendingAction: null
    property var detailGroup: ({})
    property var detailTitle: ""
    readonly property bool textInputFocused: !!activeFocusItem && activeFocusItem.cursorPosition !== undefined
    readonly property bool inDialog: workplaceDialog.opened || editDialog.opened || confirm.opened || details.opened || help.opened || planMonthDialog.opened || quickCategoryDialog.opened || datePicker.visible
    Binding {
        target: win.googleDrive
        property: "editorOpen"
        value: win.inDialog
        when: !!win.googleDrive
    }

    function openWorkplaces(anchor) {
        workplaceMenu.parent = anchor
        workplaceMenu.entries = workspace.workplaces()
        workplaceMenu.open()
    }
    function exportReport() {
        refreshReport()
        if (reportResult.error)
            return
        workspace.chooseFile("report", { kind: reportKind, from: reportFrom, to: reportTo, category: reportCategory, account: reportAccount })
    }
    function openMonthPicker(editingPlan) {
        planMonthDialog.editingNewPlan = editingPlan === true
        planMonthInput.text = editingPlan === true ? String(fieldValues.month) : workspace.month
        planMonthDialog.open()
    }
    function selectPage(i) {
        if (i < 0 || i >= pages.length)
            return
        if (currentPage !== i) {
            mobilePlanDetails = false
            mobileTransactionTools = false
            if (mobileCategoryTools)
                showTags = false
            mobileCategoryTools = false
        }
        currentPage = i
        if (!scroller.contentItem)
            return
        scroller.contentItem.cancelFlick()
        scroller.contentItem.contentY = scroller.contentItem.originY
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
        mobileCreationKind = phoneLayout && !id && ["transaction", "newPlan", "category"].includes(kind) ? kind : ""
        if (mobileCreationKind === "newPlan")
            values.name = ""
        if (mobileCreationKind === "category") {
            values.color = "#58e299"
            values.icon = "home"
        }
        fieldValues = values
        editorData = result
        allTransactionCategories = false
        newAttachments = []
        showTransactionDetails = false
        forecastPreview = editorData.action === "planUpdate" ? workspace.previewFunds(fieldValues) : []
        dirty = false
        if (mobileCreationKind === "newPlan")
            newPlanForm.reset()
        editDialog.open()
    }
    function editorField(key) {
        return (editorData.fields || []).find(field => field.key === key)
    }
    function editorChoices(key) {
        return editorField(key)?.options || []
    }
    function changeNewPlanMonth(month) {
        const result = workspace.form("newPlan", "", month)
        if (!result.fields)
            return
        editorData = result
        fieldValues = Object.assign({}, fieldValues, { month: month, copyFrom: "" })
        dirty = true
    }
    function transactionFormFields(fields) {
        const order = ["type", "amount", "name", "category", "account", "to", "received", "rate", "loan",
                       "interest", "planGroup", "plan", "refundOf", "date", "time", "notes", "tags", "description"]
        return fields.slice().sort((a, b) => {
            const at = order.indexOf(a.key)
            const bt = order.indexOf(b.key)
            return (at < 0 ? order.length : at) - (bt < 0 ? order.length : bt)
        })
    }
    function categoryTypeFor(field, values) {
        if (field.categoryScope === "parent")
            return values.type
        if (field.categoryScope === "schedule")
            return values.kind === "Transaction" ? values.postType : "Expense"
        if (field.categoryScope === "transaction")
            return values.type === "Income" ? "Income"
                 : ["Expense", "Refund", "Repayment"].includes(values.type) ? "Expense" : ""
        return ""
    }
    function fieldOptions(field, values) {
        if (editorData.action === "transaction" && field.key === "type")
            return field.options.map(option => option.value === "Repayment"
                ? { value: option.value, label: qsTr("Loan & debt") } : option)
        if (editorData.action === "transaction" && field.key === "loan") {
            const prompt = field.options.length > 1 ? qsTr("Choose a loan or debt") : qsTr("No outstanding loans or debts")
            return [{ value: "", label: prompt }].concat(field.options.slice(1))
        }
        const linkKind = values.type === "Income" ? "income" : "expense"
        if (field.planSelector === "group")
            return field.options.filter(option => !option.value || option[linkKind])
        if (field.planSelector === "entry") {
            const prompt = values.type === "Income" ? qsTr("Choose an income entry") : qsTr("Choose an expense")
            return [{ value: "", label: prompt }].concat(
                field.options.filter(option => option.planId === values.planGroup && option.kind === linkKind))
        }
        const type = categoryTypeFor(field, values)
        return type ? field.options.filter(option => !option.value || option.categoryType === type) : field.options
    }
    function saveQuickCategory() {
        const name = quickCategoryName.text.trim()
        if (!name)
            return
        const type = quickCategoryDialog.categoryType
        const defaults = workspace.form("category", "", type).fields
        const values = {}
        for (const field of defaults)
            values[field.key] = field.value
        values.name = name
        if (!execute("category", values, qsTr("Category added.")))
            return

        const option = (model.categoryChoices || []).find(choice => choice.label === name && choice.categoryType === type)
        if (option) {
            const fields = editorData.fields.map(field => field.key === "category"
                ? Object.assign({}, field, { options: field.options.concat([option]) }) : field)
            editorData = Object.assign({}, editorData, { fields: fields })
            setField("category", option.value)
        }
        quickCategoryDialog.accept()
    }
    function fillPlannedPayment(values, entry) {
        const kind = values.type === "Income" ? "incomeDefaults" : "paymentDefaults"
        const payment = workspace.form(kind, entry, values.account || "")
        if (!payment.defaults)
            return
        const notes = values.notes || payment.defaults.notes || ""
        Object.assign(values, payment.defaults, { notes: notes })
        let changedOptions = false
        const fields = editorData.fields.map(field => {
            const source = field.key === "category" ? payment.categories
                         : ["account", "to"].includes(field.key) ? payment.accounts : null
            if (!source)
                return field
            const missing = source.filter(option => !field.options.some(existing => existing.value === option.value))
            if (!missing.length)
                return field
            changedOptions = true
            return Object.assign({}, field, { options: field.options.concat(missing) })
        })
        if (changedOptions)
            editorData = Object.assign({}, editorData, { fields: fields })
    }
    function setField(key, value) {
        const copy = Object.assign({}, fieldValues)
        copy[key] = value
        if (editorData.action === "transaction") {
            if (key === "planGroup")
                copy.plan = ""
            if (key === "type" && (!["Expense", "Repayment", "Income"].includes(value)
                                   || (value === "Income") !== (fieldValues.type === "Income"))) {
                copy.planGroup = ""
                copy.plan = ""
            }
            if (key === "type" && value === "Transfer")
                copy.category = ""
            if (key === "plan" && value && !copy.id)
                fillPlannedPayment(copy, value)
            if (key === "loan" && value && !copy.id) {
                const options = editorData.fields.find(field => field.key === "loan")?.options || []
                const current = options.find(option => option.value === value)
                const previous = options.find(option => option.value === fieldValues.loan)
                if (current) {
                    if (!copy.name || copy.name === previous?.repaymentName)
                        copy.name = current.repaymentName
                    if (!copy.amount || copy.amount === previous?.suggestedAmount)
                        copy.amount = current.suggestedAmount
                    if (previous?.from && copy.account === previous.from)
                        copy.account = ""
                    if (previous?.to && copy.to === previous.to)
                        copy.to = ""
                    copy.account = current.from || copy.account
                    copy.to = current.to || copy.to
                }
            }
            if (key === "account" && copy.plan && !copy.id) {
                const accounts = editorData.fields.find(field => field.key === "account")?.options || []
                const oldAccount = accounts.find(option => option.value === fieldValues.account)
                const newAccount = accounts.find(option => option.value === value)
                if ((oldAccount?.currency || model.currency) !== (newAccount?.currency || model.currency))
                    copy.amount = ""
                copy.rate = String((newAccount?.rate || 1000000) / 1000000)
            }
        }
        for (const field of editorData.fields) {
            if (field.categoryScope && copy[field.key] && !fieldOptions(field, copy).some(option => option.value === copy[field.key]))
                copy[field.key] = ""
        }
        fieldValues = copy
        if (editorData.action === "planUpdate")
            forecastPreview = workspace.previewFunds(fieldValues)
        dirty = true
    }
    function isVisible(spec) {
        if (!isApplicable(spec))
            return false
        if (editDialog.transactionSheet && (spec.planSelector || spec.key === "refundOf"))
            return showTransactionDetails || !!fieldValues.planGroup || !!fieldValues.plan || !!fieldValues.refundOf
        return !spec.advanced || showTransactionDetails
            || (editDialog.transactionSheet && ["time", "notes"].includes(spec.key))
    }
    function isApplicable(spec) {
        if (spec.type === "hidden" || (spec.planSelector === "entry" && !fieldValues.planGroup)
            || (spec.planSelector === "group" && fieldOptions(spec, fieldValues).length < 2))
            return false
        if (spec.visibility) {
            const parts = spec.visibility.split(":")
            if (!parts[1].split("|").includes(fieldValues[parts[0]]))
                return false
        }
        if (spec.currencyScope) {
            const accountChoices = editorData.fields.find(field => field.key === "account")?.options || []
            const source = accountChoices.find(choice => choice.value === fieldValues.account)
            if (!source?.currency)
                return false
            if (spec.currencyScope === "source")
                return source.currency !== model.currency
            const destinationChoices = editorData.fields.find(field => field.key === "to")?.options || []
            const destination = destinationChoices.find(choice => choice.value === fieldValues.to)
            return !!destination?.currency && destination.currency !== source.currency
        }
        return true
    }
    function saveEditor() {
        const data = {}
        for (const f of editorData.fields) {
            if (!f.transient && (isApplicable(f) || f.type === "hidden"))
                data[f.key] = fieldValues[f.key]
            if (f.required && isApplicable(f) && !String(fieldValues[f.key]).trim()) {
                success(qsTr("Complete all required fields."))
                return
            }
        }
        if (editDialog.planScreen) {
            const planData = newPlanForm.payload()
            if (!planData)
                return
            Object.assign(data, planData, { copyFrom: fieldValues.copyFrom || "" })
        }
        if (editDialog.categoryScreen && fieldValues.type === "Expense") {
            data.month = workspace.month
            data.monthlyLimit = fieldValues.monthlyLimit || ""
        }
        if (editorData.action === "transaction") {
            if (data.type === "Income") {
                data.incomePlan = data.plan || ""
                delete data.plan
            }
            data.attachments = (data.removeAttachments ? [] : data.originalAttachments || []).concat(newAttachments)
            delete data.originalAttachments
        }
        if (execute(editorData.action, data)) {
            dirty = false
            editDialog.close()
            if (editDialog.planScreen && data.month !== workspace.month) {
                workspace.selectMonth(data.month)
                const created = (model.planCards || []).find(card => card.name === data.name.trim())
                if (created)
                    workspace.selectPlan(created.id)
            }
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
        case "deleteTableRecord":
            deleteTableRecord(op.kind, op.record)
            return
        case "categoryArchive":
            execute("categoryArchive", { id: id, archived: op.archived },
                op.archived ? qsTr("Category archived.") : qsTr("Category restored."))
            return
        case "deletePlanIncome":
            confirmAction(qsTr("Delete %1?").arg(value), qsTr("This removes the expected income from the monthly plan."),
                () => execute("deletePlanIncome", { month: op.month, planId: op.planId, id: id }))
            return
        case "deleteCommitment": {
            const month = workspace.month
            const planId = op.planId
            confirmAction(qsTr("Delete %1?").arg(value), qsTr("This removes the expense from the monthly plan."),
                () => execute("deletePlanItem", { month: month, planId: planId, id: id }))
            return
        }
        case "deletePlan": {
            const month = workspace.month
            const planId = op.planId
            const plan = (model.planCards || []).find(card => card.id === planId)
            if (plan)
                confirmAction(qsTr("Delete %1?").arg(plan.name), qsTr("This removes the forecast and planned expenses for this plan."),
                    () => execute("deletePlan", { month: month, planId: planId }))
            return
        }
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
        const month = phoneTransactions && !transactionFrom && !transactionTo
            ? model.transactionMonthBounds || [] : []
        const visibleRows = rows.filter(r => {
            const d = descriptors.get(r.id)
            if (!d)
                return false
            return (!query || (r.cells.join(" ").toLocaleLowerCase() + " " + d.description).includes(query))
                && (!transactionType || d.type === transactionType)
                && (!transactionCategory || d.category === transactionCategory)
                && (!transactionAccount || d.account === transactionAccount || d.to === transactionAccount)
                && (!month.length || (d.date >= month[0] && d.date < month[1]))
                && (!transactionFrom || d.date >= transactionFrom)
                && (!transactionTo || d.date <= transactionTo)
        })
        if (transactionSort === "Oldest")
            visibleRows.reverse()
        if (transactionSort === "Amount")
            visibleRows.sort((a,b) => descriptors.get(b.id).converted - descriptors.get(a.id).converted)
        const ops = [{ label: qsTr("Add transaction"), name: "transaction" }]
        if (visibleRows.length > transactionLimit)
            ops.push({ label: qsTr("Show more"), name: "moreTransactions" })
        return Object.assign({}, model.transactions || {}, { rows: visibleRows.slice(0, transactionLimit), ops: ops })
    }
    function categoryGroups() {
        const group = (model.categories || [])[showTags ? 1 : 0]
        if (!group)
            return []
        const query = categorySearch.trim().toLocaleLowerCase()
        if (!query)
            return [group]
        const rows = group.rows.filter(row => row.cells.join(" ").toLocaleLowerCase().includes(query))
        return [Object.assign({}, group, { rows: rows })]
    }
    function recordMenu(kind, record) {
        const other = record.actions || []
        if (!kind)
            return other
        const items = [{ label: qsTr("Edit"), name: kind, id: record.id }]
        let blocked = ""
        if (kind === "category" && record.categoryStatus) {
            const archived = !record.categoryStatus.archived
            items.push({ label: archived ? qsTr("Archive") : qsTr("Restore"), name: "categoryArchive",
                         id: record.id, archived: archived })
            if (record.categoryStatus.inUse)
                blocked = qsTr("Archive this category to keep its linked records.")
        } else if (record.inUse) {
            blocked = kind === "account" ? qsTr("Archive this account to keep its financial history.")
                                         : qsTr("Remove the linked refunds first.")
        }
        items.splice(1, 0, { label: qsTr("Delete"), name: "deleteTableRecord", kind: kind,
                             record: record, disabledReason: blocked })
        return items.concat(other)
    }
    function deleteTableRecord(kind, record) {
        const title = qsTr("Delete %1?").arg(record.cells[0].split("\n")[0])
        switch (kind) {
        case "transaction":
            confirmAction(title, qsTr("The records will be removed from balances and reports."), () => {
                if (execute("deleteTransactions", { ids: [record.id] }))
                    selectRecord(record.id, false)
            })
            break
        case "account":
            confirmAction(title, qsTr("This removes the account from Ledger."),
                () => execute("delete", { table: "accounts", id: record.id }))
            break
        case "category":
            confirmAction(title, qsTr("This removes the category from Ledger."), () =>
                execute("delete", { table: "categories", id: record.id }, qsTr("Category deleted.")))
            break
        case "tag":
            confirmAction(title, qsTr("This removes the tag from all transactions that use it."),
                () => execute("deleteTag", { name: record.id }))
            break
        }
    }
    function groups() {
        switch (page) {
        case "dashboard": return phoneLayout ? [] : splitDashboard ? (model.dashboardGroups || []).slice(1) : model.dashboardGroups || []
        case "planning": return []
        case "transactions": return phoneTransactions ? [] : [filteredTransactions(), model.history || {}]
        case "categories": return phoneCategories ? [] : categoryGroups()
        case "reports": return reportResult.group && (!phoneReports || reportKind !== "Cash flow") ? [reportResult.group] : []
        default: return model[page] || []
        }
    }
    function stats() {
        switch (page) {
        case "dashboard": return phoneLayout ? [] : model.dashboard || []
        case "accounts": return model.balances || []
        case "reports": return phoneReports ? [] : reportResult.metrics || []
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
    Shortcut { sequence: "Ctrl+I"; enabled: !win.inDialog && win.planningPage && planner.detailsOpen && !!win.model.canEdit; onActivated: win.openEditor("item", "", "Fixed") }
    Shortcut { sequence: "["; enabled: win.planningPage && !win.inDialog && !win.textInputFocused; onActivated: workspace.shiftMonth(-1) }
    Shortcut { sequence: "]"; enabled: win.planningPage && !win.inDialog && !win.textInputFocused; onActivated: workspace.shiftMonth(1) }
    Shortcut { sequence: "J"; enabled: win.planningPage && planner.detailsOpen && !win.inDialog && !win.textInputFocused; onActivated: planner.selectRelative(1) }
    Shortcut { sequence: "K"; enabled: win.planningPage && planner.detailsOpen && !win.inDialog && !win.textInputFocused; onActivated: planner.selectRelative(-1) }
    Shortcut {
        sequence: "Ctrl+Shift+C"
        enabled: workspace.ready && !win.inDialog
        onActivated: {
            win.selectPage(win.pages.findIndex(page => page.key === "categories"))
            win.openEditor("category", "", "")
        }
    }
    Shortcut { sequence: "Ctrl+B"; enabled: !win.inDialog; onActivated: win.selectPage(5) }
    Shortcut { sequence: "Ctrl+P"; enabled: !win.inDialog; onActivated: win.selectPage(1) }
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
        font.family: appColors.family
        color: appColors.ink
    }
    component ActionButton: LedgerButton {
        colors: appColors
        implicitHeight: win.phoneLayout ? 44 : 34
    }
    component PrimaryButton: ActionButton {
        emphasized: true
    }
    component Surface: LedgerFrame {
        colors: appColors
    }
    component WindowDialog: Dialog {
        id: dialogControl
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 18
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.54) }
        background: LedgerFrame {
            colors: appColors
            emphasized: true
        }
        header: PlainLabel {
            text: dialogControl.title
            leftPadding: 18
            rightPadding: 18
            topPadding: 13
            bottomPadding: 8
            font.pixelSize: 18
            font.weight: Font.DemiBold
            color: appColors.accent
            elide: Text.ElideRight
        }
    }
    component InputFrame: Rectangle {
        property bool focused: false
        implicitHeight: win.phoneLayout ? 44 : 34
        implicitWidth: win.phoneLayout ? 90 : 130
        color: appColors.canvas
        border.color: focused ? appColors.accent : appColors.edge
        border.width: focused ? 2 : 1
    }
    component LedgerInput: TextField {
        id: input
        font.family: appColors.family
        color: appColors.ink
        placeholderTextColor: appColors.muted
        selectionColor: appColors.accent
        selectedTextColor: appColors.accentText
        background: InputFrame { focused: input.activeFocus }
    }
    component TransactionFilters: GridLayout {
        Layout.fillWidth: true
        property bool compact: false
        columns: win.phoneLayout ? 2 : 4
        LedgerInput {
            visible: !compact
            Layout.fillWidth: true
            placeholderText: qsTr("Search transactions")
            text: win.transactionSearch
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
        LedgerDateField {
            Layout.fillWidth: true
            fieldName: "transactionFrom"
            placeholder: qsTr("From date")
            value: win.transactionFrom
            onDateEdited: value => win.transactionFrom = value
        }
        LedgerDateField {
            Layout.fillWidth: true
            fieldName: "transactionTo"
            placeholder: qsTr("To date")
            value: win.transactionTo
            onDateEdited: value => win.transactionTo = value
        }
        FilterSelect {
            model: [{value:"",label:qsTr("Newest first")},{value:"Oldest",label:qsTr("Oldest first")},{value:"Amount",label:qsTr("Highest amount")}]
            currentIndex: Math.max(0, indexOfValue(win.transactionSort))
            onActivated: win.transactionSort = currentValue
        }
        ActionButton {
            visible: !compact
            text: qsTr("Delete selected")
            enabled: Object.keys(win.transactionSelection).length > 0
            onClicked: win.confirmAction(qsTr("Delete selected transactions?"), qsTr("The records will be removed from balances and reports."), () => {
                if (win.execute("deleteTransactions", { ids: Object.keys(win.transactionSelection) }))
                    win.transactionSelection = {}
            })
        }
        ActionButton {
            visible: compact
            Layout.columnSpan: 2
            Layout.fillWidth: true
            text: qsTr("History and bulk actions")
            onClicked: { win.mobileTransactionTools = true; scroller.contentItem.contentY = scroller.contentItem.originY }
        }
    }

    component ReportFilters: GridLayout {
        Layout.fillWidth: true
        property bool compact: false
        columns: win.phoneLayout ? 2 : 3
        LedgerSelect {
            Layout.columnSpan: compact ? 2 : 1
            Layout.fillWidth: true
            Accessible.name: qsTr("Report")
            model: win.model.reportKinds || []
            currentIndex: Math.max(0, (win.model.reportKinds || []).indexOf(win.reportKind))
            onActivated: { win.reportKind = currentText; win.refreshReport() }
        }
        LedgerDateField {
            Layout.fillWidth: true
            fieldName: "reportFrom"
            placeholder: qsTr("From date")
            value: win.reportFrom
            onDateEdited: value => win.reportFrom = value
        }
        LedgerDateField {
            Layout.fillWidth: true
            fieldName: "reportTo"
            placeholder: qsTr("To date")
            value: win.reportTo
            onDateEdited: value => win.reportTo = value
        }
        FilterSelect {
            Layout.fillWidth: true
            Accessible.name: qsTr("Filter by category")
            model: [{ value:"",label:qsTr("All categories") }].concat((win.model.categoryChoices || []).slice(1))
            currentIndex: Math.max(0, indexOfValue(win.reportCategory))
            onActivated: win.reportCategory = currentValue
        }
        FilterSelect {
            Layout.fillWidth: true
            Accessible.name: qsTr("Filter by account")
            model: [{ value:"",label:qsTr("All accounts") }].concat((win.model.accountChoices || []).slice(1))
            currentIndex: Math.max(0, indexOfValue(win.reportAccount))
            onActivated: win.reportAccount = currentValue
        }
        RowLayout {
            Layout.columnSpan: compact ? 2 : 1
            ActionButton { text: qsTr("Apply filters"); onClicked: win.refreshReport() }
            ActionButton {
                visible: !compact
                text: qsTr("Export report CSV")
                onClicked: win.exportReport()
            }
        }
    }

    component LedgerDateField: RowLayout {
        id: dateField
        property string value: ""
        property string fieldLabel: ""
        property string placeholder: qsTr("YYYY-MM-DD")
        property string fieldName: ""
        property bool clearable: true
        signal dateEdited(string value)
        spacing: 4

        function focusInput() { dateInput.forceActiveFocus() }

        LedgerInput {
            id: dateInput
            objectName: dateField.fieldName
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: dateField.value
            placeholderText: dateField.placeholder
            Accessible.name: dateField.fieldLabel || dateField.placeholder
            inputMethodHints: Qt.ImhDate
            onTextEdited: dateField.dateEdited(text)
        }
        ActionButton {
            id: calendarButton
            objectName: "calendarButton_" + dateField.fieldName
            Layout.preferredWidth: 32
            Layout.preferredHeight: dateInput.implicitHeight
            text: "▦"
            leftPadding: 3
            rightPadding: 3
            Accessible.name: qsTr("Choose date")
            Accessible.description: dateField.fieldLabel || dateField.placeholder
            ToolTip.visible: hovered && !datePicker.opened
            ToolTip.text: qsTr("Choose date")
            onClicked: datePicker.openFor(calendarButton, dateField.value, dateField.clearable,
                selected => dateField.dateEdited(selected))
        }
    }

    component LedgerNotes: TextArea {
        id: input
        font.family: appColors.family
        color: appColors.ink
        selectionColor: appColors.accent
        selectedTextColor: appColors.accentText
        background: InputFrame { focused: input.activeFocus }
    }
    component LedgerSelect: ComboBox {
        id: selector
        font.family: appColors.family
        background: InputFrame { focused: selector.activeFocus || selector.popup.visible }
    }
    component FilterSelect: LedgerSelect {
        textRole: "label"
        valueRole: "value"
        Layout.preferredWidth: 150
    }

    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            anchors.fill: parent
            spacing: 0

            LedgerFrame {
                visible: !win.phoneLayout
                Layout.preferredWidth: win.compactSidebar ? 64 : 218
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                Layout.topMargin: 19
                Layout.bottomMargin: 18
                Layout.fillHeight: true
                colors: appColors
                legend: win.compactSidebar ? "▥" : "ledger"

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 11
                    spacing: 8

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
                                model: win.pages.slice(0, win.menuPage)
                                delegate: ItemDelegate {
                                    id: navButton
                                    required property int index
                                    required property var modelData
                                    objectName: "nav_" + modelData.key
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 33
                                    highlighted: win.currentPage === index
                                    Accessible.name: modelData.title
                                    ToolTip.visible: hovered && (win.compactSidebar || caption.truncated)
                                    ToolTip.text: modelData.title
                                    onClicked: win.selectPage(index)

                                    background: Rectangle {
                                        color: navButton.highlighted ? appColors.accent
                                               : navButton.hovered || navButton.activeFocus ? appColors.hover : "transparent"
                                        border.color: navButton.activeFocus ? appColors.accent : "transparent"
                                    }
                                    contentItem: PlainLabel {
                                        id: caption
                                        text: win.compactSidebar ? navButton.modelData.mark
                                              : navButton.modelData.compactTitle || navButton.modelData.title
                                        elide: Text.ElideRight
                                        color: navButton.highlighted ? appColors.accentText : appColors.ink
                                        font.pixelSize: win.compactSidebar ? 17 : 14
                                        fontSizeMode: Text.HorizontalFit
                                        minimumPixelSize: 11
                                        horizontalAlignment: win.compactSidebar ? Text.AlignHCenter : Text.AlignLeft
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }
                        }
                    }
                    PlainLabel {
                        visible: !win.compactSidebar
                        Layout.fillWidth: true
                        leftPadding: 6
                        bottomPadding: 4
                        color: appColors.muted
                        font.pixelSize: 12
                        text: win.planningPage
                              ? planner.detailsOpen ? qsTr("Ctrl+N  new transaction\nJ / K   move between sections\n[ / ]   change month")
                                                    : qsTr("Ctrl+N  new transaction\n[ / ]   change month")
                              : qsTr("Ctrl+N  new transaction\nCtrl+P  monthly planning\nF1      shortcuts")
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

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: win.phoneLayout ? (win.width < 350 ? 12 : 18) : 18
                Layout.leftMargin: win.phoneLayout ? (win.width < 350 ? 12 : 18) : 0
                LayoutMirroring.enabled: win.rightToLeft
                LayoutMirroring.childrenInherit: true
                spacing: win.phoneHome ? 9 : 11

                RowLayout {
                    visible: !win.planningPage && !win.phoneLayout
                    Layout.fillWidth: true
                    PlainLabel {
                        Layout.fillWidth: true
                        text: win.model.name || qsTr("Local workspace")
                        color: appColors.muted
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }
                    ActionButton {
                        visible: !win.phoneLayout
                        text: qsTr("Undo")
                        enabled: workspace.canUndo
                        onClicked: if (workspace.undo()) win.success(qsTr("Change undone."))
                    }
                    ActionButton {
                        visible: !win.phoneLayout
                        text: qsTr("Redo")
                        enabled: workspace.canRedo
                        onClicked: if (workspace.redo()) win.success(qsTr("Change redone."))
                    }
                    ActionButton {
                        visible: !win.phoneLayout
                        text: qsTr("Notifications")
                        onClicked: win.openEditor("notifications", "", "")
                    }
                    ActionButton { visible: !win.phoneLayout; text: qsTr("Shortcuts"); onClicked: help.open() }
                    PrimaryButton {
                        text: qsTr("Add transaction")
                        Layout.preferredHeight: win.phoneLayout ? 44 : implicitHeight
                        enabled: workspace.ready
                        onClicked: win.openEditor("transaction", "", "")
                    }
                }

                Rectangle { visible: !win.planningPage && !win.phoneLayout; Layout.fillWidth: true; Layout.preferredHeight: 1; color: appColors.edge }

                GridLayout {
                    visible: !win.planningPage && !win.phoneHome && !win.phoneCategories && !win.phoneTransactions && !win.phoneReports && !win.phoneMenu
                    Layout.fillWidth: true
                    columns: win.phoneLayout ? 1 : 2
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        PlainLabel {
                            objectName: "pageHeading"
                            Layout.fillWidth: true
                            text: win.pages[win.currentPage].title
                            font.pixelSize: win.phoneLayout ? 22 : 31
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        PlainLabel {
                            Layout.fillWidth: true
                            text: win.pages[win.currentPage].subtitle
                            wrapMode: Text.WordWrap
                            color: appColors.muted
                        }
                    }
                    RowLayout {
                        visible: ["dashboard","planning","budgets","reports"].includes(win.page)
                        ActionButton {
                            text: win.rightToLeft ? "›" : "‹"
                            Accessible.name: qsTr("Previous month")
                            onClicked: workspace.shiftMonth(-1)
                        }
                        LedgerInput {
                            id: monthField
                            objectName: "financeMonth"
                            Layout.preferredWidth: 98
                            text: workspace.month
                            placeholderText: qsTr("Month")
                            Accessible.name: qsTr("Financial month")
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
                RowLayout {
                    visible: win.phoneHome
                    Layout.fillWidth: true
                    Layout.topMargin: 10
                    Layout.bottomMargin: 4
                    spacing: 11

                    Rectangle {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        radius: 9
                        color: appColors.light ? appColors.panel : "#0f3d2e"
                        Item {
                            anchors.centerIn: parent
                            width: 24
                            height: 26
                            Rectangle { x: 1; y: 1; width: 4; height: 24; radius: 2; color: appColors.ink }
                            Rectangle { x: 1; y: 21; width: 24; height: 4; radius: 2; color: appColors.ink }
                            Rectangle { x: 9; y: 5; width: 14; height: 3; radius: 2; color: appColors.ink }
                            Rectangle { x: 9; y: 12; width: 10; height: 3; radius: 2; color: appColors.accent }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 0
                        ToolButton {
                            id: workplaceButton
                            objectName: "mobileWorkplaceSwitcher"
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            padding: 0
                            text: win.model.name || qsTr("Personal")
                            Accessible.name: qsTr("Switch workplace")
                            Accessible.description: text
                            onClicked: {
                                win.openWorkplaces(workplaceButton)
                            }
                            contentItem: RowLayout {
                                spacing: 6
                                PlainLabel {
                                    Layout.maximumWidth: Math.max(0, workplaceButton.width - 20)
                                    text: workplaceButton.text
                                    font.pixelSize: win.width < 350 ? 16 : 20
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                PlainLabel { text: "⌄"; color: appColors.accent; font.pixelSize: 16 }
                                Item { Layout.fillWidth: true }
                            }
                            background: Rectangle { color: workplaceButton.activeFocus || workplaceButton.down ? appColors.hover : "transparent" }
                            Menu {
                                id: workplaceMenu
                                property var entries: []
                                Instantiator {
                                    model: workplaceMenu.entries
                                    delegate: MenuItem {
                                        required property var modelData
                                        text: modelData.name || qsTr("Personal")
                                        checkable: true
                                        checked: workspace.workplace === modelData.id
                                        onTriggered: workspace.selectWorkplace(modelData.id)
                                    }
                                    onObjectAdded: (index, item) => workplaceMenu.insertItem(index, item)
                                    onObjectRemoved: (index, item) => workplaceMenu.removeItem(item)
                                }
                                MenuItem { text: qsTr("Add workplace"); onTriggered: { workplaceName.clear(); workplaceDialog.open() } }
                                MenuItem { text: qsTr("Edit preferences"); onTriggered: win.openEditor("settings", "", "") }
                            }
                        }
                        ToolButton {
                            id: mobileMonth
                            objectName: "mobileDashboardMonth"
                            Layout.fillWidth: true
                            Layout.preferredHeight: 22
                            padding: 0
                            text: qsTr("Workplace · %1").arg(win.model.monthLabel || workspace.month)
                            Accessible.name: qsTr("Choose month")
                            Accessible.description: text
                            onClicked: win.openMonthPicker()
                            contentItem: PlainLabel {
                                text: mobileMonth.text
                                font.pixelSize: 12
                                color: appColors.muted
                                elide: Text.ElideRight
                            }
                            background: Rectangle {
                                color: mobileMonth.activeFocus || mobileMonth.down ? appColors.hover : "transparent"
                            }
                        }
                    }

                    ActionButton {
                        objectName: "mobileNotifications"
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 44
                        Accessible.name: qsTr("Notifications")
                        onClicked: win.openEditor("notifications", "", "")
                        contentItem: Item {
                            LedgerGlyph {
                                id: bell
                                anchors.centerIn: parent
                                symbol: "bell"
                                ink: appColors.accent
                                width: 21
                                height: width
                            }
                            Rectangle {
                                visible: (win.model.notifications?.rows || []).length > 0
                                anchors.top: bell.top
                                anchors.right: bell.right
                                width: 8
                                height: width
                                radius: width / 2
                                color: appColors.caution
                                border.color: appColors.canvas
                            }
                        }
                    }
                    ActionButton {
                        objectName: "mobileDashboardRefresh"
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 44
                        Accessible.name: win.googleDrive && win.googleDrive.unlocked ? qsTr("Sync now") : qsTr("Reload workspace")
                        enabled: !win.googleDrive || !win.googleDrive.busy
                        onClicked: {
                            if (win.googleDrive && win.googleDrive.unlocked) {
                                win.googleDrive.syncNow()
                                return
                            }
                            if (workspace.canUndo || workspace.canRedo)
                                win.confirmAction(qsTr("Reload workspace?"), qsTr("Reloading clears undo and redo history."), () => workspace.reload())
                            else
                                workspace.reload()
                        }
                        contentItem: Item {
                            LedgerGlyph {
                                anchors.centerIn: parent
                                symbol: "refresh"
                                ink: appColors.accent
                                width: 20
                                height: width
                            }
                        }
                    }
                }
                PrimaryButton {
                    objectName: "mobileTransactionToolsCreate"
                    visible: win.phoneLayout && win.page === "transactions" && win.mobileTransactionTools
                    Layout.alignment: Qt.AlignRight
                    Layout.preferredHeight: 44
                    text: qsTr("Add transaction")
                    enabled: workspace.ready
                    onClicked: win.openEditor("transaction", "", "")
                }
                PlainLabel {
                    Layout.fillWidth: true
                    readonly property string reportError: win.page === "reports" ? win.reportResult.error || "" : ""
                    visible: !!text
                    text: workspace.error || reportError || win.feedback
                    color: workspace.error || reportError ? appColors.negative : appColors.muted
                    wrapMode: Text.WordWrap
                    Accessible.role: Accessible.AlertMessage
                }

                ScrollView {
                    id: scroller
                    objectName: "financeScroller"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: availableWidth
                    clip: true
                    ScrollBar.vertical.policy: win.phoneLayout ? ScrollBar.AlwaysOff : ScrollBar.AsNeeded

                    ColumnLayout {
                        width: scroller.availableWidth
                        spacing: 12

                        Surface {
                            visible: !!win.model.demo && !win.planningPage && !win.phoneHome && !win.phoneCategories && !win.phoneTransactions && !win.phoneReports && !win.phoneMenu
                            Layout.fillWidth: true
                            Layout.topMargin: 7
                            Layout.preferredHeight: 48
                            legend: qsTr("Sample workspace")
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                Item { Layout.fillWidth: true }
                                ActionButton {
                                    text: qsTr("Clear sample data")
                                    onClicked: win.confirmAction(qsTr("Clear sample data?"), qsTr("This clears all records in the sample workspace."), () => win.execute("clearDemo", {}))
                                }
                            }
                        }
                        RowLayout {
                            visible: win.page === "dashboard" && !win.phoneLayout && workspace.ready
                            Layout.fillWidth: true
                            PlainLabel {
                                visible: !win.phoneLayout
                                Layout.fillWidth: true
                                text: win.model.monthLabel || ""
                                elide: Text.ElideRight
                                color: appColors.muted
                            }
                            ActionButton {
                                visible: !win.model.hasRecords
                                text: qsTr("Load sample data")
                                onClicked: win.execute("loadDemo", {})
                            }
                            ActionButton { text: qsTr("Open monthly plan"); onClicked: win.selectPage(1) }
                        }
                        MobileDashboard {
                            id: mobileDashboard
                            visible: win.phoneHome
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.topMargin: 4
                            colors: appColors
                            summary: win.model.dashboardSummary || ({})
                            payments: win.model.dashboardUpcoming || ({})
                            cashFlow: win.model.cashFlow || []
                            categories: win.model.dashboardCategories || ({})
                            accounts: win.model.dashboardAccounts || []
                            ready: workspace.ready
                            onAccountRequested: account => win.action({name: "accountHistory", id: account})
                            onAddAccountRequested: win.openEditor("account", "", "")
                            onAllAccountsRequested: win.selectPage(3)
                            currency: win.model.currency || ""
                            onPaymentRequested: operation => win.action(operation)
                            onAllPaymentsRequested: {
                                win.detailGroup = mobileDashboard.payments
                                win.detailTitle = qsTr("Upcoming payments")
                                details.open()
                            }
                        }
                        PlainLabel {
                            visible: win.phoneHome && !!win.model.demo
                            text: qsTr("Sample workspace")
                            color: appColors.muted
                            font.pixelSize: 11
                        }
                        ActionButton {
                            visible: win.phoneHome && workspace.ready && !win.model.hasRecords
                            text: qsTr("Load sample data")
                            onClicked: win.execute("loadDemo", {})
                        }
                        MobilePlan {
                            visible: win.phoneLayout && win.planningPage && !win.mobilePlanDetails
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            model: visible ? win.model : ({})
                            colors: appColors
                            onMonthRequested: win.openMonthPicker()
                            onPlanRequested: planId => workspace.selectPlan(planId)
                            onEditRequested: (kind, record, preset) => win.openEditor(kind, record, preset)
                            onDetailsRequested: {
                                win.mobilePlanDetails = true
                                Qt.callLater(() => planner.openPlan(win.model.activePlanId))
                            }
                        }
                        ActionButton {
                            visible: win.phoneLayout && win.planningPage && win.mobilePlanDetails
                            text: qsTr("Plan overview")
                            onClicked: win.mobilePlanDetails = false
                        }
                        MobileCategories {
                            visible: win.phoneCategories
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            model: visible ? win.model : ({})
                            colors: appColors
                            rightToLeft: win.rightToLeft
                            onMonthRequested: win.openMonthPicker()
                            onShiftRequested: step => workspace.shiftMonth(step)
                            onCategoryRequested: (category, preset) => win.openEditor("category", category, preset)
                            onTagsRequested: {
                                win.mobileCategoryTools = true
                                win.showTags = true
                            }
                        }
                        ActionButton {
                            visible: win.phoneLayout && win.page === "categories" && win.mobileCategoryTools
                            text: qsTr("Categories")
                            onClicked: {
                                win.mobileCategoryTools = false
                                win.showTags = false
                            }
                        }
                        PlanningView {
                            id: planner
                            visible: win.planningPage && (!win.phoneLayout || win.mobilePlanDetails)
                            Layout.minimumWidth: 0
                            Layout.fillWidth: true
                            model: visible ? win.model : ({})
                            colors: appColors
                            rightToLeft: win.rightToLeft
                            onMonthRequested: win.openMonthPicker()
                            onEditRequested: (kind, record, preset) => win.openEditor(kind, record, preset)
                            onMutationRequested: (name, data) => win.execute(name, data)
                            onOperationRequested: operation => win.action(operation)
                            onPlanNavigation: scroller.contentItem.contentY = scroller.contentItem.originY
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
                            colors: appColors
                        }
                        RowLayout {
                            visible: (win.page === "dashboard" && !win.phoneLayout) || (!win.phoneReports && win.page === "reports" && ["Cash flow","Spending trends","Monthly comparison"].includes(win.reportKind))
                            Layout.fillWidth: true
                            spacing: 10
                            FinanceChart {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 2
                                Layout.fillHeight: win.splitDashboard && win.page === "dashboard"
                                points: win.page === "reports" ? win.reportResult.chart || [] : win.model.chart || []
                                colors: appColors
                            }
                            FinanceTable {
                                visible: win.page === "dashboard" && win.splitDashboard && (win.model.dashboardGroups || []).length > 0
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.alignment: Qt.AlignTop
                                group: (win.model.dashboardGroups || [])[0] || ({})
                                firstWeight: 1.15
                                colors: appColors
                                onOperated: operation => win.action(operation)
                            }
                        }

                        MobileTransactions {
                            visible: win.phoneTransactions
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            colors: appColors
                            dataModel: visible ? win.model : ({})
                            listing: visible ? win.filteredTransactions() : ({})
                            type: win.transactionType
                            query: win.transactionSearch
                            ready: workspace.ready
                            recordMenu: record => win.recordMenu("transaction", record)
                            filterControls: Component { TransactionFilters { compact: true } }
                            onSearchEdited: value => win.transactionSearch = value
                            onTypeSelected: value => win.transactionType = value
                            onCreateRequested: win.openEditor("transaction", "", "")
                            onMonthRequested: win.openMonthPicker()
                            onOperate: operation => win.action(operation)
                        }
                        ActionButton {
                            visible: win.phoneLayout && win.page === "transactions" && win.mobileTransactionTools
                            text: qsTr("Transactions")
                            onClicked: {
                                win.mobileTransactionTools = false
                                scroller.contentItem.contentY = scroller.contentItem.originY
                            }
                        }
                        TransactionFilters {
                            visible: win.page === "transactions" && !win.phoneTransactions
                        }
                        MobileReports {
                            visible: win.phoneReports
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            colors: appColors
                            report: visible ? win.reportResult : ({})
                            currency: win.model.currency || ""
                            filterControls: Component { ReportFilters { compact: true } }
                            onExportRequested: win.exportReport()
                            onEditTransaction: id => win.openEditor("transaction", id, "")
                        }
                        ReportFilters {
                            visible: win.page === "reports" && !win.phoneReports
                        }
                        MobileMenu {
                            visible: win.phoneMenu
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            colors: appColors
                            workplace: win.model.name || qsTr("Personal")
                            accountCount: win.model.activeAccountCount || 0
                            balance: win.model.dashboardSummary?.available || ""
                            connected: !!win.googleDrive?.account
                            onSwitchRequested: anchor => win.openWorkplaces(anchor)
                            onAccountsRequested: win.selectPage(3)
                            onSettingsRequested: win.selectPage(11)
                            onAllRequested: phonePages.open()
                            onLogoutRequested: win.confirmAction(qsTr("Log out of Google Drive?"),
                                qsTr("Ledger keeps its local records. Connect again to resume syncing."),
                                () => win.googleDrive.disconnectAccount())
                        }

                        GridLayout {
                            visible: win.page === "categories" && !win.phoneCategories
                            Layout.fillWidth: true
                            columns: win.phoneLayout ? 2 : 3
                            LedgerInput {
                                objectName: "categorySearch"
                                Layout.columnSpan: win.phoneLayout ? 2 : 1
                                Layout.fillWidth: true
                                placeholderText: win.showTags ? qsTr("Search tags") : qsTr("Search categories")
                                text: win.categorySearch
                                onTextEdited: win.categorySearch = text
                            }
                            ActionButton {
                                objectName: "showTagsButton"
                                text: win.showTags ? qsTr("Manage categories") : qsTr("Manage tags")
                                onClicked: {
                                    win.categorySearch = ""
                                    win.showTags = !win.showTags
                                }
                            }
                            PrimaryButton {
                                objectName: win.showTags ? "addTagButton" : "addCategoryButton"
                                text: win.showTags ? qsTr("Add tag") : qsTr("Add category")
                                enabled: workspace.ready
                                onClicked: win.openEditor(win.showTags ? "tag" : "category", "", "")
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
                                readonly property string recordKind: win.page === "categories" ? (win.showTags ? "tag" : "category")
                                                                   : index === 0 && win.page === "transactions" ? "transaction"
                                                                   : index === 0 && win.page === "accounts" ? "account" : ""
                                menuActions: recordKind ? record => win.recordMenu(recordKind, record) : null
                                selected: win.transactionSelection
                                colors: appColors
                                onOperated: operation => win.action(operation)
                                onToggled: (key, enabled) => win.selectRecord(key, enabled)
                            }
                        }

                        Surface {
                            visible: win.android && win.page === "settings"
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.topMargin: 7
                            implicitHeight: updateBody.implicitHeight + 32
                            legend: qsTr("App updates")

                            ColumnLayout {
                                id: updateBody
                                anchors.fill: parent
                                anchors.margins: 13
                                spacing: 6
                                PlainLabel {
                                    Layout.fillWidth: true
                                    text: qsTr("Installed version %1").arg(Qt.application.version)
                                    color: appColors.muted
                                    wrapMode: Text.WordWrap
                                }
                                PrimaryButton {
                                    objectName: "updateLedgerAndroid"
                                    text: qsTr("Update Ledger")
                                    Layout.preferredHeight: 44
                                    onClicked: {
                                        if (!Qt.openUrlExternally("https://github.com/voidstates/ledger/releases?q=tag%3Aandroid-v"))
                                            win.success(qsTr("Could not open the release page."))
                                    }
                                }
                            }
                        }
                        Loader {
                            active: win.page === "settings" && !!win.googleDrive && !workspace.workplace
                            visible: active
                            Layout.fillWidth: true
                            Layout.topMargin: 7
                            sourceComponent: GoogleDrivePanel { service: win.googleDrive; colors: appColors }
                        }
                        PlainLabel {
                            visible: win.page === "settings" && !!workspace.workplace
                            Layout.fillWidth: true
                            text: qsTr("Google Drive sync is available in the primary workplace.")
                            color: appColors.muted
                            wrapMode: Text.Wrap
                        }
                        Surface {
                            visible: win.page === "settings"
                            Layout.fillWidth: true
                            Layout.topMargin: 7
                            implicitHeight: settingsBody.implicitHeight + 32
                            legend: qsTr("Local data")

                            ColumnLayout {
                                id: settingsBody
                                anchors.fill: parent
                                anchors.margins: 13
                                spacing: 8
                                PlainLabel {
                                    Layout.fillWidth: true
                                    text: qsTr("This workspace is stored on this device.")
                                    color: appColors.muted
                                    wrapMode: Text.WordWrap
                                }
                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    ActionButton { objectName: "editLedgerPreferences"; text: qsTr("Edit preferences"); onClicked: win.openEditor("settings", "", "") }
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

                MobileNavigation {
                    visible: win.phoneLayout
                    Layout.fillWidth: true
                    colors: appColors
                    page: win.currentPage
                    onNavigate: index => win.selectPage(index)
                }
            }
        }
    }

    Drawer {
        id: phonePages
        objectName: "phoneNavigationDrawer"
        edge: win.rightToLeft ? Qt.RightEdge : Qt.LeftEdge
        width: Math.min(320, win.width - 48)
        height: win.contentItem.height
        y: win.contentItem.y
        dragMargin: 0
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        padding: 10
        background: Rectangle { color: appColors.canvas; border.color: appColors.edge }
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.54) }

        contentItem: ColumnLayout {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            RowLayout {
                Layout.fillWidth: true
                PlainLabel {
                    Layout.fillWidth: true
                    leftPadding: 9
                    text: win.title
                    font.pixelSize: 21
                    font.weight: Font.DemiBold
                }
                ActionButton {
                    Layout.preferredHeight: 44
                    Layout.preferredWidth: 44
                    text: "×"
                    Accessible.name: qsTr("Close")
                    onClicked: phonePages.close()
                }
            }
            ListView {
                Layout.fillHeight: true
                Layout.fillWidth: true
                clip: true
                model: win.pages.slice(0, win.menuPage)
                footer: ColumnLayout {
                    width: ListView.view.width
                    ActionButton {
                        Layout.fillWidth: true
                        text: qsTr("Notifications")
                        onClicked: { phonePages.close(); win.openEditor("notifications", "", "") }
                    }
                    ActionButton {
                        Layout.fillWidth: true
                        text: qsTr("Undo")
                        enabled: workspace.canUndo
                        onClicked: { phonePages.close(); if (workspace.undo()) win.success(qsTr("Change undone.")) }
                    }
                    ActionButton {
                        Layout.fillWidth: true
                        text: qsTr("Redo")
                        enabled: workspace.canRedo
                        onClicked: { phonePages.close(); if (workspace.redo()) win.success(qsTr("Change redone.")) }
                    }
                }
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                delegate: ItemDelegate {
                    id: phonePage
                    required property int index
                    required property var modelData
                    objectName: "phoneNav_" + modelData.key
                    width: ListView.view.width
                    height: 48
                    text: modelData.title
                    highlighted: index === win.currentPage
                    onClicked: {
                        win.selectPage(index)
                        phonePages.close()
                    }
                    contentItem: PlainLabel {
                        text: phonePage.text
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                        color: phonePage.highlighted ? appColors.accentText : appColors.ink
                    }
                    background: Rectangle {
                        color: phonePage.highlighted ? appColors.accent : phonePage.down ? appColors.down : "transparent"
                    }
                }
            }
        }
    }

    LedgerDatePicker {
        id: datePicker
        parent: Overlay.overlay
        colors: appColors
        today: win.model.today || ""
        rightToLeft: win.rightToLeft
    }

    Connections {
        target: workspace
        function onWorkplaceChanging() {
            win.transactionAccount = ""
            win.transactionSearch = ""
            win.categorySearch = ""
            win.transactionSelection = ({})
        }
    }
    WindowDialog {
        id: workplaceDialog
        title: qsTr("Add workplace")
        width: Math.min(345, win.width - 24)
        onOpened: workplaceName.forceActiveFocus()
        contentItem: ColumnLayout {
            LedgerInput {
                id: workplaceName
                Layout.fillWidth: true
                placeholderText: qsTr("Workplace name")
                maximumLength: 80
                onAccepted: if (text.trim() && workspace.createWorkplace(text)) workplaceDialog.accept()
            }
            PlainLabel {
                visible: !!workspace.error
                Layout.fillWidth: true
                text: workspace.error
                wrapMode: Text.Wrap
                color: appColors.negative
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                ActionButton { text: qsTr("Cancel"); onClicked: workplaceDialog.reject() }
                PrimaryButton {
                    text: qsTr("Create")
                    enabled: !!workplaceName.text.trim()
                    onClicked: if (workspace.createWorkplace(workplaceName.text)) workplaceDialog.accept()
                }
            }
        }
    }

    WindowDialog {
        id: planMonthDialog
        objectName: "mobileMonthPicker"
        title: qsTr("Choose month")
        width: Math.min(340, win.width - 24)
        onOpened: {
            if (!win.phoneLayout) {
                planMonthInput.forceActiveFocus()
                planMonthInput.selectAll()
            }
        }
        property bool editingNewPlan: false
        function stepMonth(step) {
            if (!planMonthInput.acceptableInput)
                return
            const parts = planMonthInput.text.split("-").map(Number)
            const month = parts[0] * 12 + parts[1] - 1 + step
            const year = Math.floor(month / 12)
            if (year > 0 && year <= 9999)
                planMonthInput.text = String(year).padStart(4, "0") + "-" + String(month % 12 + 1).padStart(2, "0")
        }
        onAccepted: {
            if (!planMonthInput.acceptableInput)
                return
            if (editingNewPlan)
                win.changeNewPlanMonth(planMonthInput.text)
            else
                workspace.selectMonth(planMonthInput.text)
        }
        contentItem: ColumnLayout {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            RowLayout {
                Layout.fillWidth: true
                MobileIconButton {
                    visible: win.phoneLayout
                    Layout.preferredWidth: 44
                    colors: appColors
                    glyph: "back"
                    text: qsTr("Previous month")
                    onClicked: planMonthDialog.stepMonth(-1)
                }
                LedgerInput {
                    id: planMonthInput
                    objectName: "planMonthInput"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    placeholderText: qsTr("Month (YYYY-MM)")
                    Accessible.name: placeholderText
                    validator: RegularExpressionValidator { regularExpression: /^(?!0000)[0-9]{4}-(0[1-9]|1[0-2])$/ }
                    onAccepted: if (acceptableInput) planMonthDialog.accept()
                }
                MobileIconButton {
                    visible: win.phoneLayout
                    Layout.preferredWidth: 44
                    colors: appColors
                    glyph: "next"
                    text: qsTr("Next month")
                    onClicked: planMonthDialog.stepMonth(1)
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                ActionButton { text: qsTr("Cancel"); onClicked: planMonthDialog.reject() }
                PrimaryButton {
                    text: qsTr("Choose month")
                    enabled: planMonthInput.acceptableInput
                    onClicked: planMonthDialog.accept()
                }
            }
        }
    }

    WindowDialog {
        id: quickCategoryDialog
        objectName: "quickCategoryDialog"
        property string categoryType: "Expense"
        width: Math.min(385, win.width - 24)
        title: categoryType === "Income" ? qsTr("Add income category") : qsTr("Add expense category")
        onOpened: quickCategoryName.forceActiveFocus()
        contentItem: ColumnLayout {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            LedgerInput {
                id: quickCategoryName
                objectName: "quickCategoryName"
                Layout.fillWidth: true
                placeholderText: qsTr("Category name")
                maximumLength: 100
                onAccepted: if (text.trim()) win.saveQuickCategory()
            }
            PlainLabel {
                Layout.fillWidth: true
                visible: !!workspace.error
                text: workspace.error
                wrapMode: Text.WordWrap
                color: appColors.negative
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                ActionButton { text: qsTr("Cancel"); onClicked: quickCategoryDialog.reject() }
                PrimaryButton {
                    text: qsTr("Add category")
                    enabled: !!quickCategoryName.text.trim()
                    onClicked: win.saveQuickCategory()
                }
            }
        }
    }

    WindowDialog {
        id: editDialog
        objectName: "financeEditor"
        readonly property bool planScreen: win.phoneLayout && win.mobileCreationKind === "newPlan"
        readonly property bool categoryScreen: win.phoneLayout && win.mobileCreationKind === "category"
        readonly property bool transactionSheet: win.phoneLayout && win.mobileCreationKind === "transaction"
        readonly property bool customScreen: planScreen || categoryScreen
        readonly property bool mobileEditor: customScreen || transactionSheet
        parent: Overlay.overlay
        anchors.centerIn: undefined
        x: (parent.width - width) / 2
        readonly property real contentTop: win.contentItem.mapToItem(parent, 0, 0).y
        readonly property real contentBottom: win.contentItem.mapToItem(parent, 0, win.contentItem.height).y
        // Android can report zero popup insets while the system bars still intercept touches.
        readonly property real mobileTop: Math.max(contentTop, win.topPadding, win.android ? 24 : 0)
        readonly property real mobileBottom: Math.min(contentBottom, parent.height - Math.max(win.bottomPadding, win.android ? 48 : 0))
        readonly property real availableMobileHeight: Math.max(0, mobileBottom - mobileTop)
        y: mobileEditor ? mobileBottom - height : (parent.height - height) / 2
        padding: mobileEditor ? (win.width < 350 ? 12 : 18) : 18
        width: mobileEditor ? parent.width
            : Math.min(["category", "tag", "planCreate", "planIncome"].includes(win.editorData.action) ? 520 : 650, win.width - 36)
        height: customScreen ? availableMobileHeight : transactionSheet ? Math.min(716, availableMobileHeight * 0.87)
            : Math.min(win.phoneLayout ? 730 : win.editorData.action === "tag" ? 230 : ["planCreate", "planIncome"].includes(win.editorData.action) ? 300
                       : win.editorData.action === "category" ? 405
                       : win.editorData.action === "transaction" && !win.showTransactionDetails
                           ? (["Repayment", "Transfer"].includes(win.fieldValues.type) ? 530 : 445)
                           : 695, Math.max(210, win.height - (win.phoneLayout ? 30 : 85)))
        title: win.editorData.action === "tag" ? (win.fieldValues.previous ? qsTr("Edit tag") : qsTr("Add tag"))
             : win.editorData.action === "planIncome" ? (win.fieldValues.id ? qsTr("Edit income") : qsTr("Add income"))
             : planScreen ? qsTr("New plan") : win.editorData.title || ""
        background: Rectangle {
            color: appColors.canvas
            border.color: editDialog.mobileEditor ? appColors.edge : appColors.accent
            border.width: editDialog.customScreen ? 0 : 2
        }
        header: Loader {
            sourceComponent: editDialog.mobileEditor ? mobileEditorHeader : standardEditorHeader
        }
        Component {
            id: standardEditorHeader
            PlainLabel {
                text: editDialog.title
                leftPadding: 18
                rightPadding: 18
                topPadding: 13
                bottomPadding: 8
                font.pixelSize: 18
                font.weight: Font.DemiBold
                color: appColors.accent
                elide: Text.ElideRight
            }
        }
        Component {
            id: mobileEditorHeader
            ColumnLayout {
                LayoutMirroring.enabled: win.rightToLeft
                LayoutMirroring.childrenInherit: true
                spacing: 5
                Rectangle {
                    visible: editDialog.transactionSheet
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 10
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 4
                    color: appColors.edge
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: editDialog.padding
                    Layout.topMargin: editDialog.transactionSheet ? 6 : 16
                    Layout.bottomMargin: 0
                    MobileIconButton {
                        visible: editDialog.customScreen
                        Layout.preferredWidth: 44
                        colors: appColors
                        glyph: "back"
                        text: qsTr("Back")
                        onClicked: win.cancelEditor()
                    }
                    MobilePageHeader {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        colors: appColors
                        title: editDialog.title
                        subtitle: editDialog.planScreen ? qsTr("Create a monthly plan")
                                  : editDialog.categoryScreen ? qsTr("New expense or income category") : ""
                    }
                    MobileIconButton {
                        visible: editDialog.transactionSheet
                        Layout.preferredWidth: 44
                        colors: appColors
                        glyph: "close"
                        text: qsTr("Close")
                        onClicked: win.cancelEditor()
                    }
                }
            }
        }
        closePolicy: Popup.NoAutoClose
        onOpened: {
            editorScroll.contentItem.contentY = editorScroll.contentItem.originY
            customEditorScroll.contentItem.contentY = customEditorScroll.contentItem.originY
            if (editDialog.mobileEditor)
                return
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
                visible: !editDialog.mobileEditor && text.length > 0
                text: win.editorData.detail || ""
                wrapMode: Text.WordWrap
                color: appColors.muted
            }
            FinanceCards {
                visible: win.forecastPreview.length > 0
                Layout.fillWidth: true
                metrics: win.forecastPreview
                colors: appColors
            }
            ScrollView {
                id: customEditorScroll
                visible: editDialog.customScreen
                Layout.fillHeight: true
                Layout.fillWidth: true
                contentWidth: availableWidth
                ScrollBar.vertical.policy: ScrollBar.AlwaysOff
                clip: true
                ColumnLayout {
                    width: customEditorScroll.availableWidth
                    MobilePlanForm {
                        id: newPlanForm
                        objectName: "mobileNewPlanForm"
                        visible: editDialog.planScreen
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        colors: appColors
                        currency: win.model.currency || "LKR"
                        values: visible ? win.fieldValues : ({})
                        copyOptions: visible ? win.editorChoices("copyFrom") : []
                        onChanged: (key, value) => win.setField(key, value)
                        onDraftChanged: win.dirty = true
                        onMonthRequested: win.openMonthPicker(true)
                    }
                    MobileCategoryForm {
                        objectName: "mobileNewCategoryForm"
                        visible: editDialog.categoryScreen
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        colors: appColors
                        values: visible ? win.fieldValues : ({})
                        currency: win.model.currency || "LKR"
                        iconOptions: visible ? win.editorChoices("icon") : []
                        colorOptions: visible ? win.editorChoices("color") : []
                        onChanged: (key, value) => win.setField(key, value)
                    }
                }
            }
            ScrollView {
                id: editorScroll
                visible: !editDialog.customScreen
                ScrollBar.vertical.policy: editDialog.transactionSheet ? ScrollBar.AlwaysOff : ScrollBar.AsNeeded
                Layout.fillHeight: true
                Layout.fillWidth: true
                contentWidth: availableWidth
                clip: true
                GridLayout {
                    id: editorFields
                    width: editorScroll.availableWidth
                    columns: (win.phoneLayout && !editDialog.transactionSheet) || win.editorData.action === "planCreate" ? 1 : 2
                    columnSpacing: 10
                    rowSpacing: 9
                    Repeater {
                        id: fieldRepeater
                        model: editDialog.customScreen ? [] : editDialog.transactionSheet
                            ? win.transactionFormFields(win.editorData.fields || []) : win.editorData.fields || []
                        delegate: ColumnLayout {
                            id: field
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.minimumWidth: 0
                            Layout.columnSpan: editDialog.transactionSheet
                                ? (["date", "time"].includes(modelData.key) ? 1 : 2)
                                : modelData.type === "notes" || modelData.type === "check"
                                               || modelData.key === "loan"
                                               || (modelData.key === "planGroup" && !win.fieldValues.planGroup) ? editorFields.columns : 1
                            visible: win.isVisible(modelData)
                                && !(editDialog.transactionSheet && modelData.key === "category" && win.fieldValues.type === "Transfer")
                            spacing: editDialog.transactionSheet ? 4 : 0
                            readonly property bool quickType: editDialog.transactionSheet && modelData.key === "type"
                            readonly property bool quickCategory: editDialog.transactionSheet && modelData.key === "category"
                            readonly property bool prominentAmount: editDialog.transactionSheet && modelData.key === "amount"
                            readonly property string label: modelData.planSelector === "entry" && win.fieldValues.type === "Income"
                                                            ? qsTr("Planned income") : modelData.label
                            function focusControl() {
                                if (fieldInput.visible)
                                    fieldInput.forceActiveFocus()
                                else if (fieldDate.visible)
                                    fieldDate.focusInput()
                                else if (fieldChoice.visible)
                                    fieldChoice.forceActiveFocus()
                            }
                            RowLayout {
                                visible: field.modelData.type !== "check" && !field.quickType
                                Layout.fillWidth: true
                                PlainLabel {
                                    Layout.fillWidth: true
                                    text: editDialog.transactionSheet && field.modelData.key === "time" ? qsTr("Time") : field.label
                                    font.capitalization: editDialog.transactionSheet ? Font.AllUppercase : Font.MixedCase
                                    wrapMode: Text.WordWrap
                                    color: appColors.muted
                                    font.pixelSize: 12
                                }
                                ActionButton {
                                    visible: editDialog.transactionSheet && field.modelData.key === "name"
                                    text: win.showTransactionDetails ? qsTr("Hide details") : qsTr("More details")
                                    implicitHeight: 30
                                    font.pixelSize: 11
                                    onClicked: win.showTransactionDetails = !win.showTransactionDetails
                                }
                                ActionButton {
                                    visible: field.modelData.key === "category"
                                    objectName: visible ? "quickAddCategory" : ""
                                    text: qsTr("Add category")
                                    font.pixelSize: 11
                                    onClicked: {
                                        quickCategoryDialog.categoryType = win.categoryTypeFor(field.modelData, win.fieldValues) || "Expense"
                                        quickCategoryName.clear()
                                        quickCategoryDialog.open()
                                    }
                                }
                            }
                            MobileFormChoices {
                                visible: field.quickType
                                Layout.fillWidth: true
                                colors: appColors
                                value: win.fieldValues.type || "Expense"
                                options: [{value:"Expense",label:qsTr("Expense")},{value:"Income",label:qsTr("Income")},
                                          {value:"Transfer",label:qsTr("Transfer")}]
                                onSelected: value => win.setField("type", value)
                            }
                            GridLayout {
                                visible: field.quickCategory
                                Layout.fillWidth: true
                                columns: 3
                                Repeater {
                                    model: field.quickCategory
                                        ? fieldChoice.options.filter(choice => !!choice.value).slice(0, 5)
                                            .concat([{value:"",label:qsTr("All categories")}])
                                        : []
                                    delegate: ActionButton {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        Layout.minimumWidth: 0
                                        Layout.preferredHeight: 39
                                        font.pixelSize: 11
                                        text: modelData.label
                                        Accessible.name: text
                                        emphasized: modelData.value ? win.fieldValues.category === modelData.value : win.allTransactionCategories
                                        Accessible.selected: emphasized
                                        contentItem: PlainLabel {
                                            text: parent.text
                                            color: parent.emphasized ? appColors.accentText : appColors.ink
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                            verticalAlignment: Text.AlignVCenter
                                            horizontalAlignment: Text.AlignHCenter
                                        }
                                        onClicked: {
                                            if (modelData.value)
                                                win.setField("category", modelData.value)
                                            else
                                                win.allTransactionCategories = !win.allTransactionCategories
                                        }
                                    }
                                }
                            }
                            LedgerInput {
                                id: fieldInput
                                objectName: field.modelData.type === "date" ? "" : "financeField_" + field.modelData.key
                                visible: !["check","selection","notes","date"].includes(field.modelData.type)
                                Layout.fillWidth: true
                                text: String(win.fieldValues[field.modelData.key] ?? "")
                                Accessible.name: field.modelData.label
                                Layout.preferredHeight: field.prominentAmount ? 59 : implicitHeight
                                font.pixelSize: field.prominentAmount ? 24 : 14
                                horizontalAlignment: field.prominentAmount ? Text.AlignRight : Text.AlignLeft
                                leftPadding: field.prominentAmount ? 55 : 9
                                rightPadding: 10
                                color: !field.prominentAmount ? appColors.ink : win.fieldValues.type === "Expense" ? appColors.negative
                                    : win.fieldValues.type === "Income" ? appColors.positive : appColors.ink
                                placeholderText: text.length ? "" : field.prominentAmount ? "0.00"
                                    : editDialog.transactionSheet && field.modelData.key === "time" ? "HH:MM" : ""
                                PlainLabel {
                                    visible: field.prominentAmount
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: appColors.muted
                                    text: win.editorChoices("account").find(option => option.value === win.fieldValues.account)?.currency
                                          || win.model.currency || "LKR"
                                }
                                inputMethodHints: ["amount","number"].includes(field.modelData.type) ? Qt.ImhFormattedNumbersOnly : Qt.ImhNone
                                onTextEdited: win.setField(field.modelData.key, text)
                            }
                            LedgerDateField {
                                id: fieldDate
                                visible: field.modelData.type === "date"
                                Layout.fillWidth: true
                                fieldName: visible ? "financeField_" + field.modelData.key : ""
                                fieldLabel: field.modelData.label
                                value: String(win.fieldValues[field.modelData.key] ?? "")
                                placeholder: value ? "" : qsTr("YYYY-MM-DD")
                                clearable: !field.modelData.required
                                onDateEdited: value => win.setField(field.modelData.key, value)
                            }
                            LedgerSelect {
                                id: fieldChoice
                                objectName: "financeChoice_" + field.modelData.key
                                visible: field.modelData.type === "selection"
                                    && (!field.quickType || win.showTransactionDetails || !["Expense", "Income", "Transfer"].includes(win.fieldValues.type))
                                    && (!field.quickCategory || win.allTransactionCategories || (!!win.fieldValues.category
                                        && !options.filter(choice => !!choice.value).slice(0, 5).some(choice => choice.value === win.fieldValues.category)))
                                Layout.fillWidth: true
                                Accessible.name: field.label
                                readonly property var options: win.fieldOptions(field.modelData, win.fieldValues)
                                model: options
                                textRole: "label"
                                valueRole: "value"
                                currentIndex: Math.max(0, options.findIndex(choice => choice.value === String(win.fieldValues[field.modelData.key] ?? "")))
                                onActivated: win.setField(field.modelData.key, currentValue)
                            }
                            PlainLabel {
                                visible: field.modelData.key === "loan" && !win.fieldValues.id && !!win.fieldValues.loan
                                         && !fieldChoice.options.some(option => option.value === win.fieldValues.loan && (option.from || option.to))
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                color: appColors.muted
                                font.pixelSize: 12
                                text: qsTr("Link an active account to this loan in Loans & Debts before recording a repayment.")
                            }
                            LedgerSelect {
                                id: savedTagsSelect
                                visible: field.modelData.key === "tags" && (win.model.tagChoices || []).length > 0
                                Layout.fillWidth: true
                                model: [qsTr("Use a saved tag")].concat(win.model.tagChoices || [])
                                currentIndex: 0
                                onActivated: index => {
                                    if (index > 0) {
                                        const tag = currentText
                                        const selected = String(win.fieldValues.tags ?? "").split(",").map(name => name.trim()).filter(Boolean)
                                        if (selected.length >= 20 && !selected.includes(tag))
                                            win.success(qsTr("A transaction can have up to 20 tags."))
                                        else if (!selected.includes(tag))
                                            win.setField("tags", selected.concat([tag]).join(", "))
                                        currentIndex = 0
                                    }
                                }
                            }
                            CheckBox {
                                visible: field.modelData.type === "check"
                                Layout.fillWidth: true
                                text: field.modelData.label
                                checked: !!win.fieldValues[field.modelData.key]
                                onToggled: win.setField(field.modelData.key, checked)
                            }
                            LedgerNotes {
                                visible: field.modelData.type === "notes"
                                Layout.fillWidth: true
                                Layout.preferredHeight: editDialog.transactionSheet ? 48 : 75
                                placeholderText: editDialog.transactionSheet && !text.length ? qsTr("Optional note") : ""
                                text: String(win.fieldValues[field.modelData.key] ?? "")
                                Accessible.name: field.modelData.label
                                wrapMode: TextEdit.Wrap
                                    onTextChanged: if (activeFocus) win.setField(field.modelData.key, text)
                            }
                        }
                    }
                }
            }
            ActionButton {
                visible: win.editorData.action === "transaction" && !editDialog.transactionSheet
                objectName: "transactionDetailsButton"
                text: win.showTransactionDetails ? qsTr("Hide details") : qsTr("More details")
                onClicked: win.showTransactionDetails = !win.showTransactionDetails
            }
            GridLayout {
                Layout.fillWidth: true
                columns: win.phoneLayout ? 2 : 3
                visible: win.editorData.action === "transaction" && win.showTransactionDetails
                PlainLabel {
                    Layout.fillWidth: true
                    Layout.columnSpan: win.phoneLayout ? 2 : 1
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
                        implicitWidth: 216
                        y: attachmentButton.height
                        background: LedgerFrame { colors: appColors }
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
                color: workspace.error ? appColors.negative : appColors.muted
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
                Item { visible: !editDialog.mobileEditor; Layout.fillWidth: true }
                ActionButton {
                    visible: !editDialog.transactionSheet
                    Layout.fillWidth: editDialog.customScreen
                    Layout.preferredWidth: editDialog.customScreen ? 2 : implicitWidth
                    Layout.preferredHeight: editDialog.customScreen ? 48 : implicitHeight
                    text: qsTr("Cancel")
                    onClicked: win.cancelEditor()
                }
                PrimaryButton {
                    objectName: "saveFinanceEditor"
                    Layout.fillWidth: editDialog.mobileEditor
                    Layout.preferredWidth: editDialog.mobileEditor ? 3 : implicitWidth
                    Layout.preferredHeight: editDialog.mobileEditor ? 48 : implicitHeight
                    topInset: editDialog.mobileEditor ? 0 : 6
                    bottomInset: editDialog.mobileEditor ? 0 : 6
                    text: editDialog.transactionSheet ? qsTr("Save transaction")
                        : editDialog.planScreen ? qsTr("Create plan") : editDialog.categoryScreen ? qsTr("Add category")
                        : win.editorData.label || qsTr("Save")
                    onClicked: win.saveEditor()
                }
            }
        }
        Shortcut { sequence: "Ctrl+S"; enabled: editDialog.opened && !confirm.opened && !quickCategoryDialog.opened && !datePicker.visible; onActivated: win.saveEditor() }
        Shortcut { sequence: "Escape"; enabled: editDialog.opened && !confirm.opened && !quickCategoryDialog.opened && !datePicker.visible; onActivated: win.cancelEditor() }
    }

    WindowDialog {
        id: confirm
        objectName: "financeConfirmation"
        property string description: ""
        width: Math.min(430, win.width - 24)
        closePolicy: Popup.CloseOnEscape
        contentItem: ColumnLayout {
            PlainLabel { Layout.fillWidth: true; text: confirm.description; wrapMode: Text.WordWrap }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                ActionButton { text: qsTr("Cancel"); onClicked: confirm.reject() }
                PrimaryButton { objectName: "confirmFinanceAction"; text: qsTr("Confirm"); onClicked: confirm.accept() }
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
                colors: appColors
                onOperated: operation => win.action(operation)
            }
        }
    }

    WindowDialog {
        id: help
        title: qsTr("Keyboard shortcuts")
        width: Math.min(445, win.width - 36)
        contentItem: ColumnLayout {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            Repeater {
                model: [
                    ["Ctrl+N",qsTr("Add transaction")],["Ctrl+P",qsTr("Open monthly plan")],["Ctrl+I",qsTr("Add a commitment")],["Ctrl+B",qsTr("Budgets")],
                    ["Ctrl+Shift+C",qsTr("Add category")],["Ctrl+S",qsTr("Save record")],["Ctrl+Z / Ctrl+Shift+Z",qsTr("Undo or redo a change")],["Ctrl+Q / Ctrl+W",qsTr("Close Ledger")],["F1",qsTr("Shortcuts")]
                ]
                delegate: RowLayout {
                    required property var modelData
                    PlainLabel { Layout.preferredWidth: 188; text: modelData[0]; color: appColors.accent }
                    PlainLabel { Layout.fillWidth: true; text: modelData[1]; wrapMode: Text.WordWrap }
                }
            }
            ActionButton { text: qsTr("Close"); Layout.alignment: Qt.AlignRight; onClicked: help.close() }
        }
    }
}
