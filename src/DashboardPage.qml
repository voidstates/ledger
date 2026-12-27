import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: dashboard
    required property var app
    spacing: app.mobile ? 10 : 16
    GridLayout {
        Layout.fillWidth: true
        columns: dashboard.width > 850 ? 3 : 1
        rowSpacing: dashboard.spacing
        columnSpacing: dashboard.spacing
        LedgerCard {
            visible: !dashboard.app.tinyWindow
            Layout.fillWidth: true
            Layout.preferredWidth: 2
            Layout.columnSpan: dashboard.width > 850 ? 2 : 1
            implicitHeight: dashboard.app.shortWindow ? (dashboard.app.mobile ? 230 : 240) : (dashboard.app.mobile ? 294 : 270)
            color: LedgerStyle.blue
            clip: true
            Image {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 12
                anchors.bottomMargin: 12
                width: dashboard.app.mobile ? parent.width - 24 : parent.width * 0.75 - 12
                height: dashboard.app.mobile ? 180 : 220
                scale: LedgerStyle.motionEnabled && heroHover.hovered ? 1.025 : 1
                Behavior on scale { NumberAnimation { duration: LedgerStyle.motionNormal; easing.type: Easing.OutCubic } }
                HoverHandler { id: heroHover; enabled: LedgerStyle.motionEnabled }
                source: "qrc:/art/hero.svg"
                fillMode: Image.PreserveAspectFit
                Accessible.ignored: true
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 9
                LedgerLabel {
                    text: qsTr("MAKE ROOM FOR WHAT MATTERS")
                    font.pixelSize: 9
                    font.weight: Font.ExtraBold
                    font.letterSpacing: 1.3
                }
                LedgerLabel {
                    text: qsTr("Little steps.\nBig peace of mind.")
                    font.pixelSize: dashboard.app.mobile ? 28 : 32
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                    elide: Text.ElideNone
                    lineHeight: 1.02
                }
                Item {
                    Layout.fillHeight: true
                }
                LedgerButton {
                    text: qsTr("Make a monthly plan")
                    fill: LedgerStyle.paper
                    onClicked: dashboard.app.page = 2
                }
            }
        }
        LedgerCard {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            implicitHeight: dashboard.app.mobile ? 220 : dashboard.app.shortWindow ? 240 : 270
            color: LedgerStyle.orange
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: dashboard.app.mobile || dashboard.app.shortWindow ? 8 : 14
                RowLayout {
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: qsTr("Total balance")
                        font.weight: Font.Bold
                        Layout.fillWidth: true
                    }
                    LedgerButton {
                        objectName: "toggleBalance"
                        text: dashboard.app.hideBalances ? qsTr("Show") : qsTr("Hide")
                        fill: LedgerStyle.paper
                        implicitWidth: 72
                        Accessible.name: dashboard.app.hideBalances ? qsTr("Show balances") : qsTr("Hide balances")
                        onClicked: dashboard.app.hideBalances = !dashboard.app.hideBalances
                    }
                }
                LedgerLabel {
                    objectName: "balance"
                    text: dashboard.app.hideBalances ? "••••••" : dashboard.app.money(backend.summary.balance)
                    Layout.fillWidth: true
                    font.pixelSize: 34
                    font.weight: Font.ExtraBold
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 18
                }
                LedgerLabel {
                    text: qsTr("All accounts · %1").arg(backend.currency)
                    font.pixelSize: 11
                    Layout.fillWidth: true
                }
                Item {
                    Layout.fillHeight: true
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: "#B6471D"
                }
                RowLayout {
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: qsTr("This month")
                        font.pixelSize: 11
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    LedgerLabel {
                        text: dashboard.app.hideBalances ? "••••" : dashboard.app.money(backend.summary.net)
                        font.weight: Font.Bold
                        font.pixelSize: 13
                    }
                }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: dashboard.width > 700 ? 4 : 2
        rowSpacing: dashboard.spacing
        columnSpacing: dashboard.spacing
        LedgerStat {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            label: qsTr("Income")
            value: dashboard.app.hideBalances ? "••••" : dashboard.app.money(backend.summary.income)
            icon: "wallet"
            color: LedgerStyle.mint
        }
        LedgerStat {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            label: qsTr("Expenses")
            value: dashboard.app.hideBalances ? "••••" : dashboard.app.money(backend.summary.expense)
            icon: "basket"
            color: LedgerStyle.pink
        }
        LedgerStat {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            label: qsTr("Monthly savings")
            value: dashboard.app.hideBalances ? "••••" : dashboard.app.money(backend.summary.net)
            icon: "jar"
            color: LedgerStyle.butter
        }
        LedgerStat {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            label: qsTr("Net worth")
            value: dashboard.app.hideBalances ? "••••" : dashboard.app.money(backend.summary.netWorth)
            icon: "chart"
        }
    }
    RowLayout {
        Layout.fillWidth: true
        LedgerLabel {
            text: qsTr("Your pockets")
            font.pixelSize: 21
            font.weight: Font.ExtraBold
            Layout.fillWidth: true
        }
        LedgerButton {
            text: qsTr("Accounts")
            fill: LedgerStyle.card
            onClicked: dashboard.app.page = 3
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: dashboard.width > 800 ? 3 : dashboard.width > 500 ? 2 : 1
        rowSpacing: dashboard.spacing
        columnSpacing: dashboard.spacing
        Repeater {
            model: backend.summary.accounts.slice(0, 3)
            delegate: LedgerCard {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 126
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        LedgerIcon {
                            name: modelData.icon || "wallet"
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 30
                        }
                        LedgerLabel {
                            text: modelData.name
                            font.weight: Font.Bold
                            Layout.fillWidth: true
                        }
                    }
                    LedgerLabel {
                        text: dashboard.app.hideBalances ? "••••••" : dashboard.app.money(modelData.balance, modelData.currency)
                        font.pixelSize: 23
                        font.weight: Font.ExtraBold
                        Layout.fillWidth: true
                        fontSizeMode: Text.Fit
                        minimumPixelSize: 16
                    }
                }
            }
        }
        LedgerCard {
            visible: backend.summary.accounts.length === 0
            Layout.fillWidth: true
            implicitHeight: 126
            RowLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14
                LedgerIcon {
                    name: "wallet"
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    LedgerLabel {
                        text: qsTr("Give your money a home.")
                        font.weight: Font.Bold
                        Layout.fillWidth: true
                    }
                    LedgerLabel {
                        text: qsTr("Add your first bank account or cash wallet.")
                        font.pixelSize: 12
                        color: LedgerStyle.muted
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                }
                LedgerButton {
                    text: qsTr("Add account")
                    fill: LedgerStyle.yellow
                    onClicked: dashboard.app.openEditor("accounts", {})
                }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: dashboard.width > 780 ? 2 : 1
        rowSpacing: dashboard.spacing
        columnSpacing: dashboard.spacing
        LedgerCashflow {
            app: dashboard.app
            Layout.fillWidth: true
            Layout.preferredWidth: 3
        }
        LedgerCard {
            Layout.fillWidth: true
            Layout.preferredWidth: 2
            implicitHeight: 300
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 12
                RowLayout {
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: qsTr("Just around the corner")
                        font.pixelSize: 18
                        font.weight: Font.ExtraBold
                        Layout.fillWidth: true
                    }
                    LedgerIcon {
                        name: "calendar"
                    }
                }
                LedgerLabel {
                    text: qsTr("Upcoming payments")
                    color: LedgerStyle.muted
                    font.pixelSize: 11
                }
                Repeater {
                    model: backend.data.bills.filter(r => r.currency === backend.currency).slice().sort((a, b) => a.date.localeCompare(b.date)).slice(0, 3)
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        LedgerIcon {
                            name: "subscription"
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            LedgerLabel {
                                text: modelData.name
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                Layout.fillWidth: true
                            }
                            LedgerLabel {
                                text: modelData.date
                                font.pixelSize: 10
                                color: LedgerStyle.muted
                            }
                        }
                        LedgerLabel {
                            text: dashboard.app.money(modelData.amount, modelData.currency)
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                    }
                }
                LedgerLabel {
                    visible: backend.data.bills.filter(r => r.currency === backend.currency).length === 0
                    text: qsTr("Nothing due. A little breathing room.")
                    font.pixelSize: 13
                    color: LedgerStyle.muted
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                Item {
                    Layout.fillHeight: true
                }
                LedgerButton {
                    text: qsTr("Manage bills")
                    fill: LedgerStyle.paper
                    onClicked: dashboard.app.page = 7
                }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: dashboard.app.mobile ? 1 : 2
        rowSpacing: dashboard.spacing
        columnSpacing: dashboard.spacing
        LedgerCard {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            implicitHeight: 240
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 12
                RowLayout {
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: qsTr("A little room to spend")
                        font.pixelSize: 18
                        font.weight: Font.ExtraBold
                        Layout.fillWidth: true
                    }
                    LedgerIcon {
                        name: "basket"
                    }
                }
                Repeater {
                    model: backend.summary.budgets.slice(0, 2)
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            LedgerLabel {
                                text: modelData.name
                                font.pixelSize: 12
                                Layout.fillWidth: true
                            }
                            LedgerLabel {
                                text: dashboard.app.money(modelData.spent) + " / " + dashboard.app.money(modelData.amount)
                                font.pixelSize: 10
                            }
                        }
                        LedgerProgress {
                            Layout.fillWidth: true
                            value: modelData.spent / Math.max(1, modelData.amount)
                            tint: value > 1 ? LedgerStyle.red : LedgerStyle.green
                        }
                        LedgerLabel {
                            visible: modelData.spent > modelData.amount
                            text: qsTr("Over budget")
                            color: LedgerStyle.red
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }
                    }
                }
                LedgerLabel {
                    visible: backend.summary.budgets.length === 0
                    text: qsTr("A small limit can make a big difference.")
                    color: LedgerStyle.muted
                    font.pixelSize: 12
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                Item {
                    Layout.fillHeight: true
                }
                LedgerButton {
                    text: qsTr("View budgets")
                    onClicked: dashboard.app.page = 5
                }
            }
        }
        LedgerCard {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            implicitHeight: 240
            color: LedgerStyle.pink
            LedgerMascot {
                pose: "jar"
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: 150
                height: 135
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 9
                LedgerLabel {
                    text: qsTr("Something to look forward to")
                    font.pixelSize: 17
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                }
                LedgerLabel {
                    text: backend.data.goals.length ? backend.data.goals[0].name : qsTr("Give your next dream a name.")
                    Layout.maximumWidth: parent.width * 0.65
                    font.pixelSize: 23
                    font.weight: Font.ExtraBold
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                LedgerLabel {
                    text: backend.data.goals.length ? dashboard.app.money(backend.data.goals[0].saved, backend.data.goals[0].currency) : qsTr("Start small. It adds up.")
                    font.pixelSize: 12
                }
                Item {
                    Layout.fillHeight: true
                }
                LedgerButton {
                    text: qsTr("Savings goals")
                    onClicked: dashboard.app.page = 6
                }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: dashboard.spacing
        LedgerButton {
            text: qsTr("Reports & insights")
            Layout.fillWidth: true
            fill: LedgerStyle.mint
            onClicked: dashboard.app.page = 9
        }
        LedgerButton {
            text: qsTr("Backup & categories")
            Layout.fillWidth: true
            fill: LedgerStyle.butter
            onClicked: dashboard.app.page = 10
        }
    }
}
