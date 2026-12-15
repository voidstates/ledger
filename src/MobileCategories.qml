import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: page
    required property LedgerPalette colors
    required property var model
    required property bool rightToLeft
    property bool income: false
    readonly property var figures: (income ? model.mobileCategories?.income : model.mobileCategories?.expenses) || ({})
    readonly property var shades: [colors.accent, "#56c6e3", colors.caution, "#c89af9", "#e6d061", "#f17e70", "#7bdbd0", "#df9de0"]
    signal monthRequested()
    signal shiftRequested(int step)
    signal categoryRequested(string category, string preset)
    signal tagsRequested()
    spacing: 19
    component Mono: Label {
        color: page.colors.ink
        font.family: page.colors.family
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 10
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 4
            Mono { Layout.fillWidth: true; text: qsTr("Categories"); font.pixelSize: 25; font.bold: true; Accessible.role: Accessible.Heading }
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                LedgerButton {
                    colors: page.colors
                    text: page.rightToLeft ? "›" : "‹"
                    Accessible.name: qsTr("Previous month")
                    onClicked: page.shiftRequested(-1)
                }
                ToolButton {
                    id: monthButton
                    Layout.fillWidth: true
                    text: page.model.monthLabel || ""
                    Accessible.name: qsTr("Choose month")
                    onClicked: page.monthRequested()
                    contentItem: Mono { text: monthButton.text; color: page.colors.muted; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { color: monthButton.activeFocus || monthButton.down ? page.colors.hover : "transparent" }
                }
                LedgerButton {
                    colors: page.colors
                    text: page.rightToLeft ? "‹" : "›"
                    Accessible.name: qsTr("Next month")
                    onClicked: page.shiftRequested(1)
                }
                Item { Layout.fillWidth: true }
            }
        }
        LedgerButton {
            objectName: "mobileAddCategory"
            colors: page.colors
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44
            emphasized: true
            text: "+"
            Accessible.name: qsTr("Add category")
            onClicked: page.categoryRequested("", page.income ? "Income" : "Expense")
        }
    }
    DashboardCategories {
        id: overviewIcons
        objectName: "mobileCategoriesOverview"
        switchObjectName: "mobileCategorySwitch"
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        colors: page.colors
        legend: qsTr("Overview")
        spending: page.figures.donut || ({})
        currency: page.model.currency || ""
        caption: page.income ? qsTr("expected") : qsTr("spent")
        overview: page.income ? [
            {label: qsTr("Received"), value: page.figures.received || "—", tone: page.colors.positive},
            {label: qsTr("Still expected"), value: page.figures.left || "—"}
        ] : [
            {label: page.figures.hasLimits ? qsTr("Budget") : qsTr("Planned"), value: page.figures.total || "—"},
            {label: qsTr("Left"), value: page.figures.left || "—", tone: page.colors.positive}
        ]
        onSwitchRequested: page.income = !page.income
    }
    LedgerFrame {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        implicitHeight: listing.implicitHeight + 35
        colors: page.colors
        legend: page.income ? qsTr("Income categories") : qsTr("Categories")
        legendGlyph: "menu"
        ColumnLayout {
            id: listing
            anchors.fill: parent
            anchors.margins: 15
            anchors.topMargin: 20
            spacing: 9
            Mono { visible: !(page.figures.rows || []).length; text: qsTr("No categories."); color: page.colors.muted }
            Repeater {
                model: page.figures.rows || []
                delegate: ColumnLayout {
                    id: category
                    required property int index
                    required property var modelData
                    readonly property color shade: modelData.color || page.shades[index % page.shades.length]
                    Layout.fillWidth: true
                    spacing: 4
                    MobileSummaryRow {
                        Layout.fillWidth: true
                        colors: page.colors
                        title: category.modelData.name
                        subtitle: category.modelData.count ? qsTr("%n transactions", "", category.modelData.count) : qsTr("No transactions")
                        amount: category.modelData.amount
                        qualifier: category.modelData.limit
                            ? qsTr("of %1 · %2%").arg(category.modelData.limit).arg(Math.round(category.modelData.ratio * 100).toLocaleString(Qt.locale(), "f", 0))
                            : page.income ? qsTr("No target set") : qsTr("No budget set")
                        glyph: category.modelData.icon === "tag" ? overviewIcons.categoryGlyph(category.modelData.name) : category.modelData.icon
                        tone: category.shade
                        filled: true
                        onClicked: if (category.modelData.id) page.categoryRequested(category.modelData.id, "")
                    }
                    MobileSegments { Layout.fillWidth: true; colors: page.colors; fraction: category.modelData.ratio; fill: category.shade }
                    Rectangle {
                        visible: category.index + 1 < (page.figures.rows || []).length
                        Layout.fillWidth: true
                        Layout.topMargin: 5
                        Layout.preferredHeight: 1
                        color: page.colors.edge
                    }
                }
            }
        }
    }
    LedgerButton { colors: page.colors; text: qsTr("Manage tags"); onClicked: page.tagsRequested() }
}
