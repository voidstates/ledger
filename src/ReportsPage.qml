import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: reports
    required property var app
    spacing: app.mobile ? 10 : 16
    LedgerCard {
        visible: !reports.app.tinyWindow
        Layout.fillWidth: true
        implicitHeight: reports.app.shortWindow ? (reports.app.mobile ? 140 : 120) : (reports.app.mobile ? 190 : 180)
        color: LedgerStyle.violet
        LedgerMascot {
            pose: "chart"
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: reports.app.shortWindow ? 120 : (reports.app.mobile ? 135 : 190)
            height: reports.app.shortWindow ? 115 : (reports.app.mobile ? 130 : 175)
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: reports.app.shortWindow ? 18 : 24
            spacing: 10
            LedgerLabel {
                visible: !reports.app.shortWindow
                text: qsTr("A LITTLE PERSPECTIVE GOES A LONG WAY")
                font.pixelSize: 9
                font.weight: Font.ExtraBold
                font.letterSpacing: 1
                Layout.maximumWidth: parent.width * 0.65
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            LedgerLabel {
                text: qsTr("See the bigger\npicture.")
                font.pixelSize: reports.app.shortWindow ? 24 : (reports.app.mobile ? 26 : 30)
                font.weight: Font.ExtraBold
                Layout.maximumWidth: parent.width * 0.65
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Item {
                Layout.fillHeight: true
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: reports.width > 700 ? 3 : 1
        columnSpacing: reports.spacing
        rowSpacing: reports.spacing
        LedgerStat {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            label: qsTr("Net worth")
            value: reports.app.money(backend.summary.netWorth)
            icon: "wallet"
            caption: qsTr("Current")
            color: LedgerStyle.blue
        }
        LedgerStat {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            label: qsTr("Monthly savings")
            value: reports.app.money(backend.summary.net)
            icon: "jar"
            color: LedgerStyle.mint
        }
        LedgerStat {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            label: qsTr("Savings rate")
            value: backend.summary.income > 0 ? reports.app.percent(backend.summary.net / backend.summary.income * 100) : "—"
            icon: "chart"
            caption: backend.summary.income > 0 ? qsTr("Of income") : qsTr("No income recorded")
            color: LedgerStyle.butter
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: reports.width > 800 ? 2 : 1
        columnSpacing: reports.spacing
        rowSpacing: reports.spacing
        LedgerCashflow {
            app: reports.app
            Layout.fillWidth: true
            Layout.preferredWidth: 3
        }
        LedgerCard {
            Layout.fillWidth: true
            Layout.preferredWidth: 2
            implicitHeight: Math.max(300, spending.implicitHeight + 44)
            ColumnLayout {
                id: spending
                anchors.fill: parent
                anchors.margins: 22
                spacing: 17
                RowLayout {
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: qsTr("Where it all went")
                        font.pixelSize: 19
                        font.weight: Font.ExtraBold
                        Layout.fillWidth: true
                    }
                    LedgerIcon {
                        name: "basket"
                    }
                }
                Repeater {
                    model: backend.summary.breakdown
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 7
                        RowLayout {
                            Layout.fillWidth: true
                            LedgerLabel {
                                text: modelData.name
                                font.pixelSize: 12
                                Layout.fillWidth: true
                            }
                            LedgerLabel {
                                text: reports.app.money(modelData.amount)
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }
                        }
                        LedgerProgress {
                            Layout.fillWidth: true
                            value: modelData.amount / Math.max(1, backend.summary.expense)
                            tint: /^#[0-9a-fA-F]{6}$/.test(modelData.color || "") ? modelData.color : LedgerStyle.sky
                        }
                        LedgerLabel {
                            text: reports.app.percent(modelData.amount / Math.max(1, backend.summary.expense) * 100)
                            color: LedgerStyle.muted
                            font.pixelSize: 10
                        }
                    }
                }
                LedgerLabel {
                    visible: backend.summary.breakdown.length === 0
                    text: qsTr("No spending to break down yet. Your next transaction will appear here.")
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    color: LedgerStyle.muted
                    font.pixelSize: 12
                }
            }
        }
    }
    LedgerCard {
        Layout.fillWidth: true
        implicitHeight: explanation.implicitHeight + 44
        ColumnLayout {
            id: explanation
            anchors.fill: parent
            anchors.margins: 22
            spacing: 12
            LedgerLabel {
                text: qsTr("A few useful details")
                font.pixelSize: 19
                font.weight: Font.ExtraBold
            }
            LedgerLabel {
                text: qsTr("Savings = income − expenses. Savings rate = savings ÷ income. Net worth = current account balances − remaining debt.")
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                color: LedgerStyle.muted
                font.pixelSize: 12
            }
            LedgerLabel {
                text: qsTr("Cash flow and spending use the selected month and currency. Net worth uses today's posted balances. Different currencies are never added together.")
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                color: LedgerStyle.muted
                font.pixelSize: 12
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                LedgerButton {
                    text: qsTr("Export transactions (CSV)")
                    fill: LedgerStyle.yellow
                    onClicked: reports.app.openFile("export")
                }
                LedgerButton {
                    text: qsTr("Export report")
                    enabled: false
                    Accessible.description: qsTr("Report export is not available in this version. You can export transactions as CSV.")
                }
            }
            LedgerLabel {
                text: qsTr("Report export is not available in this version. You can export transactions as CSV.")
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                color: LedgerStyle.muted
                font.pixelSize: 10
            }
        }
    }
}
