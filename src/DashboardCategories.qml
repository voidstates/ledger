import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

LedgerFrame {
    id: categories
    required property var spending
    required property string currency
    property string caption: qsTr("spent")
    property string emptyText: qsTr("No spending in this month.")
    property var overview: []
    property string switchObjectName: ""
    signal switchRequested()
    legend: qsTr("Categories")
    legendGlyph: "pie"
    implicitHeight: slices.length || overview.length ? 148 : 61
    readonly property var slices: spending.slices || []
    readonly property var swatches: [colors.positive, colors.light ? "#156f94" : "#56c6e3",
                                     colors.caution, colors.light ? "#7645a8" : "#c89af9"]

    function amount(value: string): string {
        const prefix = currency + " "
        return value.startsWith(prefix) ? value.slice(prefix.length) : value
    }

    function categoryCaption(name: string): string {
        switch (name) {
        case "Food & Groceries": return qsTr("Food")
        case "Healthcare": return qsTr("Health")
        case "Transportation": return qsTr("Transport")
        default: return name || qsTr("Other")
        }
    }

    function categoryGlyph(name: string): string {
        switch (name) {
        case "Housing": return "home"
        case "Food & Groceries": return "bag"
        case "Healthcare": return "heart"
        case "Utilities": return "bolt"
        case "Shopping": return "bag"
        case "Transportation": return "transactions"
        default: return "pie"
        }
    }

    component CategoryLabel: Label {
        color: categories.colors.ink
        font.family: categories.colors.family
        font.pixelSize: 11
        textFormat: Text.PlainText
    }

    CategoryLabel {
        visible: !categories.slices.length && !categories.overview.length
        anchors.fill: parent
        anchors.margins: 12
        text: categories.emptyText
        color: categories.colors.muted
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.Wrap
    }

    RowLayout {
        visible: categories.slices.length > 0 || categories.overview.length > 0
        anchors.fill: parent
        anchors.margins: 15
        anchors.topMargin: 20
        spacing: 13
        TapHandler { enabled: categories.overview.length > 0; onTapped: categories.switchRequested() }

        Item {
            id: ring
            Layout.preferredWidth: Math.min(101, categories.width * 0.29)
            Layout.preferredHeight: Layout.preferredWidth
            Canvas {
                id: donut
                objectName: "mobileCategoryDonut"
                anchors.fill: parent
                readonly property var entries: categories.slices
                readonly property var sliceColors: categories.swatches
                onEntriesChanged: requestPaint()
                onSliceColorsChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const context = getContext("2d")
                    context.reset()
                    const thickness = width * 0.11
                    const radius = (width - thickness) / 2 - 1
                    if (radius <= 0)
                        return
                    context.lineWidth = thickness
                    context.beginPath()
                    context.strokeStyle = categories.colors.panel
                    context.arc(width / 2, height / 2, radius, 0, Math.PI * 2)
                    context.stroke()
                    let start = -Math.PI / 2
                    for (let index = 0; index < entries.length; ++index) {
                        const arc = entries[index].share * Math.PI * 2
                        const gap = entries.length > 1 ? Math.min(0.04, arc * 0.15) : 0
                        context.beginPath()
                        context.strokeStyle = sliceColors[index]
                        context.arc(width / 2, height / 2, radius, start + gap, start + arc - gap)
                        context.stroke()
                        start += arc
                    }
                }
            }
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width * 0.73
                spacing: 1
                CategoryLabel {
                    Layout.fillWidth: true
                    text: categories.amount(categories.spending.total || "")
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 8
                    horizontalAlignment: Text.AlignHCenter
                }
                CategoryLabel {
                    Layout.alignment: Qt.AlignHCenter
                    text: categories.caption
                    font.pixelSize: 10
                    color: categories.colors.muted
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 7
            Repeater {
                model: categories.overview
                delegate: ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 2
                    CategoryLabel { Layout.fillWidth: true; text: modelData.label; color: categories.colors.muted; elide: Text.ElideRight }
                    CategoryLabel { Layout.fillWidth: true; text: modelData.value; color: modelData.tone || categories.colors.ink; font.pixelSize: 16; font.bold: true; elide: Text.ElideRight }
                }
            }
            Repeater {
                model: categories.overview.length ? [] : categories.slices
                delegate: RowLayout {
                    id: entry
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 5
                    Rectangle {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        radius: 5
                        color: categories.swatches[entry.index]
                        LedgerGlyph {
                            anchors.centerIn: parent
                            symbol: categories.categoryGlyph(entry.modelData.label)
                            ink: categories.colors.light ? "white" : categories.colors.canvas
                            width: 12
                            height: width
                        }
                    }
                    CategoryLabel {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: categories.categoryCaption(entry.modelData.label)
                        Accessible.name: entry.modelData.label || text
                        elide: Text.ElideRight
                    }
                    CategoryLabel {
                        Layout.preferredWidth: implicitWidth
                        Layout.maximumWidth: categories.width * 0.25
                        text: categories.amount(entry.modelData.amount)
                        horizontalAlignment: Text.AlignRight
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 8
                        elide: Text.ElideRight
                    }
                    CategoryLabel {
                        Layout.preferredWidth: 29
                        text: qsTr("%1%").arg(Math.round(entry.modelData.share * 100).toLocaleString(Qt.locale(), "f", 0))
                        horizontalAlignment: Text.AlignRight
                        color: categories.colors.muted
                    }
                }
            }
        }
    }
    ToolButton {
        objectName: categories.switchObjectName
        visible: categories.overview.length > 0
        anchors.right: parent.right
        anchors.rightMargin: 13
        y: -13
        height: 26
        text: qsTr("Tap to switch")
        Accessible.name: qsTr("Switch income and expenses")
        onClicked: categories.switchRequested()
        contentItem: CategoryLabel { text: qsTr("Tap to switch"); color: categories.colors.muted; verticalAlignment: Text.AlignVCenter }
        background: Rectangle { color: categories.colors.canvas }
    }
}
