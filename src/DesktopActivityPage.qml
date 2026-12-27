import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: activity
    required property var app
    readonly property bool accounts: app.page === 3
    property int kind: 0
    property string accountFilter: ""
    readonly property var records: app.visibleRecords().filter(r => accounts || ((!kind || r.type === ["", "income", "expense", "transfer"][kind]) && (!accountFilter || r.account === accountFilter || r.destination === accountFilter))).slice().sort((a, b) => (b.date || "").localeCompare(a.date || ""))
    readonly property var allTransactions: backend.data.transactions.filter(t => t.date.slice(0, 7) === backend.month)
    readonly property var days: [...new Set(records.map(r => r.date))]
    readonly property var currencies: [...new Set(backend.data.accounts.map(a => a.currency))]
    readonly property var topCategories: backend.summary.breakdown.slice().sort((a, b) => b.amount - a.amount).slice(0, 4)
    function balanceFor(code) {
        return backend.summary.accounts.filter(a => a.currency === code).reduce((s, a) => s + a.balance, 0);
    }
    spacing: 24
    GridLayout {
        Layout.fillWidth: true
        columns: activity.width > 850 ? 2 : 1
        rowSpacing: 16
        columnSpacing: 16
        DesktopHero {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: activity.accounts ? 5 : 4
            implicitHeight: 190
            label: activity.accounts ? qsTr("Net worth") : qsTr("Net cash flow")
            badge: activity.accounts ? qsTr("%1 accounts").arg(activity.app.count(backend.data.accounts.length)) : qsTr("%1 entries").arg(activity.app.count(activity.allTransactions.length))
            value: activity.app.money(activity.accounts ? backend.summary.netWorth : backend.summary.net)
            subtitle: activity.accounts ? qsTr("Selected currency · %1").arg(backend.currency) : qsTr("%1 · All %2 accounts").arg(backend.month).arg(backend.currency)
        }
        GridLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: activity.accounts ? 7 : 8
            columns: 3
            columnSpacing: 16
            rowSpacing: 16
            Repeater {
                model: activity.accounts ? [
                    {
                        label: activity.currencies[0] || backend.currency,
                        value: activity.app.money(activity.balanceFor(activity.currencies[0] || backend.currency), activity.currencies[0] || backend.currency),
                        icon: "card"
                    },
                    {
                        label: activity.currencies[1] || qsTr("Savings goals"),
                        value: activity.currencies[1] ? activity.app.money(activity.balanceFor(activity.currencies[1]), activity.currencies[1]) : activity.app.count(backend.data.goals.length),
                        icon: "savings"
                    },
                    {
                        label: qsTr("Currencies"),
                        value: activity.app.count(activity.currencies.length),
                        icon: "exchange"
                    }
                ] : [
                    {
                        label: qsTr("Inflow"),
                        value: activity.app.money(backend.summary.income),
                        icon: "income"
                    },
                    {
                        label: qsTr("Outflow"),
                        value: activity.app.money(backend.summary.expense),
                        icon: "expense"
                    },
                    {
                        label: qsTr("Transfers"),
                        value: activity.app.money(activity.allTransactions.filter(t => t.type === "transfer" && activity.app.currencyFor({
                                account: t.account
                            }) === backend.currency).reduce((s, t) => s + t.amount, 0)),
                        icon: "transfer"
                    }
                ]
                delegate: DesktopMetric {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    implicitHeight: 190
                    vertical: true
                    label: modelData.label
                    value: modelData.value
                    symbol: modelData.icon
                }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: activity.width > 850 ? 2 : 1
        rowSpacing: 16
        columnSpacing: 16
        DesktopPanel {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: activity.accounts ? 7 : 8
            RowLayout {
                Layout.fillWidth: true
                LedgerLabel {
                    visible: activity.accounts
                    text: qsTr("Your accounts")
                    font.pixelSize: 18
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                }
                DesktopSegment {
                    visible: !activity.accounts
                    options: [qsTr("All"), qsTr("Income"), qsTr("Expenses"), qsTr("Transfers")]
                    currentIndex: activity.kind
                    onSelected: function (index) {
                        activity.kind = index;
                    }
                }
                Item {
                    visible: !activity.accounts
                    Layout.fillWidth: true
                }
                DesktopIconButton {
                    visible: !activity.accounts
                    symbol: "tune"
                    fill: LedgerStyle.surface
                    ink: LedgerStyle.ink
                    accessibleLabel: qsTr("Filter transactions")
                    onClicked: filterPopup.open()
                }
            }
            LedgerField {
                objectName: "activitySearch"
                Layout.fillWidth: true
                implicitHeight: 44
                Layout.minimumHeight: 44
                placeholderText: activity.accounts ? qsTr("Search accounts…") : qsTr("Search transactions…")
                text: activity.app.search
                onTextEdited: activity.app.search = text
                Accessible.name: qsTr("Search transactions and accounts")
            }
            Repeater {
                model: activity.accounts ? activity.records : []
                delegate: DesktopRecord {
                    required property var modelData
                    Layout.fillWidth: true
                    app: activity.app
                    record: modelData
                    table: "accounts"
                }
            }
            Repeater {
                model: activity.accounts ? [] : activity.days
                delegate: ColumnLayout {
                    id: day
                    required property string modelData
                    Layout.fillWidth: true
                    spacing: 10
                    LedgerAmount {
                        text: day.modelData
                        color: LedgerStyle.muted
                        font.pixelSize: 10
                    }
                    Repeater {
                        model: activity.records.filter(t => t.date === day.modelData)
                        delegate: DesktopRecord {
                            required property var modelData
                            Layout.fillWidth: true
                            app: activity.app
                            record: modelData
                            table: "transactions"
                        }
                    }
                }
            }
            LedgerEmpty {
                visible: !activity.records.length
                Layout.fillWidth: true
                title: activity.app.search || activity.kind || activity.accountFilter ? qsTr("No matching records") : activity.accounts ? qsTr("Add your first account") : qsTr("Your ledger starts here")
                detail: qsTr("Saved entries appear here. Nothing is added automatically.")
                action: activity.accounts || !backend.data.accounts.length ? qsTr("Add account") : qsTr("Add transaction")
                onTriggered: activity.app.openEditor(activity.accounts || !backend.data.accounts.length ? "accounts" : "transactions", {})
            }
            Flow {
                visible: !activity.accounts
                Layout.fillWidth: true
                spacing: 8
                LedgerButton {
                    text: qsTr("Import CSV")
                    onClicked: activity.app.openFile("import")
                }
                LedgerButton {
                    text: qsTr("Export CSV")
                    onClicked: activity.app.openFile("export")
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: activity.accounts ? 5 : 4
            Layout.alignment: Qt.AlignTop
            spacing: 16
            DesktopPanel {
                visible: activity.accounts
                Layout.fillWidth: true
                RowLayout {
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: qsTr("Quick transfer")
                        font.pixelSize: 17
                        font.weight: Font.ExtraBold
                        Layout.fillWidth: true
                    }
                    LedgerLabel {
                        text: qsTr("Local entry")
                        font.pixelSize: 10
                        color: LedgerStyle.muted
                    }
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: 6
                    columnSpacing: 12
                    LedgerLabel {
                        text: qsTr("From")
                        font.pixelSize: 11
                    }
                    LedgerLabel {
                        text: qsTr("To")
                        font.pixelSize: 11
                    }
                    LedgerCombo {
                        id: from
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        model: backend.data.accounts
                        textRole: "name"
                        valueRole: "id"
                        accessibleLabel: qsTr("Transfer from account")
                    }
                    LedgerCombo {
                        id: to
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        model: backend.data.accounts.filter(a => a.id !== from.currentValue && a.currency === activity.app.currencyFor({
                                account: from.currentValue || ""
                            }))
                        textRole: "name"
                        valueRole: "id"
                        accessibleLabel: qsTr("Transfer to account")
                    }
                }
                LedgerField {
                    id: transferAmount
                    Layout.fillWidth: true
                    placeholderText: qsTr("Transfer amount")
                    font.family: LedgerStyle.mono
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                }
                LedgerButton {
                    text: qsTr("Move funds")
                    fill: LedgerStyle.ink
                    enabled: !!from.currentValue && !!to.currentValue
                    onClicked: activity.app.openEditor("transactions", {
                        type: "transfer",
                        name: qsTr("Account transfer"),
                        account: from.currentValue,
                        destination: to.currentValue,
                        amount: /^\d+(\.\d{1,2})?$/.test(transferAmount.text) ? Math.round(Number(transferAmount.text) * 100) : undefined
                    })
                }
                LedgerLabel {
                    text: qsTr("Review the transaction before saving. Transfers use matching currencies.")
                    font.pixelSize: 10
                    color: LedgerStyle.muted
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
            DesktopPanel {
                visible: !activity.accounts
                Layout.fillWidth: true
                RowLayout {
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: qsTr("By account")
                        font.pixelSize: 17
                        font.weight: Font.ExtraBold
                        Layout.fillWidth: true
                    }
                    LedgerAmount {
                        text: backend.month
                        font.pixelSize: 10
                        color: LedgerStyle.muted
                    }
                }
                Repeater {
                    model: backend.data.accounts
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 56
                        radius: 16
                        color: LedgerStyle.surface
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            DesktopIcon {
                                name: modelData.icon || "wallet"
                                badge: false
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20
                            }
                            LedgerLabel {
                                text: modelData.name
                                font.pixelSize: 11
                                Layout.fillWidth: true
                            }
                            LedgerAmount {
                                text: qsTr("%1 entries").arg(activity.app.count(activity.allTransactions.filter(t => t.account === modelData.id || t.destination === modelData.id).length))
                                font.pixelSize: 10
                            }
                        }
                    }
                }
                LedgerLabel {
                    visible: !backend.data.accounts.length
                    text: qsTr("No accounts yet")
                    color: LedgerStyle.muted
                    font.pixelSize: 12
                }
            }
            DesktopPanel {
                visible: !activity.accounts
                Layout.fillWidth: true
                color: LedgerStyle.ink
                LedgerLabel {
                    text: qsTr("Top categories")
                    color: LedgerStyle.paper
                    font.pixelSize: 17
                    font.weight: Font.ExtraBold
                }
                Repeater {
                    model: activity.topCategories
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        LedgerLabel {
                            text: modelData.name
                            color: LedgerStyle.secondaryOnDark
                            font.pixelSize: 12
                            Layout.fillWidth: true
                        }
                        LedgerAmount {
                            text: activity.app.money(modelData.amount)
                            color: LedgerStyle.paper
                            font.pixelSize: 11
                        }
                    }
                }
                LedgerLabel {
                    visible: !activity.topCategories.length
                    text: qsTr("No spending recorded in %1").arg(backend.currency)
                    color: LedgerStyle.secondaryOnDark
                    font.pixelSize: 11
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
        }
    }
    property DesktopFilterPopup filterPopup: DesktopFilterPopup {
        app: activity.app
        onAccountSelected: function (account) {
            activity.accountFilter = account;
        }
    }
}
