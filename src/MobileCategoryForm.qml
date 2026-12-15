import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: form
    required property LedgerPalette colors
    required property var values
    required property string currency
    required property var iconOptions
    required property var colorOptions
    signal changed(string key, var value)
    spacing: 13

    readonly property var icons: [
        {value:"home",label:qsTr("Housing")}, {value:"food",label:qsTr("Food")},
        {value:"heart",label:qsTr("Healthcare")}, {value:"bus",label:qsTr("Transport")},
        {value:"bolt",label:qsTr("Utilities")}, {value:"video",label:qsTr("Entertainment")},
        {value:"education",label:qsTr("Education")}, {value:"bag",label:qsTr("Shopping")},
        {value:"gift",label:qsTr("Gifts")}, {value:"wifi",label:qsTr("Internet")},
        {value:"phone",label:qsTr("Phone")}, {value:"cart",label:qsTr("Groceries")}
    ].filter(option => form.iconOptions.some(item => item.value === option.value))
    readonly property var swatches: form.colorOptions.slice(-8).map((option, index) => ({
        value:option.value,label:[qsTr("Green"),qsTr("Blue"),qsTr("Orange"),qsTr("Purple"),
                                  qsTr("Yellow"),qsTr("Coral"),qsTr("Turquoise"),qsTr("Pink")][index]
    }))

    component FormLabel: Label {
        font.family: form.colors.family
        font.pixelSize: 11
        color: form.colors.muted
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
    }

    MobileSection {
        Layout.fillWidth: true
        colors: form.colors
        legend: qsTr("Preview")
        legendGlyph: "list"
        LedgerFrame {
            Layout.fillWidth: true
            Layout.preferredHeight: 74
            colors: form.colors
            color: form.colors.panel
            border.width: 1
            MobileSummaryRow {
                anchors.fill: parent
                anchors.margins: 11
                colors: form.colors
                title: form.values.name?.trim() || qsTr("Category name")
                subtitle: (form.values.type === "Income" ? qsTr("Income") : qsTr("Expense")) + " · " + qsTr("No transactions")
                amount: "0"
                qualifier: form.values.type === "Expense" && form.values.monthlyLimit?.trim()
                    ? qsTr("of %1").arg(form.values.monthlyLimit) : ""
                glyph: form.values.icon || "tag"
                tone: form.values.color || form.colors.accent
                filled: true
            }
        }
    }
    MobileSection {
        Layout.fillWidth: true
        colors: form.colors
        legend: qsTr("Details")
        legendGlyph: "list"
        FormLabel { text: qsTr("Type"); font.capitalization: Font.AllUppercase }
        MobileFormChoices {
            Layout.fillWidth: true
            colors: form.colors
            value: form.values.type || "Expense"
            options: [{value:"Expense",label:qsTr("Expense")},{value:"Income",label:qsTr("Income")}]
            onSelected: value => form.changed("type", value)
        }
        MobileFormField {
            Layout.fillWidth: true
            colors: form.colors
            label: qsTr("Name")
            fieldName: "mobileNewCategoryName"
            hint: qsTr("Category name")
            value: form.values.name || ""
            onEdited: value => form.changed("name", value)
        }
        MobileFormField {
            visible: form.values.type === "Expense"
            Layout.fillWidth: true
            colors: form.colors
            label: qsTr("Monthly budget (%1)").arg(form.currency)
            fieldName: "mobileNewCategoryBudget"
            hint: qsTr("Optional")
            value: form.values.monthlyLimit || ""
            inputHints: Qt.ImhFormattedNumbersOnly
            onEdited: value => form.changed("monthlyLimit", value)
        }
    }
    MobileSection {
        Layout.fillWidth: true
        colors: form.colors
        legend: qsTr("Icon")
        legendGlyph: "list"
        GridLayout {
            Layout.fillWidth: true
            columns: width < 270 ? 4 : 6
            columnSpacing: 6
            rowSpacing: 6
            Repeater {
                model: form.icons
                delegate: MobileIconButton {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 1
                    Layout.preferredHeight: 44
                    colors: form.colors
                    glyph: modelData.value
                    text: modelData.label
                    emphasized: form.values.icon === modelData.value
                    Accessible.selected: emphasized
                    objectName: "mobileCategoryIcon_" + modelData.value
                    onClicked: form.changed("icon", modelData.value)
                }
            }
        }
    }
    MobileSection {
        Layout.fillWidth: true
        colors: form.colors
        legend: qsTr("Color")
        legendGlyph: "list"
        GridLayout {
            Layout.fillWidth: true
            columns: 4
            columnSpacing: 8
            rowSpacing: 8
            Repeater {
                model: form.swatches
                delegate: Button {
                    id: swatch
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 1
                    Layout.preferredHeight: 42
                    topInset: 0
                    bottomInset: 0
                    padding: 0
                    Accessible.name: modelData.label
                    readonly property bool selected: form.values.color === modelData.value
                    Accessible.selected: selected
                    objectName: "mobileCategoryColor_" + modelData.value.slice(1)
                    onClicked: form.changed("color", modelData.value)
                    contentItem: Item {
                        LedgerGlyph {
                            anchors.centerIn: parent
                            visible: swatch.selected
                            ink: "#0c1b15"
                            symbol: "check"
                            width: 18
                            height: width
                        }
                    }
                    background: Rectangle {
                        color: swatch.modelData.value
                        border.width: swatch.selected || swatch.activeFocus ? 2 : 0
                        border.color: form.colors.ink
                    }
                }
            }
        }
    }
}
