import QtQuick
import QtQuick.Layouts

MobilePanel {
    id: chart
    required property var app
    property bool report: false
    readonly property var series: backend.summary.trend
    readonly property real peak: Math.max(1, ...series.map(r => Math.max(r.income, r.expense)))
    readonly property bool hasActivity: series.some(r => r.income || r.expense)
    RowLayout {
        Layout.fillWidth: true
        LedgerLabel {
            text: chart.report ? qsTr("Income vs. Expenses") : qsTr("Cash flow")
            font.pixelSize: 16
            font.weight: Font.ExtraBold
            Layout.fillWidth: true
        }
        Rectangle {
            implicitWidth: 8
            implicitHeight: 8
            radius: 4
            color: LedgerStyle.neon
            border.color: LedgerStyle.ink
        }
        LedgerLabel {
            text: qsTr("In")
            font.pixelSize: 10
            color: LedgerStyle.muted
        }
        Rectangle {
            implicitWidth: 8
            implicitHeight: 8
            radius: 4
            color: LedgerStyle.ink
        }
        LedgerLabel {
            text: qsTr("Out")
            font.pixelSize: 10
            color: LedgerStyle.muted
        }
    }
    Item {
        Layout.fillWidth: true
        implicitHeight: 136
        RowLayout {
            anchors.fill: parent
            spacing: 6
            Repeater {
                model: chart.series
                delegate: ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 8
                    Item {
                        Layout.fillWidth: true
                        implicitHeight: 112
                        Row {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottomMargin: 4
                            spacing: 3
                            Rectangle {
                                width: 10
                                height: modelData.income / chart.peak * 104
                                y: 104 - height
                                radius: 5
                                color: LedgerStyle.neon
                                border.width: 0.6
                                border.color: LedgerStyle.ink
                            }
                            Rectangle {
                                width: 10
                                height: modelData.expense / chart.peak * 104
                                y: 104 - height
                                radius: 5
                                color: LedgerStyle.ink
                            }
                        }
                        Rectangle {
                            width: parent.width
                            height: 1
                            anchors.bottom: parent.bottom
                            color: LedgerStyle.border
                        }
                        Accessible.name: chart.app.monthName(modelData.month) + ": " + qsTr("Income %1, expenses %2").arg(chart.app.money(modelData.income)).arg(chart.app.money(modelData.expense))
                        Accessible.role: Accessible.StaticText
                    }
                    LedgerAmount {
                        text: chart.app.monthName(modelData.month)
                        color: LedgerStyle.muted
                        font.pixelSize: 10
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }
        }
        LedgerLabel {
            visible: !chart.hasActivity
            text: qsTr("No cash flow recorded yet")
            color: LedgerStyle.muted
            font.pixelSize: 11
            anchors.centerIn: parent
        }
    }
}
