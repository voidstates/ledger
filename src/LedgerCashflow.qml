import QtQuick
import QtQuick.Layouts

LedgerCard {
    id: chart
    required property var app
    property var series: backend.summary.trend
    readonly property real peak: Math.max(1, ...series.map(r => Math.max(r.income, r.expense)))
    implicitHeight: 300
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        spacing: 12
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                LedgerLabel {
                    text: qsTr("Cash flow")
                    font.pixelSize: 19
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                }
                LedgerLabel {
                    text: qsTr("6-month cash flow · %1").arg(backend.currency)
                    color: LedgerStyle.muted
                    font.pixelSize: 11
                    Layout.fillWidth: true
                }
            }
            LedgerIcon {
                name: "chart"
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8
            Repeater {
                model: chart.series
                delegate: ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 7
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        RowLayout {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 4
                            Rectangle {
                                Layout.alignment: Qt.AlignBottom
                                implicitWidth: 11
                                implicitHeight: chart.appeared || !LedgerStyle.motionEnabled ? Math.max(0, modelData.income / chart.peak * 126) : 0
                                Behavior on implicitHeight { NumberAnimation { duration: LedgerStyle.motionNormal; easing.type: Easing.OutCubic } }
                                radius: 6
                                color: LedgerStyle.neon
                            }
                            Rectangle {
                                Layout.alignment: Qt.AlignBottom
                                implicitWidth: 11
                                implicitHeight: chart.appeared || !LedgerStyle.motionEnabled ? Math.max(0, modelData.expense / chart.peak * 126) : 0
                                Behavior on implicitHeight { NumberAnimation { duration: LedgerStyle.motionNormal; easing.type: Easing.OutCubic } }
                                radius: 6
                                color: LedgerStyle.ink
                            }
                        }
                        Accessible.role: Accessible.StaticText
                        Accessible.name: chart.app.monthName(modelData.month) + ": " + qsTr("Income %1, expenses %2").arg(chart.app.money(modelData.income)).arg(chart.app.money(modelData.expense))
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: LedgerStyle.border
                    }
                    LedgerAmount {
                        text: chart.app.monthName(modelData.month)
                        Layout.alignment: Qt.AlignHCenter
                        color: LedgerStyle.muted
                        font.pixelSize: 10
                    }
                }
            }
        }
        RowLayout {
            spacing: 6
            Rectangle {
                implicitWidth: 8
                implicitHeight: 8
                radius: 2
                color: LedgerStyle.neon
            }
            LedgerLabel {
                text: qsTr("Income")
                font.pixelSize: 10
                color: LedgerStyle.muted
            }
            Item {
                implicitWidth: 8
            }
            Rectangle {
                implicitWidth: 8
                implicitHeight: 8
                radius: 2
                color: LedgerStyle.ink
            }
            LedgerLabel {
                text: qsTr("Expenses")
                font.pixelSize: 10
                color: LedgerStyle.muted
            }
            Item {
                Layout.fillWidth: true
            }
        }
    }
}
