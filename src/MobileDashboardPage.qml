import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: dashboard
    required property var app
    readonly property bool wide: width > 880
    readonly property var goal: backend.data.goals.filter(g => g.currency === backend.currency)[0] || null
    spacing: app.mobile ? 12 : 16
    GridLayout {
        Layout.fillWidth: true
        columns: dashboard.wide ? 2 : 1
        rowSpacing: dashboard.spacing
        columnSpacing: dashboard.spacing
        LedgerCard {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 5
            implicitHeight: dashboard.app.mobile ? 242 : 284
            radius: 26
            color: LedgerStyle.neon
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 12
                RowLayout {
                    Layout.fillWidth: true
                    LedgerLabel { text: qsTr("Total balance"); font.pixelSize: 13; Layout.fillWidth: true }
                    LedgerIcon { name: "wallet"; Layout.preferredWidth: 36; Layout.preferredHeight: 36 }
                }
                LedgerAmount {
                    objectName: "balance"
                    text: dashboard.app.hideBalances ? "••••••" : dashboard.app.money(backend.summary.balance)
                    font.pixelSize: dashboard.app.mobile ? 29 : 38
                    font.weight: Font.Bold
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 16
                    Layout.fillWidth: true
                }
                LedgerLabel { text: qsTr("All accounts · %1").arg(backend.currency); font.pixelSize: 11; Layout.fillWidth: true }
                LedgerAmount {
                    text: qsTr("This month: %1").arg(dashboard.app.hideBalances ? "••••" : dashboard.app.money(backend.summary.net))
                    font.pixelSize: 11
                    Layout.fillWidth: true
                }
                Item { Layout.fillHeight: true }
                RowLayout {
                    spacing: 8
                    LedgerButton { text: qsTr("Monthly plan"); fill: LedgerStyle.ink; onClicked: dashboard.app.page = 2 }
                    LedgerButton {
                        objectName: "toggleBalance"
                        text: dashboard.app.hideBalances ? qsTr("Show") : qsTr("Hide")
                        fill: LedgerStyle.paper
                        Accessible.name: dashboard.app.hideBalances ? qsTr("Show balances") : qsTr("Hide balances")
                        onClicked: dashboard.app.hideBalances = !dashboard.app.hideBalances
                    }
                }
            }
        }
        GridLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 6
            columns: 2
            columnSpacing: dashboard.spacing
            rowSpacing: dashboard.spacing
            Repeater {
                model: [
                    {label: qsTr("Income"), amount: backend.summary.income, icon: "income"},
                    {label: qsTr("Expenses"), amount: backend.summary.expense, icon: "basket"},
                    {label: qsTr("Monthly savings"), amount: backend.summary.net, icon: "jar"},
                    {label: qsTr("Net worth"), amount: backend.summary.netWorth, icon: "chart"}
                ]
                delegate: LedgerStat {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    implicitHeight: dashboard.wide ? 134 : 144
                    label: modelData.label
                    icon: modelData.icon
                    value: dashboard.app.hideBalances ? "••••" : dashboard.app.money(modelData.amount)
                }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: dashboard.wide ? 3 : 1
        rowSpacing: dashboard.spacing
        columnSpacing: dashboard.spacing
        LedgerCashflow { app: dashboard.app; Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredWidth: 5 }
        LedgerCard {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 4
            implicitHeight: 300
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 12
                RowLayout {
                    Layout.fillWidth: true
                    LedgerLabel { text: qsTr("Your pockets"); font.pixelSize: 19; font.weight: Font.ExtraBold; Layout.fillWidth: true }
                    LedgerIconButton { symbol: "plus"; accessibleLabel: qsTr("Add account"); onClicked: dashboard.app.openEditor("accounts", {}) }
                }
                Repeater {
                    model: backend.summary.accounts.slice(0, 3)
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 56
                        radius: 16
                        color: LedgerStyle.surface
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8
                            LedgerIcon { name: modelData.icon || "wallet"; badge: false; Layout.preferredWidth: 24; Layout.preferredHeight: 24 }
                            LedgerLabel { text: modelData.name; font.pixelSize: 11; Layout.fillWidth: true }
                            LedgerAmount { text: dashboard.app.hideBalances ? "••••" : dashboard.app.money(modelData.balance, modelData.currency); font.pixelSize: 11; Layout.maximumWidth: parent.width * 0.57; elide: Text.ElideRight }
                        }
                    }
                }
                LedgerLabel {
                    visible: backend.summary.accounts.length === 0
                    text: qsTr("Add your first bank account or cash wallet.")
                    wrapMode: Text.Wrap; elide: Text.ElideNone; color: LedgerStyle.muted; font.pixelSize: 13; Layout.fillWidth: true
                }
                Item { Layout.fillHeight: true }
                LedgerButton { text: qsTr("Accounts"); onClicked: dashboard.app.page = 3 }
            }
        }
        LedgerCard {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 3
            implicitHeight: 300
            color: LedgerStyle.ink
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 10
                LedgerLabel { text: qsTr("Savings goal"); color: LedgerStyle.paper; font.pixelSize: 19; font.weight: Font.ExtraBold; Layout.fillWidth: true }
                LedgerRing { value: dashboard.goal ? dashboard.goal.saved / Math.max(1, dashboard.goal.amount) : 0; Layout.alignment: Qt.AlignHCenter }
                LedgerLabel { text: dashboard.goal ? dashboard.goal.name : qsTr("What comes next?"); color: LedgerStyle.paper; font.pixelSize: 13; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter }
                LedgerAmount {
                    text: dashboard.goal ? (dashboard.app.hideBalances ? "••••" : dashboard.app.money(dashboard.goal.saved, dashboard.goal.currency) + " / " + dashboard.app.money(dashboard.goal.amount, dashboard.goal.currency)) : qsTr("Set your first savings goal")
                    color: LedgerStyle.secondaryOnDark; font.pixelSize: 10; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; elide: Text.ElideNone
                }
                Item { Layout.fillHeight: true }
                LedgerButton { text: dashboard.goal ? qsTr("View goals") : qsTr("Add goal"); fill: LedgerStyle.neon; Layout.alignment: Qt.AlignHCenter; onClicked: dashboard.app.page = 6 }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: dashboard.width > 680 ? 2 : 1
        rowSpacing: dashboard.spacing
        columnSpacing: dashboard.spacing
        LedgerCard {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: upcomingColumn.implicitHeight + 40
            ColumnLayout {
                id: upcomingColumn
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                spacing: 14
                LedgerLabel { text: qsTr("Upcoming payments"); font.pixelSize: 19; font.weight: Font.ExtraBold; Layout.fillWidth: true }
                Repeater {
                    model: backend.data.bills.filter(r => r.currency === backend.currency).slice().sort((a,b) => a.date.localeCompare(b.date)).slice(0,3)
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        LedgerIcon { name: modelData.icon || "subscription"; Layout.preferredWidth: 34; Layout.preferredHeight: 34 }
                        ColumnLayout {
                            Layout.fillWidth: true
                            LedgerLabel { text: modelData.name; font.pixelSize: 12; Layout.fillWidth: true }
                            LedgerAmount { text: modelData.date; color: LedgerStyle.muted; font.pixelSize: 10 }
                        }
                        LedgerAmount { text: dashboard.app.hideBalances ? "••••" : dashboard.app.money(modelData.amount,modelData.currency); font.pixelSize: 11 }
                    }
                }
                LedgerLabel { visible: backend.data.bills.filter(r => r.currency === backend.currency).length === 0; text: qsTr("Nothing due. A little breathing room."); font.pixelSize: 12; color: LedgerStyle.muted; wrapMode: Text.Wrap; elide: Text.ElideNone; Layout.fillWidth: true }
                LedgerButton { text: qsTr("Manage bills"); onClicked: dashboard.app.page = 7 }
            }
        }
        LedgerCard {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: budgetColumn.implicitHeight + 40
            ColumnLayout {
                id: budgetColumn
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                spacing: 14
                LedgerLabel { text: qsTr("Budget check-in"); font.pixelSize: 19; font.weight: Font.ExtraBold; Layout.fillWidth: true }
                Repeater {
                    model: backend.summary.budgets.slice(0,2)
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        RowLayout {
                            Layout.fillWidth: true
                            LedgerLabel { text: modelData.name; Layout.fillWidth: true; font.pixelSize: 12 }
                            LedgerAmount { text: dashboard.app.hideBalances ? "••••" : dashboard.app.money(modelData.spent); font.pixelSize: 11 }
                        }
                        LedgerProgress { Layout.fillWidth: true; value: modelData.spent / Math.max(1,modelData.amount) }
                        LedgerLabel { visible: modelData.spent > modelData.amount; text: qsTr("Over budget"); font.pixelSize: 11 }
                    }
                }
                LedgerLabel { visible: backend.summary.budgets.length === 0; text: qsTr("Set a spending limit for the things that matter."); color: LedgerStyle.muted; font.pixelSize: 12; wrapMode: Text.Wrap; elide: Text.ElideNone; Layout.fillWidth: true }
                LedgerButton { text: qsTr("View budgets"); onClicked: dashboard.app.page = 5 }
            }
        }
    }
    Flow {
        Layout.fillWidth: true
        spacing: 10
        LedgerButton { text: qsTr("Reports & insights"); onClicked: dashboard.app.page = 9 }
        LedgerButton { text: qsTr("Backup & categories"); onClicked: dashboard.app.page = 10 }
    }
}
