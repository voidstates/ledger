import QtQuick
import QtQuick.Layouts

DesktopPanel {
    id: chart
    required property var app
    property bool report: false
    readonly property var series: backend.summary.trend
    readonly property real peak: Math.max(1, ...series.map(r => Math.max(r.income, r.expense)))
    implicitHeight: report ? 380 : 282
    spacing: 20
    RowLayout {
        Layout.fillWidth: true
        ColumnLayout {
            Layout.fillWidth: true
            LedgerLabel {
                text: chart.report ? qsTr("Income vs. Expenses") : qsTr("Cash flow")
                font.pixelSize: 18
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
            }
            LedgerLabel {
                visible: chart.report
                text: qsTr("Last 6 months · %1").arg(backend.currency)
                color: LedgerStyle.muted
                font.pixelSize: 11
            }
        }
        Rectangle {
            implicitWidth: 9
            implicitHeight: 9
            radius: 5
            color: LedgerStyle.neon
            border.color: LedgerStyle.ink
        }
        LedgerLabel {
            text: chart.report ? qsTr("Income") : qsTr("In")
            font.pixelSize: 10
            color: LedgerStyle.muted
        }
        Rectangle {
            implicitWidth: 9
            implicitHeight: 9
            radius: 5
            color: LedgerStyle.ink
        }
        LedgerLabel {
            text: chart.report ? qsTr("Expenses") : qsTr("Out")
            font.pixelSize: 10
            color: LedgerStyle.muted
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: chart.series
            delegate: ColumnLayout {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: 10
                Item {
                    Layout.fillWidth: true
                    implicitHeight: chart.report ? 205 : 160
                    Row {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottomMargin: 6
                        spacing: 4
                        Rectangle {
                            width: chart.report ? 15 : 11
                            height: modelData.income / chart.peak * (chart.report ? 195 : 150)
                            y: (chart.report ? 195 : 150) - height
                            radius: width / 2
                            color: LedgerStyle.neon
                            border.color: LedgerStyle.ink
                            border.width: 0.6
                        }
                        Rectangle {
                            width: chart.report ? 15 : 11
                            height: modelData.expense / chart.peak * (chart.report ? 195 : 150)
                            y: (chart.report ? 195 : 150) - height
                            radius: width / 2
                            color: LedgerStyle.ink
                        }
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: LedgerStyle.border
                    }
                    Accessible.role: Accessible.StaticText
                    Accessible.name: chart.app.monthName(modelData.month) + ": " + qsTr("Income %1, expenses %2").arg(chart.app.money(modelData.income)).arg(chart.app.money(modelData.expense))
                }
                LedgerAmount {
                    text: chart.app.monthName(modelData.month)
                    color: index === 5 ? LedgerStyle.ink : LedgerStyle.muted
                    font.pixelSize: 10
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }
    }
    Rectangle {
        visible: chart.report
        Layout.fillWidth: true
        implicitHeight: 46
        color: LedgerStyle.surface
        radius: 16
        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            LedgerLabel {
                text: qsTr("6-month net surplus")
                font.pixelSize: 11
                Layout.fillWidth: true
            }
            LedgerAmount {
                text: chart.app.money(chart.series.reduce((s, r) => s + r.income - r.expense, 0))
                font.pixelSize: 12
            }
        }
    }
}
