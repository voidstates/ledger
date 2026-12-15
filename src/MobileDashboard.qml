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
    required property var accounts
    required property bool ready
    required property string currency
    signal paymentRequested(var operation)
    signal allPaymentsRequested()
    signal accountRequested(string account)
    signal addAccountRequested()
    signal allAccountsRequested()
    spacing: 19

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
        Layout.preferredHeight: 96
        colors: home.colors
        legend: qsTr("Available balance")
        legendGlyph: "wallet"
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 15
            anchors.topMargin: 19
            spacing: 5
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

    LedgerFrame {
        Layout.fillWidth: true
        implicitHeight: accountCards.implicitHeight + 40
        colors: home.colors
        legend: qsTr("Accounts")
        legendGlyph: "bank"

        ToolButton {
            visible: home.accounts.length > 0
            anchors.right: parent.right
            anchors.rightMargin: 10
            y: -13
            height: 26
            text: qsTr("View all")
            Accessible.name: qsTr("View all accounts")
            onClicked: home.allAccountsRequested()
            background: Rectangle { color: home.colors.canvas }
            contentItem: HomeLabel {
                text: qsTr("View all")
                color: home.colors.accent
                font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
            }
        }

        GridLayout {
            id: accountCards
            anchors.fill: parent
            anchors.margins: 15
            anchors.topMargin: 25
            columns: 2
            columnSpacing: 10
            rowSpacing: 10

            Repeater {
                model: home.accounts
                delegate: Button {
                    id: account
                    required property var modelData
                    objectName: "mobileAccount_" + modelData.id
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 64
                    topPadding: 8
                    bottomPadding: 8
                    leftPadding: 10
                    rightPadding: 10
                    topInset: 0
                    bottomInset: 0
                    leftInset: 0
                    rightInset: 0
                    Accessible.name: qsTr("%1, %2").arg(modelData.name).arg(modelData.balance)
                    onClicked: home.accountRequested(modelData.id)
                    background: Rectangle {
                        radius: 10
                        color: account.down ? home.colors.hover : home.colors.panel
                        border.color: account.activeFocus ? home.colors.accent : home.colors.edge
                    }
                    contentItem: ColumnLayout {
                        spacing: 5
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 7
                            Rectangle {
                                Layout.preferredWidth: 25
                                Layout.preferredHeight: 25
                                radius: 7
                                readonly property color iconColor: account.modelData.icon === "savings"
                                    ? (home.colors.light ? "#156f94" : "#56c6e3")
                                    : account.modelData.type === "Cash" ? home.colors.caution : home.colors.accent
                                color: Qt.tint(home.colors.canvas, Qt.alpha(iconColor, 0.18))
                                LedgerGlyph {
                                    anchors.centerIn: parent
                                    symbol: account.modelData.icon
                                    ink: parent.iconColor
                                    width: 15
                                    height: width
                                }
                            }
                            HomeLabel {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: account.modelData.name
                                font.pixelSize: home.width < 330 ? 11 : 12
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }
                        HomeLabel {
                            Layout.fillWidth: true
                            text: account.modelData.balance
                            color: account.modelData.negative ? home.colors.negative : home.colors.positive
                            font.pixelSize: 12
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 9
                            elide: Text.ElideRight
                        }
                    }
                }
            }
            Button {
                id: addAccount
                objectName: "mobileAddAccount"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                Layout.preferredHeight: 64
                visible: home.accounts.length === 0
                enabled: home.ready
                topInset: 0
                bottomInset: 0
                leftInset: 0
                rightInset: 0
                Accessible.name: qsTr("Add account")
                onClicked: home.addAccountRequested()
                background: Rectangle {
                    radius: 10
                    color: addAccount.down ? home.colors.hover : "transparent"
                    border.color: addAccount.activeFocus ? home.colors.accent : home.colors.edge
                    border.width: 1
                }
                contentItem: Item {
                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        HomeLabel {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "+"
                            color: home.colors.muted
                            font.pixelSize: 20
                        }
                        HomeLabel {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: qsTr("Add account")
                            color: home.colors.muted
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }
    }

    DashboardCashFlow {
        Layout.fillWidth: true
        colors: home.colors
        points: home.cashFlow
        summary: home.summary
        currency: home.currency
    }

    LedgerFrame {
        Layout.fillWidth: true
        implicitHeight: 78
        colors: home.colors
        legend: qsTr("Plan")
        legendGlyph: "target"

        DashboardMetrics {
            anchors.fill: parent
            anchors.margins: 15
            anchors.topMargin: 19
            colors: home.colors
            currency: home.currency
            entries: [
                { label: qsTr("Net worth"), value: home.summary.worth },
                { label: qsTr("Anticipated"), value: home.summary.anticipated },
                { label: qsTr("Unpaid"), value: home.summary.unpaid, tone: home.colors.caution }
            ]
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
        implicitHeight: paymentList.implicitHeight + 31
        colors: home.colors
        legend: qsTr("Upcoming payments")
        legendGlyph: "clock"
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
            anchors.margins: 15
            anchors.topMargin: 16
            spacing: 3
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
                    Layout.preferredHeight: 48
                    horizontalPadding: 0
                    verticalPadding: 0
                    Accessible.name: cells.join(", ")
                    Accessible.role: Accessible.Button
                    enabled: !!operation
                    onClicked: if (operation) home.paymentRequested(operation)
                    background: Rectangle { color: payment.down || payment.activeFocus ? home.colors.hover : "transparent" }
                    contentItem: RowLayout {
                        spacing: 9
                        Rectangle {
                            Layout.preferredWidth: 31
                            Layout.preferredHeight: 31
                            radius: 8
                            color: home.colors.panel
                            LedgerGlyph {
                                anchors.centerIn: parent
                                symbol: payment.modelData.icon || "clock"
                                ink: home.colors.accent
                                width: 18
                                height: width
                            }
                        }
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
                        ColumnLayout {
                            spacing: 3
                            HomeLabel {
                                Layout.alignment: Qt.AlignRight
                                text: home.compactAmount(payment.cells[2])
                                font.pixelSize: 13
                            }
                            HomeLabel {
                                Layout.alignment: Qt.AlignRight
                                text: payment.cells[3]
                                color: text === "Overdue" ? home.colors.negative : home.colors.caution
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }
        }
    }
}
