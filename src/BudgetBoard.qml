import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ColumnLayout {
    id: board
    required property color surface
    required property color line
    required property color muted
    required property bool canChangeHistory
    required property bool rightToLeft
    readonly property var budget: backend.monthlyBudget
    readonly property bool dirty: category.text !== savedCategory || limit.text !== savedLimit
    readonly property bool canSave: save.enabled
    readonly property bool editing: category.editing || limit.activeFocus
    signal undoRequested()
    signal redoRequested()
    property string savedCategory: ""
    property string savedLimit: ""

    function money(cents: real): string {
        return (cents / 100).toLocaleString(Qt.locale(translator.language), "f", 2)
    }

    function amount(cents: real): string {
        return qsTr("%1 LKR").arg(money(cents))
    }

    function editCategory(name: string, cents: real) {
        savedCategory = name
        savedLimit = cents > 0 ? (cents / 100).toFixed(2) : ""
        category.text = savedCategory
        limit.text = savedLimit
        backend.clearValidation()
    }

    function saveLimit() {
        if (backend.setBudget(backend.budgetMonth, category.text, limit.text))
            editCategory("", 0)
    }

    function stepMonth(offset: int) {
        backend.shiftBudgetMonth(offset)
        editCategory("", 0)
    }

    spacing: 14

    component BudgetLabel: Label {
        textFormat: Text.PlainText
        color: theme.foreground
        horizontalAlignment: Text.AlignLeft
    }

    component BudgetButton: Button {
        Material.roundedScale: theme.radius
    }

    RowLayout {
        Layout.fillWidth: true
        BudgetLabel {
            Layout.fillWidth: true
            text: qsTr("Monthly budget")
            font.pixelSize: 23
            font.weight: Font.DemiBold
        }
        BudgetButton {
            text: qsTr("Undo")
            enabled: backend.canUndo && board.canChangeHistory
            onClicked: board.undoRequested()
        }
        BudgetButton {
            text: qsTr("Redo")
            enabled: backend.canRedo && board.canChangeHistory
            onClicked: board.redoRequested()
        }
        BudgetButton {
            text: board.rightToLeft ? "›" : "‹"
            Accessible.name: qsTr("Previous month")
            enabled: !board.dirty && backend.budgetMonth !== "0001-01"
            onClicked: board.stepMonth(-1)
        }
        BudgetLabel {
            Layout.preferredWidth: 145
            Layout.alignment: Qt.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            text: new Date(backend.budgetMonth + "-01T12:00:00")
                  .toLocaleDateString(Qt.locale(translator.language), "MMMM yyyy")
        }
        BudgetButton {
            text: board.rightToLeft ? "‹" : "›"
            Accessible.name: qsTr("Next month")
            enabled: !board.dirty && backend.budgetMonth !== "9999-12"
            onClicked: board.stepMonth(1)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Repeater {
            model: [
                { title: qsTr("Planned"), cents: board.budget.plannedCents },
                { title: qsTr("Spent"), cents: board.budget.spentCents },
                { title: qsTr("Remaining"), cents: board.budget.remainingCents },
                { title: qsTr("Income"), cents: board.budget.incomeCents }
            ]
            delegate: Rectangle {
                id: card
                required property var modelData
                required property int index
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: 78
                color: board.surface
                border.color: index === 2 ? theme.accent : board.line
                radius: theme.radius

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    BudgetLabel { text: card.modelData.title; color: board.muted }
                    BudgetLabel {
                        Layout.fillWidth: true
                        text: backend.ready ? board.amount(card.modelData.cents) : "—"
                        elide: Text.ElideRight
                        font.pixelSize: 19
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 14

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: board.surface
            border.color: board.line
            radius: theme.radius

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    BudgetLabel { text: qsTr("Category"); Layout.fillWidth: true }
                    BudgetLabel { text: qsTr("Planned"); Layout.preferredWidth: 100 }
                    BudgetLabel { text: qsTr("Spent"); Layout.preferredWidth: 100 }
                    BudgetLabel { text: qsTr("Remaining"); Layout.preferredWidth: 100 }
                }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: board.line }

                ListView {
                    id: categoryRows
                    objectName: "budgetCategories"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    model: backend.ready ? board.budget.categories : []
                    clip: true
                    ScrollBar.vertical: ScrollBar {}
                    delegate: ItemDelegate {
                        id: row
                        required property var modelData
                        width: ListView.view.width
                        height: 46
                        padding: 0
                        enabled: !board.dirty && !!modelData.category
                        highlighted: !!modelData.category && modelData.category === board.savedCategory
                        Material.roundedScale: theme.radius
                        Accessible.name: modelData.category || qsTr("Uncategorized")
                        onClicked: {
                            board.editCategory(modelData.category, modelData.plannedCents)
                            limit.forceActiveFocus()
                        }
                        contentItem: RowLayout {
                            BudgetLabel {
                                Layout.fillWidth: true
                                text: row.modelData.category || qsTr("Uncategorized")
                                elide: Text.ElideRight
                            }
                            BudgetLabel {
                                text: row.modelData.plannedCents ? board.money(row.modelData.plannedCents) : "—"
                                Layout.preferredWidth: 100
                                elide: Text.ElideRight
                            }
                            BudgetLabel {
                                text: board.money(row.modelData.spentCents)
                                Layout.preferredWidth: 100
                                elide: Text.ElideRight
                            }
                            BudgetLabel {
                                text: board.money(row.modelData.remainingCents)
                                Layout.preferredWidth: 100
                                elide: Text.ElideRight
                                font.bold: row.modelData.remainingCents < 0
                            }
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: board.line
                        }
                    }
                    BudgetLabel {
                        anchors.centerIn: parent
                        width: parent.width - 20
                        visible: categoryRows.count === 0 && backend.ready
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: qsTr("Add a category limit to start planning this month.")
                        color: board.muted
                    }
                }
            }
        }

        Rectangle {
            Layout.preferredWidth: 244
            Layout.fillHeight: true
            color: board.surface
            border.color: board.line
            radius: theme.radius

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                enabled: backend.ready
                spacing: 8

                BudgetLabel {
                    Layout.fillWidth: true
                    text: qsTr("Category limit")
                    font.pixelSize: 19
                    font.weight: Font.DemiBold
                }
                CategoryField {
                    id: category
                    objectName: "budgetCategory"
                    Layout.fillWidth: true
                    placeholderText: qsTr("Category")
                    onAccepted: limit.forceActiveFocus()
                }
                TextField {
                    id: limit
                    objectName: "budgetLimit"
                    Layout.fillWidth: true
                    placeholderText: qsTr("Limit (LKR)")
                    placeholderTextColor: board.muted
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                    maximumLength: 12
                    Material.roundedScale: theme.radius
                    onAccepted: if (save.enabled) board.saveLimit()
                }
                BudgetButton {
                    id: save
                    objectName: "saveBudget"
                    Layout.fillWidth: true
                    text: qsTr("Save limit")
                    enabled: !!category.text.trim() && !!limit.text.trim() && board.dirty
                    onClicked: board.saveLimit()
                }
                BudgetLabel {
                    Layout.fillWidth: true
                    text: qsTr("Enter 0 to remove a limit.")
                    color: board.muted
                    wrapMode: Text.WordWrap
                }
                BudgetButton {
                    Layout.fillWidth: true
                    text: qsTr("Clear form")
                    enabled: !!category.text || !!limit.text
                    onClicked: board.editCategory("", 0)
                }
                Item { Layout.fillHeight: true }
            }
        }
    }
}
