import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: reports
    required property var app
    readonly property var trend: backend.summary.trend
    readonly property var spending: backend.summary.breakdown.slice().sort((a, b) => b.amount - a.amount)
    readonly property real rate: backend.summary.income ? backend.summary.net / backend.summary.income * 100 : 0
    readonly property int streak: {
        let n = 0;
        for (let i = trend.length - 1; i >= 0; --i) {
            if (trend[i].income <= trend[i].expense)
                break;
            ++n;
        }
        return n;
    }
    spacing: 16
    MobileHero {
        Layout.fillWidth: true
        label: qsTr("Savings rate")
        value: backend.summary.income ? reports.app.percent(reports.rate) : "—"
        badge: backend.month
        subtitle: qsTr("%1 saved in %2").arg(reports.app.money(backend.summary.net)).arg(backend.month)
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 12
        MobileMetric {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            showIcon: false
            label: qsTr("Avg monthly spend")
            value: reports.app.money(reports.trend.reduce((s, r) => s + r.expense, 0) / Math.max(1, reports.trend.length))
        }
        MobileMetric {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            showIcon: false
            label: qsTr("Savings streak")
            value: qsTr("%1 months").arg(reports.app.count(reports.streak))
        }
    }
    MobileCashflow {
        app: reports.app
        report: true
        Layout.fillWidth: true
    }
    MobilePanel {
        Layout.fillWidth: true
        color: LedgerStyle.ink
        RowLayout {
            Layout.fillWidth: true
            LedgerLabel {
                text: qsTr("Spending breakdown")
                color: LedgerStyle.paper
                font.pixelSize: 16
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
                spacing: 6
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
    }
}
