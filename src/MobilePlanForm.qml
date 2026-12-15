import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: form
    required property LedgerPalette colors
    required property string currency
    required property var values
    required property var copyOptions
    property var income: []
    property var expenses: []
    property string expenseType: "Fixed"
    property string incomeError: ""
    property string expenseError: ""
    signal changed(string key, var value)
    signal monthRequested()
    signal draftChanged()
    spacing: 13

    function reset() {
        income = []
        expenses = []
        expenseType = "Fixed"
        incomeName.value = ""
        incomeAmount.value = ""
        expenseName.value = ""
        expenseAmount.value = ""
        expenseDay.value = ""
        incomeError = ""
        expenseError = ""
    }
    function stage(isIncome) {
        const name = isIncome ? incomeName.value.trim() : expenseName.value.trim()
        const amount = isIncome ? incomeAmount.value.trim() : expenseAmount.value.trim()
        const day = isIncome ? "" : expenseDay.value.trim()
        if (!name || !amount) {
            const message = qsTr("Enter a name and amount.")
            if (isIncome)
                incomeError = message
            else
                expenseError = message
            return false
        }
        if (isIncome) {
            income = income.concat([{name: name, amount: amount}])
            incomeName.value = ""
            incomeAmount.value = ""
            incomeError = ""
        } else {
            expenses = expenses.concat([{name: name, amount: amount, type: expenseType, day: day}])
            expenseName.value = ""
            expenseAmount.value = ""
            expenseDay.value = ""
            expenseError = ""
        }
        draftChanged()
        return true
    }
    function payload() {
        if ((incomeName.value.trim() || incomeAmount.value.trim()) && !stage(true))
            return null
        if ((expenseName.value.trim() || expenseAmount.value.trim() || expenseDay.value.trim()) && !stage(false))
            return null
        return {income: income, expenses: expenses, blank: !values.copyFrom}
    }

    component FormLabel: Label {
        Layout.fillWidth: true
        color: form.colors.muted
        font.family: form.colors.family
        font.pixelSize: 11
        font.capitalization: Font.AllUppercase
        wrapMode: Text.WordWrap
    }
    component FormButton: LedgerButton {
        Layout.fillWidth: true
        Layout.preferredHeight: 43
        topInset: 0
        bottomInset: 0
        colors: form.colors
    }
    component StagedRow: RowLayout {
        required property string name
        required property string amount
        signal removed()
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: parent.name
            font.family: form.colors.family
            color: form.colors.ink
            textFormat: Text.PlainText
            elide: Text.ElideRight
        }
        Label {
            text: parent.amount
            font.family: form.colors.family
            color: form.colors.muted
            textFormat: Text.PlainText
        }
        MobileIconButton {
            colors: form.colors
            glyph: "close"
            text: qsTr("Remove %1").arg(parent.name)
            Layout.preferredWidth: 40
            onClicked: parent.removed()
        }
    }

    MobileSection {
        Layout.fillWidth: true
        colors: form.colors
        legend: qsTr("Details")
        legendGlyph: "list"
        MobileFormField {
            Layout.fillWidth: true
            colors: form.colors
            label: qsTr("Plan name")
            fieldName: "mobileNewPlanName"
            hint: qsTr("e.g. January plan")
            value: form.values.name || ""
            onEdited: value => form.changed("name", value)
        }
        FormLabel { text: qsTr("Month") }
        FormButton {
            objectName: "mobileNewPlanMonth"
            text: form.values.month ? Qt.formatDate(new Date(form.values.month + "-01T12:00:00"), "MMMM yyyy") + "  ⌄" : ""
            Accessible.name: qsTr("Choose month")
            onClicked: form.monthRequested()
        }
        FormLabel { text: qsTr("Start from") }
        MobileFormChoices {
            Layout.fillWidth: true
            colors: form.colors
            value: form.values.copyFrom || ""
            options: {
                const previous = new Date((form.values.month || "2000-01") + "-01T12:00:00")
                previous.setMonth(previous.getMonth() - 1)
                return [
                    {value:"",label:qsTr("Blank")},
                    {value:form.values.copyFrom || form.copyOptions[1]?.value || "unavailable",
                     label:qsTr("Copy %1").arg(Qt.formatDate(previous, "MMMM")),
                     enabled:form.copyOptions.length > 1}
                ]
            }
            onSelected: value => form.changed("copyFrom", value)
        }
        ComboBox {
            visible: !!form.values.copyFrom && form.copyOptions.length > 2
            Layout.fillWidth: true
            model: form.copyOptions.slice(1)
            textRole: "label"
            valueRole: "value"
            currentIndex: indexOfValue(form.values.copyFrom || "")
            Accessible.name: qsTr("Copy from previous month")
            onActivated: form.changed("copyFrom", currentValue)
        }
    }
    MobileSection {
        Layout.fillWidth: true
        colors: form.colors
        legend: qsTr("Expected income")
        legendGlyph: "trend"
        Repeater {
            model: form.income
            delegate: StagedRow {
                required property int index
                required property var modelData
                name: modelData.name
                amount: modelData.amount
                onRemoved: { form.income = form.income.filter((entry, at) => at !== index); form.draftChanged() }
            }
        }
        MobileFormField {
            id: incomeName
            Layout.fillWidth: true
            colors: form.colors
            label: qsTr("Income source")
            fieldName: "mobileNewPlanIncomeName"
            hint: qsTr("e.g. Salary")
            onEdited: form.draftChanged()
        }
        MobileFormField {
            id: incomeAmount
            Layout.fillWidth: true
            colors: form.colors
            label: qsTr("Amount (%1)").arg(form.currency)
            fieldName: "mobileNewPlanIncomeAmount"
            hint: "0.00"
            inputHints: Qt.ImhFormattedNumbersOnly
            onEdited: form.draftChanged()
        }
        FormLabel { visible: !!text; text: form.incomeError; color: form.colors.negative }
        FormButton { text: "+ " + qsTr("Add income"); onClicked: form.stage(true) }
    }
    MobileSection {
        Layout.fillWidth: true
        colors: form.colors
        legend: qsTr("Expected expenses")
        legendGlyph: "trend"
        Repeater {
            model: form.expenses
            delegate: StagedRow {
                required property int index
                required property var modelData
                name: modelData.name
                amount: modelData.amount
                onRemoved: { form.expenses = form.expenses.filter((entry, at) => at !== index); form.draftChanged() }
            }
        }
        FormLabel { text: qsTr("Type") }
        MobileFormChoices {
            Layout.fillWidth: true
            colors: form.colors
            value: form.expenseType
            options: [{value:"Fixed",label:qsTr("Fixed")},{value:"One-time",label:qsTr("One-time")}]
            onSelected: value => { form.expenseType = value; form.draftChanged() }
        }
        MobileFormField {
            id: expenseName
            Layout.fillWidth: true
            colors: form.colors
            label: qsTr("Name")
            fieldName: "mobileNewPlanExpenseName"
            hint: qsTr("e.g. Rent")
            onEdited: form.draftChanged()
        }
        RowLayout {
            Layout.fillWidth: true
            MobileFormField {
                id: expenseAmount
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                colors: form.colors
                label: qsTr("Amount (%1)").arg(form.currency)
                fieldName: "mobileNewPlanExpenseAmount"
                hint: "0.00"
                inputHints: Qt.ImhFormattedNumbersOnly
                onEdited: form.draftChanged()
            }
            MobileFormField {
                id: expenseDay
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                colors: form.colors
                label: qsTr("Due day")
                fieldName: "mobileNewPlanExpenseDay"
                hint: qsTr("1–31")
                inputHints: Qt.ImhDigitsOnly
                onEdited: form.draftChanged()
            }
        }
        FormLabel { visible: !!text; text: form.expenseError; color: form.colors.negative }
        FormButton { text: "+ " + qsTr("Add expense"); onClicked: form.stage(false) }
    }
}
