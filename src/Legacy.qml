import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1000
    height: 690
    minimumWidth: 820
    minimumHeight: 642
    visible: true
    title: "Ledger"
    color: theme.background

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property color surface: Qt.tint(theme.background, Qt.alpha(theme.foreground, 0.045))
    readonly property color line: Qt.tint(theme.background, Qt.alpha(theme.foreground, 0.20))
    readonly property color muted: Qt.tint(theme.background, Qt.alpha(theme.foreground, 0.74))
    readonly property bool modalOpen: help.visible || confirm.visible || deletion.visible
    readonly property bool dirty: description.text !== originalDescription || amount.text !== originalAmount
                                  || entryDate.text !== originalDate || income.checked !== originalIncome
                                  || transactionCategory.text !== originalCategory
    readonly property bool canChangeHistory: !dirty && !budgetBoard.dirty && !modalOpen
    property int page: 0
    property bool closeApproved: false
    property string editingId: ""
    property string originalDescription: ""
    property string originalAmount: ""
    property string originalDate: today()
    property bool originalIncome: false
    property string originalCategory: ""

    function today(): string {
        const now = new Date()
        return now.getFullYear() + "-" + String(now.getMonth() + 1).padStart(2, "0")
                + "-" + String(now.getDate()).padStart(2, "0")
    }

    function money(cents: real, language: string): string {
        return (cents / 100).toLocaleString(Qt.locale(language), "f", 2)
    }

    function displayDate(iso: string, language: string): string {
        return new Date(iso + "T12:00:00").toLocaleDateString(Qt.locale(language), Locale.ShortFormat)
    }

    function resetForm() {
        editingId = ""
        originalDescription = ""
        originalAmount = ""
        originalDate = today()
        originalIncome = false
        originalCategory = ""
        restoreForm()
    }

    function restoreForm() {
        description.text = originalDescription
        amount.text = originalAmount
        transactionCategory.text = originalCategory
        entryDate.text = originalDate
        income.checked = originalIncome
        expense.checked = !originalIncome
        backend.clearValidation()
    }

    function editEntry(entry: var) {
        editingId = entry.id
        originalDescription = entry.description
        originalAmount = (Math.abs(entry.cents) / 100).toFixed(2)
        originalDate = entry.date
        originalIncome = entry.cents > 0
        originalCategory = entry.category
        restoreForm()
        description.forceActiveFocus()
    }

    function selectEntry(entry: var) {
        if (editingId === entry.id)
            return
        if (dirty) {
            confirm.quitting = false
            confirm.nextEntry = entry
            confirm.open()
        } else {
            editEntry(entry)
        }
    }

    function saveEntry() {
        if (backend.saveEntry(editingId, description.text, entryDate.text, amount.text, income.checked, transactionCategory.text)) {
            resetForm()
            history.forceActiveFocus()
        }
    }

    function updateHistory(redo: bool) {
        if (redo ? backend.redo() : backend.undo()) {
            resetForm()
            budgetBoard.editCategory("", 0)
        }
    }

    onClosing: close => {
        if ((dirty || budgetBoard.dirty) && !closeApproved) {
            close.accepted = false
            confirm.quitting = true
            confirm.open()
        }
    }

    Shortcut { sequence: "F1"; enabled: !confirm.visible; onActivated: help.opened ? help.close() : help.open() }
    Shortcut { sequence: "Ctrl+?"; enabled: !confirm.visible; onActivated: help.opened ? help.close() : help.open() }
    Shortcut { sequence: "Ctrl+Q"; onActivated: win.close() }
    Shortcut { sequence: "Ctrl+W"; onActivated: win.close() }
    Shortcut { sequence: "Ctrl+B"; enabled: !win.modalOpen; onActivated: win.page = 1 - win.page }
    Shortcut {
        sequence: "Ctrl+N"
        enabled: !win.modalOpen
        onActivated: {
            win.page = 0
            if (!win.dirty)
                win.resetForm()
            description.forceActiveFocus()
        }
    }
    Shortcut { sequence: "Ctrl+L"; enabled: !win.modalOpen; onActivated: { win.page = 0; history.forceActiveFocus() } }
    Shortcut {
        sequence: "Return"
        enabled: !win.modalOpen && history.activeFocus && history.currentIndex >= 0
        onActivated: win.selectEntry(backend.entries[history.currentIndex])
    }
    Shortcut { sequence: "Ctrl+D"; enabled: win.page === 0 && !!win.editingId && !win.modalOpen; onActivated: deletion.open() }
    Shortcut { sequence: "Ctrl+S"; enabled: !win.modalOpen && (win.page === 0 ? save.enabled : budgetBoard.canSave)
        onActivated: win.page === 0 ? win.saveEntry() : budgetBoard.saveLimit() }
    Shortcut {
        sequence: "Ctrl+Z"
        enabled: backend.canUndo && win.canChangeHistory && !budgetBoard.editing
                 && !description.activeFocus && !amount.activeFocus && !entryDate.activeFocus
                 && !transactionCategory.editing
        onActivated: win.updateHistory(false)
    }
    Shortcut {
        sequence: "Ctrl+Shift+Z"
        enabled: backend.canRedo && win.canChangeHistory && !budgetBoard.editing
                 && !description.activeFocus && !amount.activeFocus && !entryDate.activeFocus
                 && !transactionCategory.editing
        onActivated: win.updateHistory(true)
    }

    component LedgerButton: Button {
        Material.roundedScale: theme.radius
    }

    component PageButton: LedgerButton {
        id: pageButton
        required property int pageIndex
        highlighted: win.page === pageIndex
        onClicked: win.page = pageIndex
        contentItem: LedgerLabel {
            text: pageButton.text
            color: pageButton.highlighted ? theme.accentForeground : theme.foreground
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: theme.radius
            implicitHeight: 38
            color: pageButton.highlighted ? theme.accent
                   : pageButton.activeFocus || pageButton.hovered ? win.line : "transparent"
        }
    }

    component LedgerLabel: Label {
        color: theme.foreground
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignLeft
    }

    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 16

            RowLayout {
                Layout.fillWidth: true
                LedgerLabel {
                    text: "Ledger"
                    font.pixelSize: 30
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                }
                PageButton { text: qsTr("Transactions"); pageIndex: 0 }
                PageButton { text: qsTr("Budget"); pageIndex: 1 }
                LedgerButton { text: qsTr("Shortcuts"); onClicked: help.open() }
            }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: win.page

                ColumnLayout {
                    spacing: 16

                    RowLayout {
                        spacing: 12
                        Repeater {
                            model: [
                                { title: qsTr("Balance"), cents: backend.income - backend.expenses },
                                { title: qsTr("Income"), cents: backend.income },
                                { title: qsTr("Expenses"), cents: backend.expenses }
                            ]
                            delegate: Rectangle {
                                id: card
                                required property int index
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.preferredHeight: 91
                                color: win.surface
                                radius: theme.radius
                                border.color: card.index === 0 ? theme.accent : win.line

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 4
                                    LedgerLabel {
                                        text: card.modelData.title
                                        color: win.muted
                                        font.pixelSize: 13
                                    }
                                    LedgerLabel {
                                        Layout.fillWidth: true
                                        text: backend.ready
                                              ? qsTr("%1 LKR").arg(win.money(card.modelData.cents, translator.language))
                                              : "—"
                                        elide: Text.ElideRight
                                        font.pixelSize: 23
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillHeight: true
                        spacing: 16

                        ColumnLayout {
                            Layout.fillHeight: true
                            Layout.fillWidth: true
                            spacing: 8
                            RowLayout {
                                Layout.fillWidth: true
                                LedgerLabel {
                                    text: qsTr("Transactions")
                                    font.pixelSize: 20
                                    font.weight: Font.DemiBold
                                    Layout.fillWidth: true
                                }
                                LedgerButton {
                                    text: qsTr("Undo")
                                    enabled: backend.canUndo && win.canChangeHistory
                                    onClicked: win.updateHistory(false)
                                }
                                LedgerButton {
                                    text: qsTr("Redo")
                                    enabled: backend.canRedo && win.canChangeHistory
                                    onClicked: win.updateHistory(true)
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                color: win.surface
                                radius: theme.radius
                                border.color: win.line

                                ListView {
                                    id: history
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    clip: true
                                    model: backend.ready ? backend.entries : []
                                    keyNavigationEnabled: true
                                    activeFocusOnTab: true
                                    ScrollBar.vertical: ScrollBar { }
                                    delegate: ItemDelegate {
                                        id: row
                                        required property var modelData
                                        width: ListView.view.width
                                        height: 58
                                        highlighted: win.editingId === modelData.id
                                                     || (history.activeFocus && ListView.isCurrentItem)
                                        Material.roundedScale: theme.radius
                                        Accessible.name: modelData.description
                                        onClicked: win.selectEntry(modelData)
                                        contentItem: RowLayout {
                                            spacing: 8
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2
                                                LedgerLabel {
                                                    Layout.fillWidth: true
                                                    text: row.modelData.description
                                                    elide: Text.ElideRight
                                                    font.weight: Font.Medium
                                                }
                                                LedgerLabel {
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideRight
                                                    text: qsTr("%1 · %2").arg(win.displayDate(row.modelData.date, translator.language))
                                                             .arg(row.modelData.category || qsTr("Uncategorized"))
                                                    color: win.muted
                                                    font.pixelSize: 12
                                                }
                                            }
                                            LedgerLabel {
                                                text: row.modelData.cents > 0
                                                      ? "+" + win.money(row.modelData.cents, translator.language)
                                                      : win.money(row.modelData.cents, translator.language)
                                                font.weight: Font.DemiBold
                                            }
                                        }
                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            width: parent.width
                                            height: 1
                                            color: win.line
                                        }
                                    }
                                }

                                LedgerLabel {
                                    anchors.centerIn: parent
                                    width: parent.width - 28
                                    visible: history.count === 0 && backend.ready
                                    text: qsTr("Your transactions will appear here.")
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.WordWrap
                                    color: win.muted
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillHeight: true
                            Layout.preferredWidth: Math.max(300, Math.min(360, win.width * 0.36))
                            color: win.surface
                            border.color: win.line
                            radius: theme.radius

                            ScrollView {
                                id: formScroll
                                anchors.fill: parent
                                anchors.margins: 16
                                contentWidth: availableWidth
                                clip: true

                                ColumnLayout {
                                    width: formScroll.availableWidth
                                    enabled: backend.ready
                                    spacing: 8

                                    LedgerLabel {
                                        text: win.editingId ? qsTr("Edit transaction") : qsTr("New transaction")
                                        font.pixelSize: 20
                                        font.weight: Font.DemiBold
                                        Layout.fillWidth: true
                                    }

                                    ButtonGroup { id: typeGroup }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        RadioButton {
                                            id: expense
                                            text: qsTr("Expense")
                                            checked: true
                                            ButtonGroup.group: typeGroup
                                            Material.roundedScale: theme.radius
                                        }
                                        RadioButton {
                                            id: income
                                            text: qsTr("Income")
                                            ButtonGroup.group: typeGroup
                                            Material.roundedScale: theme.radius
                                        }
                                    }

                                    TextField {
                                        id: description
                                        objectName: "description"
                                        Layout.fillWidth: true
                                        placeholderText: qsTr("Description")
                                        maximumLength: 100
                                        Material.roundedScale: theme.radius
                                        placeholderTextColor: win.muted
                                        Keys.onReturnPressed: amount.forceActiveFocus()
                                    }
                                    TextField {
                                        id: amount
                                        objectName: "amount"
                                        Layout.fillWidth: true
                                        placeholderText: qsTr("Amount (LKR)")
                                        inputMethodHints: Qt.ImhFormattedNumbersOnly
                                        maximumLength: 12
                                        Material.roundedScale: theme.radius
                                        placeholderTextColor: win.muted
                                        Keys.onReturnPressed: entryDate.forceActiveFocus()
                                    }
                                    TextField {
                                        id: entryDate
                                        objectName: "entryDate"
                                        Layout.fillWidth: true
                                        placeholderText: qsTr("Date (YYYY-MM-DD)")
                                        text: win.originalDate
                                        maximumLength: 10
                                        Material.roundedScale: theme.radius
                                        placeholderTextColor: win.muted
                                        Keys.onReturnPressed: if (save.enabled) win.saveEntry()
                                    }

                                    CategoryField {
                                        id: transactionCategory
                                        objectName: "transactionCategory"
                                        Layout.fillWidth: true
                                        placeholderText: qsTr("Category (optional)")
                                        onAccepted: if (save.enabled) win.saveEntry()
                                    }

                                    LedgerButton {
                                        id: save
                                        objectName: "saveTransaction"
                                        Layout.fillWidth: true
                                        text: win.editingId ? qsTr("Save changes") : qsTr("Add transaction")
                                        highlighted: true
                                        enabled: backend.ready && win.dirty
                                        onClicked: win.saveEntry()
                                        background: Rectangle {
                                            implicitHeight: 38
                                            radius: theme.radius
                                            color: !save.enabled ? win.line
                                                   : save.down ? Qt.tint(theme.accent, Qt.alpha(theme.background, 0.24))
                                                   : save.hovered ? Qt.tint(theme.accent, Qt.alpha(theme.background, 0.10))
                                                   : theme.accent
                                        }
                                        contentItem: LedgerLabel {
                                            text: save.text
                                            font: save.font
                                            color: save.enabled ? theme.accentForeground : win.muted
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: !!win.editingId
                                        LedgerButton {
                                            text: qsTr("Cancel edit")
                                            Layout.fillWidth: true
                                            onClicked: win.resetForm()
                                        }
                                        LedgerButton {
                                            text: qsTr("Delete")
                                            Layout.fillWidth: true
                                            onClicked: deletion.open()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                BudgetBoard {
                    id: budgetBoard
                    surface: win.surface
                    line: win.line
                    muted: win.muted
                    canChangeHistory: win.canChangeHistory
                    rightToLeft: win.rightToLeft
                    onUndoRequested: win.updateHistory(false)
                    onRedoRequested: win.updateHistory(true)
                }
            }

            RowLayout {
                visible: error.text.length > 0
                LedgerLabel {
                    id: error
                    Layout.fillWidth: true
                    text: backend.error
                    wrapMode: Text.WordWrap
                    font.pixelSize: 13
                }
                LedgerButton {
                    text: qsTr("Reload ledger")
                    visible: backend.needsReload
                    onClicked: backend.reload()
                }
            }
        }
    }

    component LedgerDialog: Dialog {
        anchors.centerIn: Overlay.overlay
        width: Math.min(410, win.width - 32)
        modal: true
        focus: true
        Material.roundedScale: theme.radius
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.52) }
        background: Rectangle {
            color: theme.background
            radius: theme.radius
            border.color: win.line
        }
    }

    LedgerDialog {
        id: help
        objectName: "help"
        title: qsTr("Keyboard shortcuts")
        footer: DialogButtonBox {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            LedgerButton {
                text: qsTr("Close")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
        }
        ColumnLayout {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            spacing: 8

            Repeater {
                model: [
                    { key: "Ctrl+N", action: qsTr("Focus the transaction form") },
                    { key: "Ctrl+S", action: qsTr("Save transaction or category limit") },
                    { key: "Ctrl+B", action: qsTr("Switch between transactions and budget") },
                    { key: "Ctrl+L", action: qsTr("Focus transaction history") },
                    { key: "↑ / ↓ / Enter", action: qsTr("Choose a transaction to edit") },
                    { key: "Ctrl+D", action: qsTr("Delete selected transaction") },
                    { key: "Ctrl+Z", action: qsTr("Undo a saved change") },
                    { key: "Ctrl+Shift+Z", action: qsTr("Redo a saved change") },
                    { key: "F1 / Ctrl+?", action: qsTr("Show keyboard shortcuts") },
                    { key: "Ctrl+Q / Ctrl+W", action: qsTr("Close Ledger") }
                ]
                delegate: RowLayout {
                    required property var modelData
                    LedgerLabel {
                        Layout.preferredWidth: 125
                        text: modelData.key
                        color: theme.accent
                    }
                    LedgerLabel {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: modelData.action
                    }
                }
            }
        }
    }

    LedgerDialog {
        id: confirm
        objectName: "confirm"
        property bool quitting: false
        property var nextEntry: null
        title: qsTr("Discard unsaved changes?")
        closePolicy: Popup.CloseOnEscape
        footer: DialogButtonBox {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            LedgerButton {
                text: qsTr("Keep editing")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
            LedgerButton {
                text: qsTr("Discard")
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
        onAccepted: {
            if (quitting) {
                win.closeApproved = true
                win.close()
            } else {
                win.editEntry(nextEntry)
            }
        }
    }

    LedgerDialog {
        id: deletion
        objectName: "deletion"
        title: qsTr("Delete this transaction?")
        closePolicy: Popup.CloseOnEscape
        footer: DialogButtonBox {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            LedgerButton {
                text: qsTr("Cancel")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
            LedgerButton {
                text: qsTr("Delete")
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
        onAccepted: if (backend.removeEntry(win.editingId)) win.resetForm()
    }
}
