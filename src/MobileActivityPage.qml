import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: activity
    required property var app
    readonly property bool accounts: app.page === 3
    property int filter: 0
    readonly property var records: app.visibleRecords().filter(r => accounts || !filter || r.type === ["", "income", "expense", "transfer"][filter]).slice().sort((a, b) => (b.date || "").localeCompare(a.date || ""))
    readonly property var days: [...new Set(records.map(r => r.date))]
    spacing: 16
    MobileHero {
        visible: activity.accounts
        Layout.fillWidth: true
        label: qsTr("Net worth")
        badge: qsTr("%1 accounts").arg(activity.app.count(backend.data.accounts.length))
        value: activity.app.money(backend.summary.netWorth)
        subtitle: qsTr("Selected currency · %1").arg(backend.currency)
    }
    LedgerField {
        objectName: "activitySearch"
        Layout.fillWidth: true
        implicitHeight: 46
        Layout.minimumHeight: 46
        font.pixelSize: 13
        placeholderText: activity.accounts ? qsTr("Search accounts…") : qsTr("Search transactions…")
        text: activity.app.search
        onTextEdited: activity.app.search = text
        Accessible.name: qsTr("Search transactions and accounts")
    }
    DesktopSegment {
        visible: !activity.accounts
        Layout.fillWidth: true
        options: [qsTr("All"), qsTr("Income"), qsTr("Expenses"), qsTr("Transfers")]
        currentIndex: activity.filter
        onSelected: function (index) {
            activity.filter = index;
        }
    }
    Repeater {
        model: activity.accounts ? activity.records : []
        delegate: MobilePanel {
            required property var modelData
            Layout.fillWidth: true
            MobileFinanceRow {
                Layout.fillWidth: true
                app: activity.app
                record: modelData
                table: "accounts"
            }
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
                text: day.modelData === activity.app.today ? qsTr("Today · %1").arg(day.modelData) : day.modelData
                font.pixelSize: 11
                color: LedgerStyle.muted
            }
            MobilePanel {
                Layout.fillWidth: true
                padding: 16
                spacing: 12
                Repeater {
                    model: activity.records.filter(r => r.date === day.modelData)
                    delegate: ColumnLayout {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        spacing: 12
                        Rectangle {
                            visible: index > 0
                            Layout.fillWidth: true
                            implicitHeight: 1
                            color: LedgerStyle.border
                        }
                        MobileFinanceRow {
                            Layout.fillWidth: true
                            app: activity.app
                            record: modelData
                            table: "transactions"
                        }
                    }
                }
            }
        }
    }
    LedgerEmpty {
        visible: !activity.records.length
        Layout.fillWidth: true
        title: activity.accounts ? qsTr("Add your first account") : qsTr("No transactions yet")
        detail: qsTr("Your saved records will appear here.")
        action: activity.accounts || !backend.data.accounts.length ? qsTr("Add account") : qsTr("Add transaction")
        onTriggered: activity.app.openEditor(activity.accounts || !backend.data.accounts.length ? "accounts" : "transactions", {})
    }
    MobilePanel {
        visible: activity.accounts
        Layout.fillWidth: true
        color: LedgerStyle.ink
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true
                LedgerLabel {
                    text: qsTr("Local-first storage")
                    color: LedgerStyle.secondaryOnDark
                    font.pixelSize: 11
                }
                LedgerLabel {
                    text: qsTr("Keep a local backup")
                    color: LedgerStyle.paper
                    font.pixelSize: 16
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                }
            }
            LedgerButton {
                text: qsTr("Export")
                fill: LedgerStyle.neon
                onClicked: activity.app.openFile("backup")
            }
        }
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
