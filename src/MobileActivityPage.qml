import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: activity
    required property var app
    readonly property bool accounts: app.page === 3
    readonly property var records: app.visibleRecords()
    spacing: app.mobile ? 10 : 16
    LedgerTabs {
        Layout.fillWidth: true
        app: activity.app
        items: [
            {
                page: 1,
                label: qsTr("Transactions")
            },
            {
                page: 3,
                label: qsTr("Accounts")
            }
        ]
    }

    Flow {
        Layout.fillWidth: true
        spacing: 8
        LedgerButton {
            text: activity.accounts ? qsTr("Add account") : qsTr("Add transaction")
            fill: LedgerStyle.ink
            onClicked: activity.app.openEditor(activity.accounts ? "accounts" : "transactions", {})
        }
        LedgerButton {
            text: qsTr("Transfer")
            fill: LedgerStyle.card
            onClicked: activity.app.openEditor("transactions", {
                type: "transfer"
            })
        }
        LedgerButton {
            text: qsTr("Import CSV")
            fill: LedgerStyle.card
            onClicked: activity.app.openFile("import")
        }
        LedgerButton {
            text: qsTr("Export CSV")
            fill: LedgerStyle.card
            onClicked: activity.app.openFile("export")
        }
    }
    LedgerField {
        objectName: "activitySearch"
        Layout.fillWidth: true
        placeholderText: qsTr("Search names or tags…")
        text: activity.app.search
        onTextEdited: activity.app.search = text
        Accessible.name: qsTr("Search transactions and accounts")
    }
    RowLayout {
        Layout.fillWidth: true
        LedgerLabel {
            text: activity.accounts ? qsTr("Your accounts") : qsTr("Your transactions")
            font.pixelSize: 21
            font.weight: Font.ExtraBold
            Layout.fillWidth: true
        }
        LedgerBadge {
            text: qsTr("Records: %1").arg(activity.app.count(activity.records.length))
            tint: LedgerStyle.surface
        }
    }
    Repeater {
        model: activity.records
        delegate: LedgerRecord {
            required property var modelData
            Layout.fillWidth: true
            app: activity.app
            table: activity.accounts ? "accounts" : "transactions"
            record: modelData
        }
    }
    LedgerEmpty {
        visible: activity.records.length === 0
        Layout.fillWidth: true
        icon: activity.accounts ? "coin" : "search"
        title: activity.app.search ? qsTr("Nothing matches yet.") : activity.accounts ? qsTr("Give your money a home.") : qsTr("Your story starts here.")
        detail: activity.app.search ? qsTr("Try another name or tag, or clear the search.") : activity.accounts ? qsTr("Add a bank account, savings account, or cash wallet.") : qsTr("Record income, an expense, or a transfer. Your data stays local, with optional device sync.")
        action: activity.app.search ? qsTr("Clear search") : activity.accounts || backend.data.accounts.length === 0 ? qsTr("Add account") : qsTr("Add transaction")
        onTriggered: activity.app.search ? activity.app.search = "" : activity.app.openEditor(activity.accounts || backend.data.accounts.length === 0 ? "accounts" : "transactions", {})
    }
    LedgerLabel {
        text: activity.accounts ? qsTr("Balances use each account's currency. Opening balances and posted transactions are included; future transactions are excluded.") : qsTr("Transfers move money between two accounts in the same currency. CSV uses the existing Ledger format and account/category IDs.")
        font.pixelSize: 11
        color: LedgerStyle.muted
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
}
