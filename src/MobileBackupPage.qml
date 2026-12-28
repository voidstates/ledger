import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: settings
    required property var app
    readonly property bool categories: app.page === 4
    property int categoryFilter: 0
    readonly property var all: backend.data.categories
    readonly property var expense: all.filter(c => c.kind === "expense")
    readonly property var income: all.filter(c => c.kind === "income")
    readonly property var shared: all.filter(c => !c.kind || c.kind === "both")
    readonly property var otherCurrencies: [...new Set(backend.data.accounts.map(a => a.currency))].filter(c => c !== backend.currency)
    function categoryDetail(record) {
        const limits = backend.summary.budgets.filter(b => b.category === record.id);
        return limits.length === 1 ? qsTr("%1 monthly limit").arg(app.money(limits[0].amount)) : limits.length ? qsTr("%1 monthly limits").arg(app.count(limits.length)) : record.parent ? app.labelFor("categories", record.parent) : qsTr("No monthly limit");
    }
    spacing: 16
    MobilePanel {
        visible: !settings.categories
        Layout.fillWidth: true
        color: LedgerStyle.ink
        RowLayout {
            Layout.fillWidth: true
            LedgerBadge {
                text: qsTr("Personal workspace")
                tint: LedgerStyle.neon
            }
            Item {
                Layout.fillWidth: true
            }
            DesktopIcon {
                name: "lock"
                badge: false
                ink: LedgerStyle.neon
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6
            LedgerLabel {
                text: qsTr("Offline & private")
                color: LedgerStyle.paper
                font.pixelSize: 20
                font.weight: Font.ExtraBold
            }
            LedgerLabel {
                text: qsTr("Saved locally. Optional sync runs directly between paired devices.")
                color: LedgerStyle.secondaryOnDark
                font.pixelSize: 12
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 74
            color: "#18181B"
            radius: 16
            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                ColumnLayout {
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: qsTr("Local backup")
                        color: LedgerStyle.paper
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }
                    LedgerLabel {
                        text: qsTr("JSON · Not encrypted")
                        color: LedgerStyle.secondaryOnDark
                        font.pixelSize: 10
                    }
                }
                LedgerButton {
                    text: qsTr("Back up")
                    fill: LedgerStyle.neon
                    font.pixelSize: 12
                    onClicked: settings.app.openFile("backup")
                }
            }
        }
    }
    MobilePanel {
        visible: !settings.categories
        Layout.fillWidth: true
        spacing: 0
        LedgerLabel {
            text: qsTr("Preferences")
            font.pixelSize: 16
            font.weight: Font.ExtraBold
            Layout.bottomMargin: 4
        }
        MobileSettingRow {
            Layout.fillWidth: true
            symbol: "money"
            heading: qsTr("Primary currency")
            detail: qsTr("Totals & monthly plan")
            badge: backend.currency
            onClicked: settings.app.openMonthPicker()
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: LedgerStyle.border
        }
        MobileSettingRow {
            Layout.fillWidth: true
            symbol: "exchange"
            heading: qsTr("Other currencies")
            detail: qsTr("No automatic conversion")
            badge: settings.otherCurrencies.join(" · ") || "—"
            actionable: false
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: LedgerStyle.border
        }
        MobileSettingRow {
            Layout.fillWidth: true
            symbol: "calendar"
            heading: qsTr("Month start day")
            detail: qsTr("Calendar-month budgets")
            badge: qsTr("1st")
            actionable: false
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: LedgerStyle.border
        }
        MobileSettingRow {
            objectName: "mobileHideBalances"
            Layout.fillWidth: true
            symbol: "eye-off"
            heading: qsTr("Hide balances")
            detail: qsTr("Mask amounts on Home")
            switchMode: true
            checked: settings.app.hideBalances
            onToggled: settings.app.hideBalances = checked
        }
    }
    MobilePanel {
        visible: !settings.categories
        Layout.fillWidth: true
        spacing: 0
        LedgerLabel {
            text: qsTr("Ledger setup")
            font.pixelSize: 16
            font.weight: Font.ExtraBold
            Layout.bottomMargin: 4
        }
        MobileSettingRow {
            Layout.fillWidth: true
            symbol: "basket"
            darkIcon: true
            heading: qsTr("Categories")
            detail: qsTr("%1 active categories").arg(settings.app.count(settings.all.length))
            onClicked: settings.app.page = 4
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: LedgerStyle.border
        }
        MobileSettingRow {
            Layout.fillWidth: true
            symbol: "notifications"
            darkIcon: true
            heading: qsTr("Budget warnings")
            detail: qsTr("Over-budget labels in Budgets")
            badge: qsTr("View")
            onClicked: settings.app.page = 5
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: LedgerStyle.border
        }
        MobileSettingRow {
            objectName: "reducedMotion"
            Layout.fillWidth: true
            symbol: "settings"
            darkIcon: true
            heading: qsTr("Reduce motion")
            detail: qsTr("Use fewer interface animations")
            switchMode: true
            checked: backend.reducedMotion
            onToggled: backend.reducedMotion = checked
        }
    }
    MobilePanel {
        visible: !settings.categories
        Layout.fillWidth: true
        spacing: 0
        LedgerLabel {
            text: qsTr("Security & data")
            font.pixelSize: 16
            font.weight: Font.ExtraBold
            Layout.bottomMargin: 4
        }
        MobileSettingRow {
            Layout.fillWidth: true
            symbol: "fingerprint"
            heading: qsTr("Biometric lock")
            detail: qsTr("Use your device screen lock")
            badge: qsTr("Unavailable")
            actionable: false
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: LedgerStyle.border
        }
        MobileSettingRow {
            Layout.fillWidth: true
            symbol: "upload"
            heading: qsTr("Import CSV")
            detail: qsTr("Import transaction records")
            onClicked: settings.app.openFile("import")
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: LedgerStyle.border
        }
        MobileSettingRow {
            Layout.fillWidth: true
            symbol: "folder"
            heading: qsTr("Restore JSON backup")
            detail: qsTr("Restore with a recovery copy")
            onClicked: settings.app.openFile("restore")
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: LedgerStyle.border
        }
        MobileSettingRow {
            Layout.fillWidth: true
            symbol: "plus"
            heading: qsTr("Create empty workspace")
            detail: qsTr("Keep your saved workspaces")
            onClicked: settings.app.newWorkspace()
        }
        LedgerLabel {
            text: qsTr("Workspace and backup files are not encrypted by Ledger. Use device encryption for protection at rest.")
            color: LedgerStyle.muted
            font.pixelSize: 10
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            Layout.fillWidth: true
            Layout.topMargin: 10
        }
    }
    MobilePanel {
        visible: !settings.categories
        Layout.fillWidth: true
        LedgerLabel {
            text: qsTr("Workspaces")
            font.pixelSize: 16
            font.weight: Font.ExtraBold
        }
        LedgerCombo {
            objectName: "workspacePicker"
            Layout.fillWidth: true
            model: backend.workspaces
            currentIndex: Math.max(0, model.indexOf(backend.workspace))
            accessibleLabel: qsTr("Current workspace")
            onActivated: backend.selectWorkspace(currentText)
        }
    }
    LedgerSyncPanel {
        visible: !settings.categories
        Layout.fillWidth: true
    }
    MobilePanel {
        visible: settings.categories
        Layout.fillWidth: true
        color: LedgerStyle.neon
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            LedgerLabel {
                text: qsTr("Active categories")
                font.pixelSize: 12
                font.weight: Font.Bold
                Layout.fillWidth: true
            }
            LedgerBadge {
                text: qsTr("%1 total").arg(settings.app.count(settings.all.length))
                tint: LedgerStyle.paper
            }
        }
        LedgerLabel {
            text: qsTr("%1 expense · %2 income").arg(settings.app.count(settings.expense.length)).arg(settings.app.count(settings.income.length))
            font.pixelSize: 22
            font.weight: Font.ExtraBold
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        LedgerLabel {
            text: qsTr("%1 shared · %2 monthly limits").arg(settings.app.count(settings.shared.length)).arg(settings.app.count(backend.summary.budgets.length))
            font.pixelSize: 11
            Layout.fillWidth: true
        }
    }
    DesktopSegment {
        visible: settings.categories
        Layout.fillWidth: true
        options: [qsTr("All (%1)").arg(settings.app.count(settings.all.length)), qsTr("Expense (%1)").arg(settings.app.count(settings.expense.length)), qsTr("Income (%1)").arg(settings.app.count(settings.income.length))]
        currentIndex: settings.categoryFilter
        onSelected: function (index) {
            settings.categoryFilter = index;
        }
    }
    Repeater {
        model: settings.categories ? [
            {
                title: qsTr("Expense categories"),
                records: settings.expense,
                show: settings.categoryFilter !== 2
            },
            {
                title: qsTr("Income categories"),
                records: settings.income,
                show: settings.categoryFilter !== 1
            },
            {
                title: qsTr("Shared categories"),
                records: settings.shared,
                show: true
            }
        ] : []
        delegate: MobilePanel {
            id: group
            required property var modelData
            visible: modelData.show && modelData.records.length > 0
            Layout.fillWidth: true
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                LedgerLabel {
                    text: group.modelData.title
                    font.pixelSize: 16
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                }
                LedgerLabel {
                    text: qsTr("%1 active").arg(settings.app.count(group.modelData.records.length))
                    font.pixelSize: 11
                    color: LedgerStyle.muted
                }
            }
            Repeater {
                model: group.modelData.records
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
                        app: settings.app
                        record: modelData
                        table: "categories"
                    }
                    LedgerAmount {
                        visible: group.modelData.title !== qsTr("Income categories")
                        text: settings.categoryDetail(modelData)
                        font.pixelSize: 10
                        color: LedgerStyle.muted
                        Layout.fillWidth: true
                    }
                }
            }
        }
    }
    LedgerEmpty {
        visible: settings.categories && !settings.all.length
        Layout.fillWidth: true
        title: qsTr("Make categories your own")
        detail: qsTr("Create income, expense, or shared categories with icons, colors, and tags.")
        action: qsTr("Add category")
        onTriggered: settings.app.openEditor("categories", {})
    }
}
