import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: home
    required property var app
    readonly property bool wide: width > 850
    readonly property var goal: backend.data.goals.find(g => g.currency === backend.currency) || null
    readonly property var due: backend.data.bills.filter(r => r.currency === backend.currency).slice().sort((a, b) => a.date.localeCompare(b.date))
    spacing: 24
    GridLayout {
        Layout.fillWidth: true
        columns: home.wide ? 2 : 1
        rowSpacing: 16
        columnSpacing: 16
        DesktopHero {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 5
            implicitHeight: 256
            label: qsTr("Total balance")
            badge: home.app.hideBalances ? "••••" : (backend.summary.net >= 0 ? "+" : "") + home.app.money(backend.summary.net)
            value: home.app.hideBalances ? "••••••" : home.app.money(backend.summary.balance)
            amountObjectName: "balance"
            subtitle: qsTr("All %1 accounts · %2").arg(backend.currency).arg(new Date(backend.month + "-15").toLocaleDateString(Qt.locale(translator.language), "MMMM yyyy"))
            RowLayout {
                LedgerButton {
                    text: qsTr("Monthly plan")
                    fill: LedgerStyle.ink
                    font.pixelSize: 11
                    onClicked: home.app.page = 2
                }
                LedgerButton {
                    objectName: "toggleBalance"
                    text: home.app.hideBalances ? qsTr("Show") : qsTr("Hide")
                    onClicked: home.app.hideBalances = !home.app.hideBalances
                    Accessible.name: home.app.hideBalances ? qsTr("Show balances") : qsTr("Hide balances")
                }
            }
        }
        GridLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 7
            columns: 2
            rowSpacing: 16
            columnSpacing: 16
            Repeater {
                model: [
                    {
                        label: qsTr("Income"),
                        amount: backend.summary.income,
                        icon: "income"
                    },
                    {
                        label: qsTr("Expenses"),
                        amount: backend.summary.expense,
                        icon: "expense"
                    },
                    {
                        label: qsTr("Monthly savings"),
                        amount: backend.summary.net,
                        icon: "savings"
                    },
                    {
                        label: qsTr("Net worth"),
                        amount: backend.summary.netWorth,
                        icon: "investment"
                    }
                ]
                delegate: DesktopMetric {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    implicitHeight: 120
                    vertical: false
                    label: modelData.label
                    value: home.app.hideBalances ? "••••" : home.app.money(modelData.amount)
                    symbol: modelData.icon
                }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: home.wide ? 3 : 1
        rowSpacing: 16
        columnSpacing: 16
        DesktopCashflow {
            app: home.app
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 5
        }
        DesktopPanel {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 4
            implicitHeight: 282
            spacing: 14
            RowLayout {
                Layout.fillWidth: true
                LedgerLabel {
                    text: qsTr("Your pockets")
                    font.pixelSize: 18
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                }
                LedgerLabel {
                    text: qsTr("%1 active").arg(home.app.count(backend.data.accounts.length))
                    font.pixelSize: 10
                    color: LedgerStyle.muted
                }
            }
            Repeater {
                model: backend.summary.accounts.slice(0, 3)
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 53
                    radius: 16
                    color: LedgerStyle.surface
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8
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
                            Layout.minimumWidth: 0
                        }
                        LedgerAmount {
                            text: home.app.hideBalances ? "••••" : home.app.money(modelData.balance, modelData.currency)
                            font.pixelSize: 10
                            Layout.maximumWidth: parent.width * 0.56
                            elide: Text.ElideRight
                        }
                    }
                }
            }
            LedgerLabel {
                visible: !backend.data.accounts.length
                text: qsTr("Add your first account to give your money a home.")
                color: LedgerStyle.muted
                font.pixelSize: 12
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                Layout.fillWidth: true
            }
            LedgerButton {
                visible: !backend.data.accounts.length
                text: qsTr("Add account")
                fill: LedgerStyle.ink
                onClicked: home.app.openEditor("accounts", {})
            }
        }
        DesktopPanel {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 3
            implicitHeight: 282
            color: LedgerStyle.ink
            RowLayout {
                Layout.fillWidth: true
                LedgerLabel {
                    text: qsTr("Savings goal")
                    color: LedgerStyle.secondaryOnDark
                    font.pixelSize: 11
                    Layout.fillWidth: true
                }
                DesktopIcon {
                    name: "flight"
                    badge: false
                    ink: LedgerStyle.neon
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                }
            }
            LedgerLabel {
                text: home.goal ? home.goal.name : qsTr("Your next goal")
                color: LedgerStyle.paper
                font.pixelSize: 18
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                LedgerRing {
                    value: home.goal ? home.goal.saved / Math.max(1, home.goal.amount) : 0
                    Layout.preferredWidth: 64
                    Layout.preferredHeight: 64
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    LedgerAmount {
                        text: home.goal ? (home.app.hideBalances ? "••••" : home.app.money(home.goal.saved, home.goal.currency)) : "—"
                        color: LedgerStyle.paper
                        font.pixelSize: 12
                        Layout.fillWidth: true
                        fontSizeMode: Text.Fit
                        minimumPixelSize: 10
                    }
                    LedgerAmount {
                        text: home.goal ? qsTr("of %1 target").arg(home.app.hideBalances ? "••••" : home.app.money(home.goal.amount, home.goal.currency)) : qsTr("Set a savings target")
                        color: LedgerStyle.secondaryOnDark
                        font.pixelSize: 10
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        Layout.fillWidth: true
                    }
                }
            }
            LedgerButton {
                text: home.goal ? qsTr("View goals") : qsTr("Add goal")
                fill: LedgerStyle.neon
                font.pixelSize: 11
                onClicked: home.goal ? home.app.page = 6 : home.app.openEditor("goals", {})
            }
        }
    }
    DesktopPanel {
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            LedgerLabel {
                text: qsTr("Upcoming payments")
                font.pixelSize: 18
                font.weight: Font.ExtraBold
            }
            LedgerBadge {
                text: qsTr("%1 due").arg(home.app.count(home.due.length))
                tint: LedgerStyle.neon
            }
            Item {
                Layout.fillWidth: true
            }
            LedgerAmount {
                text: qsTr("Total · %1").arg(home.app.hideBalances ? "••••" : home.app.money(home.due.reduce((s, r) => s + r.amount, 0)))
                font.pixelSize: 10
                color: LedgerStyle.muted
            }
        }
        GridLayout {
            Layout.fillWidth: true
            columns: home.width > 750 ? 3 : 1
            rowSpacing: 12
            columnSpacing: 12
            Repeater {
                model: home.due.slice(0, 3)
                delegate: DesktopPanel {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    color: LedgerStyle.surface
                    radius: 16
                    border.width: 0
                    padding: 16
                    spacing: 10
                    RowLayout {
                        Layout.fillWidth: true
                        DesktopIcon {
                            name: modelData.icon || (modelData.category ? home.app.iconFor(modelData) : "subscription")
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                        }
                        Item {
                            Layout.fillWidth: true
                        }
                        LedgerAmount {
                            text: home.app.hideBalances ? "••••" : home.app.money(modelData.amount, modelData.currency)
                            font.pixelSize: 11
                        }
                    }
                    LedgerLabel {
                        text: modelData.name
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        Layout.fillWidth: true
                    }
                    LedgerLabel {
                        text: (modelData.date < home.app.today ? qsTr("Overdue") : qsTr("Due")) + " " + modelData.date + " · " + home.app.frequencyText(modelData.frequency)
                        font.pixelSize: 10
                        color: LedgerStyle.muted
                        Layout.fillWidth: true
                    }
                }
            }
        }
        LedgerLabel {
            visible: !home.due.length
            text: qsTr("No upcoming payments. Add bills to keep due dates in view.")
            color: LedgerStyle.muted
            font.pixelSize: 12
            Layout.fillWidth: true
        }
        LedgerButton {
            text: qsTr("Manage bills")
            onClicked: home.app.page = 7
        }
    }
}
