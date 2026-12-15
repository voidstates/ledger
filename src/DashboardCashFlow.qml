import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

LedgerFrame {
    id: chart
    required property var points
    required property var summary
    required property string currency
    property bool grouped: false
    legend: grouped ? qsTr("Income vs expenses") : qsTr("Cash flow")
    legendGlyph: "trend"
    implicitHeight: grouped ? 194 : 254
    readonly property real maximum: Math.max(0, ...points.map(point => grouped ? Math.max(point.income, point.expenses) : point.income + Math.max(0, point.expenses)))
    readonly property real minimum: Math.min(0, ...points.map(point => Math.min(point.income, point.expenses)))
    readonly property real span: maximum - minimum
    readonly property real tickStep: span > 0 ? Math.pow(10, Math.floor(Math.log10(span)) - 1) : 1
    readonly property real axisTop: span === 0 ? 0 : Math.ceil(maximum / tickStep) * tickStep
    readonly property real axisBottom: Math.floor(minimum / tickStep) * tickStep
    readonly property real axisSpan: axisTop - axisBottom

    function axisLabel(value: real): string {
        const magnitude = Math.abs(value)
        const scale = magnitude >= 1e9 ? 1e9 : magnitude >= 1e6 ? 1e6 : magnitude >= 1e3 ? 1e3 : 1
        const scaledValue = value / scale
        const digits = scaledValue % 1 === 0 ? 0 : magnitude < 1 ? 3 : 1
        return scaledValue.toLocaleString(Qt.locale(), "f", digits)
                + (scale === 1e9 ? "B" : scale === 1e6 ? "M" : scale === 1e3 ? "k" : "")
    }

    component ChartLabel: Label {
        color: chart.colors.muted
        font.family: chart.colors.family
        font.pixelSize: 10
        textFormat: Text.PlainText
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 15
        anchors.topMargin: 20
        spacing: 12

        RowLayout {
            spacing: 5
            Rectangle { Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4; color: chart.colors.positive }
            ChartLabel { text: qsTr("Income"); font.capitalization: Font.AllUppercase }
            Rectangle {
                Layout.leftMargin: 5
                Layout.preferredWidth: 8
                Layout.preferredHeight: 8
                radius: 4
                color: chart.colors.caution
            }
            ChartLabel { text: qsTr("Expenses"); font.capitalization: Font.AllUppercase }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 5

            ColumnLayout {
                Layout.fillHeight: true
                Layout.bottomMargin: 17
                Layout.minimumWidth: 22
                spacing: 0
                ChartLabel { opacity: chart.axisSpan > 0 ? 1 : 0; text: chart.axisLabel(chart.axisTop) }
                Item { Layout.fillHeight: true }
                ChartLabel { visible: chart.axisSpan > 0; text: chart.axisLabel((chart.axisTop + chart.axisBottom) / 2) }
                Item { Layout.fillHeight: true }
                ChartLabel { text: chart.axisLabel(chart.axisBottom) }
            }

            ColumnLayout {
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 4

                Canvas {
                    id: plot
                    objectName: "mobileCashFlowPlot"
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    readonly property color incomeColor: chart.colors.positive
                    readonly property color expenseColor: chart.colors.caution
                    readonly property color gridColor: chart.colors.hover
                    readonly property var chartPoints: chart.points
                    onIncomeColorChanged: requestPaint()
                    onExpenseColorChanged: requestPaint()
                    onGridColorChanged: requestPaint()
                    onChartPointsChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        const context = getContext("2d")
                        context.reset()
                        if (!chartPoints.length)
                            return
                        const monthWidth = width / chartPoints.length
                        const monthGap = 4
                        const cellGap = 2
                        const columns = chart.grouped ? 2 : 4
                        const cellWidth = Math.max(0, (monthWidth - monthGap - (columns - 1) * cellGap) / columns)
                        const cellHeight = height / 10
                        const domain = chart.axisSpan || 1
                        const zero = height * chart.axisTop / domain
                        for (let monthIndex = 0; monthIndex < chartPoints.length; ++monthIndex) {
                            const month = chartPoints[monthIndex]
                            const visualIndex = LayoutMirroring.enabled ? chartPoints.length - monthIndex - 1 : monthIndex
                            for (let column = 0; column < columns; ++column) {
                                const incomeTop = zero - height * month.income / domain
                                const expenseOrigin = chart.grouped || month.expenses < 0 ? zero : incomeTop
                                const expenseEnd = expenseOrigin - height * month.expenses / domain
                                const x = visualIndex * monthWidth + column * (cellWidth + cellGap) + 2
                                for (let row = 0; row < 10; ++row) {
                                    const y = row * cellHeight
                                    const cellBottom = y + cellHeight - cellGap
                                    context.fillStyle = gridColor
                                    context.fillRect(x, y, cellWidth, cellHeight - cellGap)
                                    const inkTop = Math.max(y, incomeTop)
                                    const inkBottom = Math.min(cellBottom, zero)
                                    if ((!chart.grouped || column === 0) && inkTop < inkBottom) {
                                        context.fillStyle = incomeColor
                                        context.fillRect(x, inkTop, cellWidth, inkBottom - inkTop)
                                    }
                                    const amberTop = Math.max(y, Math.min(expenseEnd, expenseOrigin))
                                    const amberBottom = Math.min(cellBottom, Math.max(expenseEnd, expenseOrigin))
                                    if ((!chart.grouped || column === 1) && amberTop < amberBottom) {
                                        context.fillStyle = expenseColor
                                        context.fillRect(x, amberTop, cellWidth, amberBottom - amberTop)
                                    }
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Repeater {
                        model: chart.points
                        delegate: ChartLabel {
                            id: month
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.preferredWidth: 1
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: Qt.locale().standaloneMonthName(Number(modelData.month.slice(5)) - 1, Locale.ShortFormat)
                            Accessible.name: qsTr("%1: Income %2, expenses %3").arg(text).arg(modelData.incomeText).arg(modelData.expensesText)
                            HoverHandler { id: hover }
                            ToolTip.visible: hover.hovered
                            ToolTip.text: month.Accessible.name
                        }
                    }
                }
            }
        }

        Rectangle {
            visible: !chart.grouped
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: chart.colors.edge
        }
        DashboardMetrics {
            visible: !chart.grouped
            Layout.fillWidth: true
            colors: chart.colors
            currency: chart.currency
            entries: [
                { label: qsTr("Income"), value: chart.summary.income, tone: chart.colors.positive },
                { label: qsTr("Expenses"), value: chart.summary.expenses, tone: chart.colors.caution },
                { label: qsTr("Net savings"), value: chart.summary.savings }
            ]
        }
    }
}
