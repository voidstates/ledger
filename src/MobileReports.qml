import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property LedgerPalette colors
    required property var report
    property string currency: ""
    readonly property var dataModel: report.mobile || ({})
    readonly property string period: {
        if (!dataModel.firstMonth || !dataModel.lastMonth)
            return ""
        const first = new Date(dataModel.firstMonth + "-01T12:00:00")
        const last = new Date(dataModel.lastMonth + "-01T12:00:00")
        if (dataModel.firstMonth === dataModel.lastMonth)
            return Qt.formatDate(first, "MMMM yyyy")
        return Qt.formatDate(first, first.getFullYear() === last.getFullYear() ? "MMM" : "MMM yyyy")
            + " – " + Qt.formatDate(last, "MMM yyyy")
    }
    property bool filtering: false
    property alias filterControls: filters.sourceComponent
    signal exportRequested()
    signal editTransaction(string id)
    spacing: 14

    function compact(amount: string): string {
        const prefix = currency + " "
        return amount.startsWith(prefix) ? amount.slice(prefix.length) : amount
    }
    component Caption: Label {
        color: page.colors.ink
        font.family: page.colors.family
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    MobilePageHeader {
        Layout.fillWidth: true
        colors: page.colors
        title: qsTr("Reports")
        headingName: "mobileReportsHeading"
        subtitle: page.period || ""
        actions: [MobileIconButton {
            colors: page.colors
            glyph: "download"
            text: qsTr("Export report CSV")
            enabled: !!page.period
            onClicked: page.exportRequested()
        }]
    }
    MobileSection {
        Layout.fillWidth: true
        legend: qsTr("Selected months")
        legendGlyph: "calendar"
        colors: page.colors
        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 3
                Caption {
                    Layout.fillWidth: true
                    text: page.period || "—"
                    font.pixelSize: 15
                    font.bold: true
                }
                Caption {
                    Layout.fillWidth: true
                    text: page.dataModel.count ? qsTr("%n months", "", page.dataModel.count) : ""
                    color: page.colors.muted
                    font.pixelSize: 11
                }
            }
            LedgerButton {
                objectName: "mobileReportChange"
                colors: page.colors
                text: qsTr("Change")
                emphasized: page.filtering
                implicitHeight: 42
                onClicked: page.filtering = !page.filtering
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 5
            Repeater {
                model: page.dataModel.points || []
                delegate: Rectangle {
                    required property var modelData
                    width: 39
                    height: 28
                    color: page.colors.accent
                    Caption {
                        anchors.centerIn: parent
                        text: Qt.locale().standaloneMonthName(Number(parent.modelData.month.slice(5)) - 1, Locale.ShortFormat)
                        color: page.colors.accentText
                        font.pixelSize: 11
                        font.bold: true
                    }
                }
            }
        }
        Loader {
            id: filters
            active: page.filtering
            visible: active
            Layout.fillWidth: true
        }
    }
    MobileSection {
        Layout.fillWidth: true
        legend: qsTr("Summary")
        legendGlyph: "list"
        colors: page.colors
        DashboardMetrics {
            Layout.fillWidth: true
            colors: page.colors
            currency: page.currency
            entries: [{label: qsTr("Income"), value: page.dataModel.income, tone: page.colors.positive},
                      {label: qsTr("Expenses"), value: page.dataModel.expenses, tone: page.colors.caution}]
        }
        DashboardMetrics {
            Layout.fillWidth: true
            colors: page.colors
            currency: page.currency
            entries: [{label: qsTr("Net savings"), value: page.dataModel.net,
                       tone: page.dataModel.rate < 0 ? page.colors.negative : page.colors.ink},
                      {label: qsTr("Savings rate"), value: page.dataModel.rateLabel,
                       tone: page.dataModel.rate < 0 ? page.colors.negative : page.colors.positive}]
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: page.colors.edge
        }
        RowLayout {
            Layout.fillWidth: true
            Caption { Layout.fillWidth: true; text: qsTr("Saved from income"); color: page.colors.muted; font.pixelSize: 11 }
            Caption { text: page.dataModel.rateLabel || "—"; color: page.dataModel.rate < 0 ? page.colors.negative : page.colors.positive; font.pixelSize: 11 }
        }
        MobileSegments { Layout.fillWidth: true; colors: page.colors; fraction: page.dataModel.rate || 0 }
    }
    DashboardCashFlow {
        Layout.fillWidth: true
        colors: page.colors
        points: page.dataModel.points || []
        summary: ({})
        currency: page.currency
        grouped: true
    }
    MobileSection {
        Layout.fillWidth: true
        legend: qsTr("Spending by category")
        legendGlyph: "pie"
        colors: page.colors
        Caption {
            visible: !(page.dataModel.categories || []).length
            text: qsTr("No spending in this period.")
            color: page.colors.muted
            font.pixelSize: 11
        }
        Repeater {
            model: page.dataModel.categories || []
            delegate: ColumnLayout {
                id: category
                required property var modelData
                required property int index
                Layout.fillWidth: true
                readonly property color shade: [page.colors.accent, "#4bc0df", page.colors.caution, "#c59be8"][index % 4]
                MobileSummaryRow {
                    Layout.fillWidth: true
                    colors: page.colors
                    title: category.modelData.name
                    subtitle: ""
                    amount: page.compact(category.modelData.amount) + "  " + category.modelData.percent
                    glyph: category.modelData.icon
                    tone: category.shade
                    filled: true
                }
                MobileSegments {
                    Layout.fillWidth: true
                    colors: page.colors
                    fill: category.shade
                    fraction: category.modelData.share
                }
            }
        }
    }
    MobileSection {
        Layout.fillWidth: true
        legend: qsTr("Top expenses")
        legendGlyph: "crown"
        colors: page.colors
        Caption {
            visible: !(page.dataModel.top || []).length
            text: qsTr("No expenses in this period.")
            color: page.colors.muted
            font.pixelSize: 11
        }
        Repeater {
            model: page.dataModel.top || []
            delegate: MobileSummaryRow {
                required property var modelData
                Layout.fillWidth: true
                colors: page.colors
                title: modelData.name
                subtitle: modelData.subtitle
                amount: modelData.amount
                glyph: modelData.icon
                tone: page.colors.caution
                onClicked: page.editTransaction(modelData.id)
            }
        }
    }
}
