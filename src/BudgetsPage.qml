import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: budgets
    required property var app
    readonly property string table: app.page === 6 ? "goals" : app.page === 7 ? "bills" : app.page === 8 ? "debts" : "budgets"
    readonly property bool inlineCount: app.tinyWindow && (table === "bills" || table === "goals")
    readonly property var records: app.visibleRecords()
    readonly property int overCount: backend.summary.budgets.filter(r => r.spent > r.amount).length
    readonly property real limits: backend.summary.budgets.reduce((sum, r) => sum + r.amount, 0)
    spacing: app.mobile ? 10 : 16
    LedgerTabs {
        Layout.fillWidth: true
        app: budgets.app
        items: [
            {
                page: 5,
                label: qsTr("Budgets")
            },
            {
                page: 6,
                label: qsTr("Savings goals")
            },
            {
                page: 7,
                label: qsTr("Bills & subscriptions")
            },
            {
                page: 8,
                label: qsTr("Loans & debts")
            }
        ]
    }
    LedgerCard {
        visible: !budgets.app.tinyWindow
        Layout.fillWidth: true
        implicitHeight: budgets.app.shortWindow ? (budgets.app.mobile ? 140 : 120) : (budgets.app.mobile ? 190 : 180)
        color: budgets.table === "goals" ? LedgerStyle.pink : budgets.table === "bills" ? LedgerStyle.blue : budgets.table === "debts" ? LedgerStyle.butter : LedgerStyle.mint
        LedgerMascot {
            pose: budgets.table === "bills" ? "calendar" : "jar"
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: budgets.app.shortWindow ? 120 : (budgets.app.mobile ? 135 : 190)
            height: budgets.app.shortWindow ? 115 : (budgets.app.mobile ? 130 : 175)
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: budgets.app.shortWindow ? 18 : 24
            spacing: 10
            LedgerLabel {
                visible: !budgets.app.shortWindow
                text: qsTr("SMALL HABITS, BIG POSSIBILITIES")
                font.pixelSize: 9
                font.weight: Font.ExtraBold
                font.letterSpacing: 1.1
                Layout.maximumWidth: parent.width * 0.62
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            LedgerLabel {
                text: budgets.table === "goals" ? qsTr("Save for your\nsomeday.") : budgets.table === "bills" ? qsTr("Fewer surprises.\nMore peace of mind.") : budgets.table === "debts" ? qsTr("A little closer\nto debt-free.") : qsTr("A little structure.\nA lot more freedom.")
                font.pixelSize: budgets.app.shortWindow ? 24 : (budgets.app.mobile ? 26 : 30)
                font.weight: Font.ExtraBold
                Layout.maximumWidth: parent.width * 0.68
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Item {
                Layout.fillHeight: true
            }
        }
    }
    GridLayout {
        visible: !budgets.inlineCount
        Layout.fillWidth: true
        columns: budgets.width > 700 ? 3 : 2
        rowSpacing: budgets.spacing
        columnSpacing: budgets.spacing
        LedgerStat {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            visible: budgets.table === "budgets"
            label: qsTr("Monthly limits")
            value: budgets.app.money(budgets.limits)
            icon: "jar"
        }
        LedgerStat {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            visible: budgets.table === "budgets"
            label: qsTr("Over-budget limits")
            value: budgets.app.count(budgets.overCount)
            icon: budgets.overCount ? "warning" : "check"
            color: budgets.overCount ? LedgerStyle.pink : LedgerStyle.mint
        }
        LedgerStat {
            visible: budgets.table !== "budgets" || !budgets.app.mobile
            Layout.columnSpan: budgets.table !== "budgets" && budgets.width <= 700 ? 2 : 1
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            label: budgets.table === "debts" ? qsTr("Outstanding debt") : qsTr("Records in this view")
            value: budgets.table === "debts" ? budgets.app.money(backend.summary.debt) : budgets.app.count(budgets.records.length)
            icon: budgets.table === "debts" ? "loan" : "calendar"
        }
    }
    RowLayout {
        Layout.fillWidth: true
        LedgerLabel {
            text: budgets.app.pages[budgets.app.page]
            font.pixelSize: 21
            font.weight: Font.ExtraBold
            Layout.fillWidth: true
        }
        LedgerBadge {
            visible: budgets.inlineCount
            text: qsTr("Records: %1").arg(budgets.app.count(budgets.records.length))
            tint: LedgerStyle.blue
        }
        LedgerButton {
            text: qsTr("Add item")
            fill: LedgerStyle.yellow
            onClicked: budgets.app.openEditor(budgets.table, {})
        }
    }
    LedgerField {
        Layout.fillWidth: true
        placeholderText: qsTr("Search names or tags…")
        text: budgets.app.search
        onTextEdited: budgets.app.search = text
        Accessible.name: qsTr("Search budgets, goals, bills, and debts")
    }
    Repeater {
        model: budgets.records
        delegate: LedgerRecord {
            required property var modelData
            app: budgets.app
            table: budgets.table
            record: modelData
            Layout.fillWidth: true
        }
    }
    LedgerEmpty {
        visible: budgets.records.length === 0
        Layout.fillWidth: true
        pose: budgets.table === "bills" ? "calendar" : "jar"
        title: budgets.app.search ? qsTr("Nothing matches yet.") : budgets.table === "goals" ? qsTr("What are you dreaming of?") : budgets.table === "bills" ? qsTr("Keep the regular things in sight.") : budgets.table === "debts" ? qsTr("Every repayment is a step forward.") : qsTr("Give every category a little guidance.")
        detail: budgets.app.search ? qsTr("Try another name or tag, or clear the search.") : budgets.table === "goals" ? qsTr("Name a goal, set a target, and track your savings along the way.") : budgets.table === "bills" ? qsTr("Keep one-time bills, subscriptions, and recurring due dates together.") : budgets.table === "debts" ? qsTr("Track what you owe and the repayments you have recorded.") : qsTr("Set a monthly category limit. Real spending updates its progress automatically.")
        action: budgets.app.search ? qsTr("Clear search") : qsTr("Add item")
        onTriggered: budgets.app.search ? budgets.app.search = "" : budgets.app.openEditor(budgets.table, {})
    }
    LedgerLabel {
        text: budgets.table === "goals" ? qsTr("Goals track progress manually. They do not create an account or move money.") : budgets.table === "bills" ? qsTr("Record payment adds a local expense and advances a recurring due date. No money is sent.") : budgets.table === "debts" ? qsTr("Remaining debt reduces net worth in the selected currency. Repayment progress is entered manually.") : qsTr("Category limits use direct category assignments in the selected month and currency. Over-budget amounts are labelled explicitly.")
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        font.pixelSize: 11
        color: LedgerStyle.muted
    }
}
