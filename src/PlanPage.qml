import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: plan
    required property var app
    readonly property var records: backend.data.plans.filter(r => r.month === backend.month && r.currency === backend.currency)
    readonly property var nextRecords: backend.data.plans.filter(r => r.month === app.monthKey(1) && r.currency === backend.currency)
    readonly property real nextIncome: nextRecords.filter(r => r.type === "income").reduce((sum, r) => sum + r.amount, 0)
    readonly property real nextExpense: nextRecords.filter(r => r.type === "expense").reduce((sum, r) => sum + r.amount, 0)
    readonly property var upcoming: backend.data.bills.filter(r => r.date.slice(0, 7) === backend.month && r.currency === backend.currency)
    readonly property var paid: backend.data.transactions.filter(r => r.date.slice(0, 7) === backend.month && r.date <= app.today && r.tags === "bill" && app.currencyFor(r) === backend.currency)
    spacing: app.mobile ? 10 : 16
    LedgerCard {
        visible: !plan.app.tinyWindow
        Layout.fillWidth: true
        implicitHeight: plan.app.shortWindow ? (plan.app.mobile ? 140 : 120) : (plan.app.mobile ? 190 : 180)
        color: LedgerStyle.blue
        LedgerMascot {
            pose: "calendar"
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: plan.app.shortWindow ? 120 : (plan.app.mobile ? 135 : 190)
            height: plan.app.shortWindow ? 115 : (plan.app.mobile ? 130 : 175)
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: plan.app.shortWindow ? 18 : 24
            spacing: 9
            LedgerLabel {
                visible: !plan.app.shortWindow
                text: qsTr("A LITTLE CLARITY FOR THE MONTH")
                font.pixelSize: 9
                font.weight: Font.ExtraBold
                font.letterSpacing: 1.4
            }
            LedgerLabel {
                text: qsTr("Make space for\na good month.")
                font.pixelSize: plan.app.shortWindow ? 24 : (plan.app.mobile ? 26 : 30)
                font.weight: Font.ExtraBold
                Layout.maximumWidth: parent.width * 0.65
                elide: Text.ElideNone
            }
            Item {
                Layout.fillHeight: true
            }
            LedgerLabel {
                visible: !plan.app.shortWindow
                text: qsTr("A little foresight. A little less worry.")
                font.pixelSize: 11
                Layout.maximumWidth: parent.width * 0.58
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: plan.width > 650 ? 2 : 1
        columnSpacing: plan.spacing
        rowSpacing: plan.spacing
        Repeater {
            model: [
                {
                    label: qsTr("Income"),
                    planned: backend.summary.plannedIncome,
                    actual: backend.summary.income,
                    tint: LedgerStyle.mint
                },
                {
                    label: qsTr("Expenses"),
                    planned: backend.summary.plannedExpense,
                    actual: backend.summary.expense,
                    tint: LedgerStyle.pink
                }
            ]
            delegate: LedgerCard {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 202
                color: modelData.tint
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 22
                    spacing: 12
                    LedgerLabel {
                        text: modelData.label
                        font.pixelSize: 19
                        font.weight: Font.ExtraBold
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            LedgerLabel {
                                text: qsTr("Planned")
                                font.pixelSize: 11
                                color: LedgerStyle.muted
                            }
                            LedgerLabel {
                                text: plan.app.money(modelData.planned)
                                Layout.fillWidth: true
                                font.pixelSize: 22
                                font.weight: Font.ExtraBold
                                fontSizeMode: Text.Fit
                                minimumPixelSize: 15
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            LedgerLabel {
                                text: qsTr("Actual")
                                font.pixelSize: 11
                                color: LedgerStyle.muted
                            }
                            LedgerLabel {
                                text: plan.app.money(modelData.actual)
                                Layout.fillWidth: true
                                font.pixelSize: 22
                                font.weight: Font.ExtraBold
                                fontSizeMode: Text.Fit
                                minimumPixelSize: 15
                            }
                        }
                    }
                    LedgerProgress {
                        Layout.fillWidth: true
                        value: modelData.actual / Math.max(1, modelData.planned)
                        tint: LedgerStyle.ink
                    }
                    LedgerLabel {
                        text: qsTr("Difference: %1").arg(plan.app.money(modelData.actual - modelData.planned))
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        LedgerLabel {
            text: qsTr("This month's plan")
            font.pixelSize: 21
            font.weight: Font.ExtraBold
            Layout.fillWidth: true
        }
        LedgerButton {
            text: qsTr("Add item")
            fill: LedgerStyle.yellow
            onClicked: plan.app.openEditor("plans", {})
        }
    }
    Repeater {
        model: plan.records
        delegate: LedgerRecord {
            required property var modelData
            app: plan.app
            record: modelData
            table: "plans"
            Layout.fillWidth: true
        }
    }
    LedgerEmpty {
        visible: plan.records.length === 0
        Layout.fillWidth: true
        pose: "calendar"
        title: qsTr("Start with what you know.")
        detail: qsTr("Add expected income and expenses. Actual payments update the comparison above.")
        action: qsTr("Add a planned item")
        onTriggered: plan.app.openEditor("plans", {})
    }
    LedgerCard {
        Layout.fillWidth: true
        implicitHeight: forecast.implicitHeight + 44
        color: LedgerStyle.butter
        ColumnLayout {
            id: forecast
            anchors.fill: parent
            anchors.margins: 22
            spacing: 12
            LedgerLabel {
                text: qsTr("A peek at next month")
                font.pixelSize: 20
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
            }
            LedgerLabel {
                text: qsTr("Existing plans for %1").arg(plan.app.monthKey(1))
                color: LedgerStyle.muted
                font.pixelSize: 12
            }
            LedgerLabel {
                text: plan.app.money(plan.nextIncome - plan.nextExpense)
                font.pixelSize: 30
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
                fontSizeMode: Text.Fit
                minimumPixelSize: 18
            }
            LedgerLabel {
                text: qsTr("Forecast = planned income − planned expenses.")
                font.pixelSize: 11
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                LedgerButton {
                    text: qsTr("Open next month")
                    onClicked: backend.month = plan.app.monthKey(1)
                }
                LedgerButton {
                    text: qsTr("Copy recurring items")
                    enabled: false
                    Accessible.description: qsTr("Copying recurring plans is not available in this version.")
                }
            }
            LedgerLabel {
                text: qsTr("Copying recurring plans is not available in this version.")
                font.pixelSize: 10
                color: LedgerStyle.muted
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }
    LedgerLabel {
        text: qsTr("Payment status")
        font.pixelSize: 21
        font.weight: Font.ExtraBold
    }
    Repeater {
        model: plan.upcoming
        delegate: LedgerRecord {
            required property var modelData
            app: plan.app
            record: modelData
            table: "bills"
            Layout.fillWidth: true
        }
    }
    Repeater {
        model: plan.paid
        delegate: LedgerCard {
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: 82
            color: LedgerStyle.mint
            RowLayout {
                anchors.fill: parent
                anchors.margins: 18
                LedgerIcon {
                    name: "check"
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    LedgerLabel {
                        text: modelData.name
                        font.weight: Font.Bold
                        Layout.fillWidth: true
                    }
                    LedgerLabel {
                        text: qsTr("Paid · recorded locally")
                        font.pixelSize: 11
                    }
                }
                LedgerLabel {
                    text: plan.app.money(modelData.amount)
                    font.weight: Font.Bold
                }
            }
        }
    }
    LedgerLabel {
        visible: plan.upcoming.length === 0 && plan.paid.length === 0
        text: qsTr("No recurring payments recorded for this month.")
        color: LedgerStyle.muted
        font.pixelSize: 12
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
}
