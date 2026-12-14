import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: home
    required property LedgerPalette colors
    required property var summary
    required property var payments
    required property var cashFlow
    required property var categories
    required property string currency
    signal paymentRequested(var operation)
    signal allPaymentsRequested()
    spacing: 14

    function compactAmount(value: string): string {
        const prefix = currency + " "
        return value.startsWith(prefix) ? value.slice(prefix.length) : value
    }

    component HomeLabel: Label {
        color: home.colors.ink
        font.family: home.colors.family
        textFormat: Text.PlainText
    }

    LedgerFrame {
        Layout.fillWidth: true
        Layout.preferredHeight: 82
        colors: home.colors
        legend: qsTr("Available balance")
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 13
            spacing: 1
            HomeLabel {
                objectName: "mobileAvailableBalance"
                Layout.fillWidth: true
                text: home.summary.available || "—"
                font.pixelSize: 28
                font.weight: Font.Bold
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 16
                elide: Text.ElideRight
            }
            HomeLabel {
                Layout.fillWidth: true
                text: qsTr("Projected: %1").arg(home.summary.projected || "—")
                color: home.colors.muted
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }
    }

    DashboardCashFlow {
        Layout.fillWidth: true
        colors: home.colors
        points: home.cashFlow
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 3
        columnSpacing: 6
        rowSpacing: 14
        Repeater {
            model: [
                { label: qsTr("Income"), value: home.summary.income, tone: home.colors.positive },
                { label: qsTr("Expenses"), value: home.summary.expenses },
                { label: qsTr("Net savings"), value: home.summary.savings },
                { label: qsTr("Net worth"), value: home.summary.worth },
                { label: qsTr("Anticipated"), value: home.summary.anticipated },
                { label: qsTr("Unpaid"), value: home.summary.unpaid }
            ]
            delegate: LedgerFrame {
                id: metric
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                Layout.preferredHeight: 41
                colors: home.colors
                legend: modelData.label
                legendInset: 5
                legendPadding: 3
                legendSize: home.width < 330 ? 11 : 12
                HomeLabel {
                    anchors.fill: parent
                    anchors.margins: 8
                    text: home.compactAmount(metric.modelData.value || "—")
                    color: metric.modelData.tone || home.colors.ink
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 11
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
            }
        }
    }

    DashboardCategories {
        Layout.fillWidth: true
        colors: home.colors
        spending: home.categories
        currency: home.currency
    }

    LedgerFrame {
        Layout.fillWidth: true
        Layout.topMargin: 1
        implicitHeight: paymentList.implicitHeight + 22
        colors: home.colors
        legend: qsTr("Upcoming payments")
        ToolButton {
            visible: (home.payments.rows || []).length > 3
            anchors.right: parent.right
            anchors.rightMargin: 10
            y: -13
            height: 26
            z: 1
            text: qsTr("View all")
            Accessible.name: qsTr("View all upcoming payments")
            onClicked: home.allPaymentsRequested()
            background: Rectangle { color: home.colors.canvas }
            contentItem: HomeLabel {
                text: qsTr("View all")
                color: home.colors.accent
                font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
            }
        }
        ColumnLayout {
            id: paymentList
            anchors.fill: parent
            anchors.margins: 8
            anchors.topMargin: 11
            spacing: 1
            HomeLabel {
                visible: !(home.payments.rows || []).length
                text: qsTr("No records to show.")
                color: home.colors.muted
            }
            Repeater {
                model: (home.payments.rows || []).slice(0, 3)
                delegate: ItemDelegate {
                    id: payment
                    required property var modelData
                    readonly property var cells: modelData.cells
                    readonly property var operation: (modelData.actions || [])[0]
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    horizontalPadding: 0
                    verticalPadding: 0
                    Accessible.name: cells.join(", ")
                    Accessible.role: Accessible.Button
                    enabled: !!operation
                    onClicked: if (operation) home.paymentRequested(operation)
                    background: Rectangle { color: payment.down || payment.activeFocus ? home.colors.hover : "transparent" }
                    contentItem: RowLayout {
                        spacing: 7
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 1
                            HomeLabel {
                                Layout.fillWidth: true
                                text: payment.cells[0]
                                elide: Text.ElideRight
                                font.pixelSize: 13
                            }
                            HomeLabel {
                                Layout.fillWidth: true
                                text: payment.cells[1]
                                color: home.colors.muted
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }
                        HomeLabel {
                            text: home.compactAmount(payment.cells[2])
                            font.pixelSize: 13
                        }
                        HomeLabel {
                            text: payment.cells[3]
                            color: text === "Overdue" ? home.colors.negative : home.colors.caution
                            font.pixelSize: 13
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
            }
        }
    }
}
