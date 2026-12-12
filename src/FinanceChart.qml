import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

LedgerFrame {
    id: chart
    required property var points
    legend: qsTr("Income vs. expenses")
    Layout.topMargin: 7
    implicitHeight: 210

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 13
        spacing: 9
        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            Rectangle { Layout.preferredWidth: 8; Layout.preferredHeight: 8; color: chart.colors.accent }
            Label { text: qsTr("Income"); color: chart.colors.muted; font.family: chart.colors.family }
            Rectangle { Layout.preferredWidth: 8; Layout.preferredHeight: 8; color: chart.colors.edge }
            Label { text: qsTr("Expenses"); color: chart.colors.muted; font.family: chart.colors.family }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            readonly property real peak: Math.max(1, ...chart.points.map(x => Math.max(x.income, x.expenses)))
            id: plot
            ColumnLayout {
                anchors.fill: parent
                spacing: 0
                Repeater {
                    model: 4
                    delegate: Item {
                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: chart.colors.edge }
                    }
                }
            }
            RowLayout {
                anchors.fill: parent
                anchors.bottomMargin: 2
                spacing: 2
                Repeater {
                    model: chart.points || []
                    delegate: Item {
                        id: pair
                        required property var modelData
                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 3
                            Item {
                                Layout.fillHeight: true
                                Layout.fillWidth: true
                                Row {
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 3
                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        width: Math.min(21, pair.width / 3)
                                        height: Math.max(0, parent.parent.height * pair.modelData.income / plot.peak)
                                        color: chart.colors.accent
                                    }
                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        width: Math.min(21, pair.width / 3)
                                        height: Math.max(0, parent.parent.height * pair.modelData.expenses / plot.peak)
                                        color: chart.colors.edge
                                    }
                                }
                            }
                            Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.label
                                color: chart.colors.muted
                                font.family: chart.colors.family
                            }
                        }
                        HoverHandler { id: plotHover }
                        ToolTip.visible: plotHover.hovered
                        ToolTip.text: qsTr("Income %1 · Expenses %2").arg(modelData.incomeText || "—").arg(modelData.expensesText || "—")
                        Accessible.name: ToolTip.text
                    }
                }
            }
        }
    }
}
