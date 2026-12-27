import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: reports
    required property var app
    readonly property var trend: backend.summary.trend
    readonly property var spending: backend.summary.breakdown.slice().sort((a, b) => b.amount - a.amount)
    readonly property real rate: backend.summary.income ? backend.summary.net / backend.summary.income * 100 : 0
    readonly property var previous: trend.length > 1 ? trend[trend.length - 2] : null
    readonly property real previousRate: previous && previous.income ? (previous.income - previous.expense) / previous.income * 100 : 0
    readonly property int streak: {
        let n = 0;
        for (let i = trend.length - 1; i >= 0; --i) {
            if (trend[i].income <= trend[i].expense)
                break;
            ++n;
        }
        return n;
    }
    spacing: 24
    GridLayout {
        Layout.fillWidth: true
        columns: reports.width > 850 ? 2 : 1
        columnSpacing: 16
        rowSpacing: 16
        DesktopHero {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 5
            implicitHeight: 208
            label: qsTr("Savings rate")
            value: backend.summary.income ? reports.app.percent(reports.rate) : "—"
            badge: reports.previous && reports.previous.income && backend.summary.income ? qsTr("%1 pp vs. last month").arg(reports.app.percent(reports.rate - reports.previousRate).replace("%", "")) : ""
            subtitle: qsTr("%1 saved in %2").arg(reports.app.money(backend.summary.net)).arg(backend.month)
        }
        GridLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 7
            columns: 3
            columnSpacing: 16
            rowSpacing: 16
            DesktopMetric {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                implicitHeight: 208
                vertical: true
                label: qsTr("Avg monthly spend")
                value: reports.app.money(reports.trend.reduce((s, r) => s + r.expense, 0) / Math.max(1, reports.trend.length))
                symbol: "expense"
            }
            DesktopMetric {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                implicitHeight: 208
                vertical: true
                label: qsTr("Savings streak")
                value: qsTr("%1 months").arg(reports.app.count(reports.streak))
                symbol: "fire"
            }
            DesktopMetric {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                implicitHeight: 208
                vertical: true
                label: qsTr("Top category")
                value: reports.spending.length ? reports.spending[0].name : "—"
                symbol: "home"
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: reports.width > 850 ? 2 : 1
        columnSpacing: 16
        rowSpacing: 16
        DesktopCashflow {
            app: reports.app
            report: true
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 7
        }
        DesktopPanel {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 5
            color: LedgerStyle.ink
            spacing: 22
            RowLayout {
                Layout.fillWidth: true
                LedgerLabel {
                    text: qsTr("Spending breakdown")
                    color: LedgerStyle.paper
                    font.pixelSize: 18
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                }
                LedgerBadge {
                    text: backend.month
                    tint: LedgerStyle.neon
                }
            }
            Repeater {
                model: reports.spending
                delegate: ColumnLayout {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        LedgerLabel {
                            text: modelData.name
                            color: LedgerStyle.secondaryOnDark
                            font.pixelSize: 12
                            Layout.fillWidth: true
                        }
                        LedgerAmount {
                            text: reports.app.money(modelData.amount) + " · " + reports.app.percent(modelData.amount / Math.max(1, backend.summary.expense) * 100)
                            color: LedgerStyle.paper
                            font.pixelSize: 10
                        }
                    }
                    LedgerProgress {
                        Layout.fillWidth: true
                        color: "#27272A"
                        tint: index % 2 ? LedgerStyle.paper : LedgerStyle.neon
                        value: modelData.amount / Math.max(1, backend.summary.expense)
                    }
                }
            }
            LedgerLabel {
                visible: !reports.spending.length
                text: qsTr("No expenses recorded for this month and currency.")
                color: LedgerStyle.secondaryOnDark
                font.pixelSize: 12
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 50
                radius: 16
                color: "#18181B"
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    LedgerLabel {
                        text: qsTr("Total outflow")
                        color: LedgerStyle.secondaryOnDark
                        font.pixelSize: 11
                        Layout.fillWidth: true
                    }
                    LedgerAmount {
                        text: reports.app.money(backend.summary.expense)
                        color: LedgerStyle.neon
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
    LedgerLabel {
        text: qsTr("Reports use %1 only. Other currencies are not converted or combined. Export saves the transaction CSV.").arg(backend.currency)
        color: LedgerStyle.muted
        font.pixelSize: 10
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
}
