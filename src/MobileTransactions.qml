import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property LedgerPalette colors
    required property var dataModel
    required property var listing
    property string type: ""
    property string query: ""
    property var recordMenu
    property bool ready: false
    property bool filtering: false
    property alias filterControls: filters.sourceComponent
    signal searchEdited(string value)
    signal typeSelected(string value)
    signal createRequested()
    signal monthRequested()
    signal operate(var operation)
    spacing: 13

    component Caption: Label {
        color: page.colors.ink
        font.family: page.colors.family
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    MobilePageHeader {
        Layout.fillWidth: true
        colors: page.colors
        title: qsTr("Transactions")
        headingName: "mobileTransactionsHeading"
        subtitle: page.dataModel.monthLabel || ""
        actions: [
            MobileIconButton {
                colors: page.colors
                glyph: "filter"
                text: qsTr("Filter transactions")
                objectName: "mobileTransactionFilters"
                onClicked: page.filtering = !page.filtering
                emphasized: page.filtering
            },
            MobileIconButton {
                colors: page.colors
                glyph: "plus"
                text: qsTr("Add transaction")
                objectName: "mobileTransactionCreate"
                emphasized: true
                enabled: page.ready
                onClicked: page.createRequested()
            }
        ]
    }
    TextField {
        id: search
        objectName: "mobileTransactionSearch"
        Layout.fillWidth: true
        Layout.preferredHeight: 44
        leftPadding: 41
        rightPadding: 10
        placeholderText: qsTr("Search transactions")
        Accessible.name: placeholderText
        text: page.query
        onTextEdited: page.searchEdited(text)
        font.family: page.colors.family
        color: page.colors.ink
        placeholderTextColor: page.colors.muted
        background: LedgerFrame {
            colors: page.colors
            emphasized: search.activeFocus
            LedgerGlyph {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                symbol: "search"
                ink: page.colors.muted
                width: 17
                height: width
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 0
        Repeater {
            model: [{key:"", label:qsTr("All")}, {key:"Income", label:qsTr("Income")},
                    {key:"Expense", label:qsTr("Expense")}, {key:"Transfer", label:qsTr("Transfer")}]
            delegate: LedgerButton {
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                implicitHeight: 38
                topInset: 0
                bottomInset: 0
                horizontalPadding: 2
                colors: page.colors
                text: modelData.label
                emphasized: page.type === modelData.key
                Accessible.selected: emphasized
                onClicked: page.typeSelected(modelData.key)
            }
        }
    }
    Loader {
        id: filters
        active: page.filtering
        visible: active
        Layout.fillWidth: true
    }
    MobileSection {
        Layout.fillWidth: true
        colors: page.colors
        legend: qsTr("This month")
        legendGlyph: "list"
        DashboardMetrics {
            Layout.fillWidth: true
            colors: page.colors
            currency: page.dataModel.currency || ""
            entries: [
                {label: qsTr("Income"), value: page.dataModel.dashboardSummary?.income, tone: page.colors.positive},
                {label: qsTr("Expenses"), value: page.dataModel.dashboardSummary?.expenses, tone: page.colors.caution},
                {label: qsTr("Transfers"), value: page.dataModel.monthlyTransfers}
            ]
        }
        LedgerButton {
            visible: page.filtering
            colors: page.colors
            text: qsTr("Choose month")
            onClicked: page.monthRequested()
        }
    }
    MobileSection {
        Layout.fillWidth: true
        colors: page.colors
        legend: qsTr("Transactions")
        legendGlyph: "transactions"
        Caption {
            visible: !(page.listing.rows || []).length
            Layout.fillWidth: true
            text: qsTr("No transactions match these filters.")
            color: page.colors.muted
            wrapMode: Text.WordWrap
        }
        Repeater {
            model: page.listing.rows || []
            delegate: ColumnLayout {
                id: entry
                required property var modelData
                required property int index
                readonly property var record: modelData.mobile || ({})
                Layout.fillWidth: true
                spacing: 7
                Rectangle {
                    visible: entry.index > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: page.colors.edge
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    ColumnLayout {
                        spacing: 4
                        Layout.preferredWidth: 39
                        Caption {
                            text: entry.record.date ? Qt.formatDate(new Date(entry.record.date + "T12:00:00"), "MMM dd") : ""
                            font.pixelSize: 9
                            color: page.colors.muted
                        }
                        Rectangle {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            color: page.colors.panel
                            LedgerGlyph {
                                anchors.centerIn: parent
                                symbol: entry.record.icon || "transactions"
                                width: 18
                                height: width
                                ink: entry.record.type === "Transfer" ? page.colors.muted
                                     : symbol === "food" ? "#4bc0df"
                                     : symbol === "heart" ? page.colors.caution
                                     : symbol === "bus" ? "#c59be8" : page.colors.accent
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 3
                        Caption {
                            Layout.fillWidth: true
                            text: entry.record.name || ""
                            font.pixelSize: 13
                        }
                        Caption {
                            Layout.fillWidth: true
                            text: entry.record.subtitle || ""
                            color: page.colors.muted
                            font.pixelSize: 10
                        }
                    }
                    ColumnLayout {
                        readonly property real amountWidth: Math.min(entry.width * 0.42, Math.max(86, transactionAmount.implicitWidth + 4))
                        Layout.minimumWidth: amountWidth
                        Layout.preferredWidth: amountWidth
                        Layout.maximumWidth: amountWidth
                        spacing: 3
                        Caption {
                            id: transactionAmount
                            Layout.fillWidth: true
                            text: entry.record.amount || ""
                            horizontalAlignment: Text.AlignRight
                            font.pixelSize: 13
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 9
                            color: entry.record.sign < 0 ? page.colors.negative
                                   : entry.record.sign > 0 ? page.colors.positive : page.colors.ink
                        }
                        Caption {
                            Layout.fillWidth: true
                            visible: !!text
                            text: entry.record.time ? Qt.formatTime(new Date(entry.record.date + "T" + entry.record.time), "hh:mm AP") : ""
                            horizontalAlignment: Text.AlignRight
                            color: page.colors.muted
                            font.pixelSize: 10
                        }
                    }
                    ToolButton {
                        id: options
                        Layout.preferredWidth: 29
                        Layout.minimumWidth: 29
                        Layout.preferredHeight: 44
                        padding: 0
                        text: "⋮"
                        Accessible.name: qsTr("Actions for %1").arg(entry.record.name || "")
                        onClicked: actions.open()
                        contentItem: Caption {
                            text: options.text
                            color: page.colors.muted
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        Menu {
                            id: actions
                            y: options.height
                            Instantiator {
                                model: actions.visible && page.recordMenu ? page.recordMenu(entry.modelData) : []
                                delegate: MenuItem {
                                    required property var modelData
                                    text: modelData.label
                                    enabled: !modelData.disabledReason
                                    onTriggered: page.operate(modelData)
                                }
                                onObjectAdded: (index, item) => actions.insertItem(index, item)
                                onObjectRemoved: (index, item) => actions.removeItem(item)
                            }
                        }
                    }
                }
            }
        }
        LedgerButton {
            readonly property var more: (page.listing.ops || []).find(item => item.name === "moreTransactions")
            visible: !!more
            colors: page.colors
            text: more?.label || ""
            onClicked: page.operate(more)
        }
    }
}
