import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: chart
    required property var points
    required property color surface
    required property color line
    required property color muted

    color: surface
    border.color: line
    radius: theme.radius
    implicitHeight: 210

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 13
        spacing: 9
        RowLayout {
            Layout.fillWidth: true
            Label {
                Layout.fillWidth: true
                text: qsTr("Income vs. expenses")
                font.pixelSize: 17
                font.weight: Font.DemiBold
                color: theme.foreground
            }
            Rectangle { Layout.preferredWidth: 10; Layout.preferredHeight: 10; color: theme.accent; radius: 2 }
            Label { text: qsTr("Income"); color: chart.muted }
            Rectangle { Layout.preferredWidth: 10; Layout.preferredHeight: 10; color: Qt.tint(theme.accent, Qt.alpha(theme.background, 0.58)); radius: 2 }
            Label { text: qsTr("Expenses"); color: chart.muted }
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
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: chart.line }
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
                                        radius: Math.min(3, theme.radius)
                                        color: theme.accent
                                    }
                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        width: Math.min(21, pair.width / 3)
                                        height: Math.max(0, parent.parent.height * pair.modelData.expenses / plot.peak)
                                        radius: Math.min(3, theme.radius)
                                        color: Qt.tint(theme.accent, Qt.alpha(theme.background, 0.58))
                                    }
                                }
                            }
                            Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.label
                                color: chart.muted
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
