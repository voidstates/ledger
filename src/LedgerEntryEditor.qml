import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Dialog {
    id: dialog
    required property var app
    readonly property var amountInput: amountField
    property bool showAllIcons: !app.mobile
    readonly property real keyboardTop: Qt.inputMethod.visible && Qt.inputMethod.keyboardRectangle.height > 0 && Qt.inputMethod.keyboardRectangle.y > app.systemTopInset + 180 ? Qt.inputMethod.keyboardRectangle.y : app.height
    readonly property real availableSpace: app.mobile ? Math.max(180, Math.min(app.usableHeight, keyboardTop - app.systemTopInset)) : app.height
    readonly property string table: app.editTable
    readonly property bool transaction: table === "transactions"
    readonly property bool iconSelection: table === "accounts" || table === "debts"
    readonly property bool category: table === "categories"
    readonly property color amountFill: transaction ? (typeField.currentText === "income" ? LedgerStyle.neon : typeField.currentText === "transfer" ? "#7C3AED" : "#DC2626") : ["plans", "budgets"].includes(table) ? LedgerStyle.ink : LedgerStyle.neon
    readonly property color amountInk: amountFill === LedgerStyle.neon ? LedgerStyle.ink : LedgerStyle.paper
    readonly property var iconOptions: ["wallet", "home", "basket", "star", "savings", "chart", "calendar", "coin", "coffee", "transport", "health", "shopping", "travel", "education", "gift", "jar", "subscription", "loan", "spotify", "claude", "money", "gym", "pool", "grocery", "store", "salary", "freelance", "investment", "wifi", "phone", "cloud", "bolt", "card", "exchange", "shield", "computer", "flight"]
    readonly property var suggested: table === "accounts" ? ["loan", "card", "savings", "wallet", "money", "exchange"] : table === "debts" ? ["loan", "card", "education", "home", "transport", "money"] : table === "bills" ? ["wifi", "home", "cloud", "spotify", "bolt", "loan"] : table === "goals" ? ["flight", "shield", "grocery", "coffee", "home", "computer"] : table === "categories" ? ["shopping", "coffee", "home", "transport", "health", "salary"] : ["coffee", "grocery", "home", "transport", "travel", "salary"]
    readonly property string recordTitle: table === "transactions" ? qsTr("Add transaction") : table === "plans" ? qsTr("Add upcoming") : table === "accounts" ? qsTr("Add account") : table === "categories" ? qsTr("Add category") : table === "goals" ? qsTr("Add goal") : table === "budgets" ? qsTr("Add budget") : table === "bills" ? qsTr("Add bill") : qsTr("Add loan")
    readonly property string saveLabel: table === "transactions" ? qsTr("Save transaction") : table === "plans" ? qsTr("Save upcoming") : table === "accounts" ? qsTr("Save account") : table === "categories" ? qsTr("Save category") : table === "goals" ? qsTr("Save goal") : table === "budgets" ? qsTr("Save budget") : table === "bills" ? qsTr("Save bill") : qsTr("Save loan")
    objectName: "editor"
    parent: Overlay.overlay
    x: (parent.width - width) / 2
    y: app.systemTopInset + Math.max(8, (availableSpace - height) / 2)
    width: Math.min(448, app.width - 32)
    height: Math.max(180, Math.min(availableSpace - 16, 860, formBody.implicitHeight + header.implicitHeight + footer.implicitHeight + padding * 2))
    padding: app.mobile ? 20 : 24
    modal: true
    focus: true
    closePolicy: Popup.NoAutoClose
    background: Rectangle {
        color: LedgerStyle.paper
        radius: 24
        border.color: LedgerStyle.border
    }
    function prepare(record) {
        showAllIcons = !app.mobile;
        nameField.text = record.name || "";
        amountField.text = record.amount === undefined ? "" : (record.amount / 100).toFixed(2);
        savedField.text = ((record.saved || 0) / 100).toFixed(2);
        currencyField.text = record.currency || backend.currency;
        typeField.currentIndex = Math.max(0, typeField.model.indexOf(record.type || "expense"));
        dateField.text = record.date || (table === "plans" ? ((record.month || backend.month) === app.today.slice(0, 7) ? app.today : (record.month || backend.month) + "-01") : app.today);
        monthField.text = record.month || backend.month;
        tagsField.text = record.tags || "";
        frequencyField.currentIndex = Math.max(0, frequencyField.model.indexOf(record.frequency || "monthly"));
        categoryKind.currentIndex = Math.max(0, categoryKind.model.indexOf(record.kind || (record.id ? "both" : "expense")));
        categoryField.currentIndex = Math.max(0, categoryField.model.findIndex(c => c.id === record.category));
        parentField.currentIndex = Math.max(0, parentField.model.findIndex(c => c.id === record.parent));
        accountField.currentIndex = Math.max(0, accountField.model.findIndex(a => a.id === record.account));
        destinationField.currentIndex = Math.max(0, destinationField.model.findIndex(a => a.id === record.destination));
        iconField.currentIndex = Math.max(0, iconField.model.indexOf(record.icon || (record.category ? app.iconFor(record) : table === "goals" ? "flight" : table === "categories" ? "shopping" : "wallet")));
        colorField.text = record.color || "#00E013";
        const flick = form.contentItem as Flickable;
        if (flick)
            flick.contentY = 0;
    }
    function selectAccount(account) {
        accountField.currentIndex = Math.max(0, accountField.model.findIndex(a => a.id === account));
    }
    function save() {
        let r = Object.assign({}, app.original, {
            id: app.original.id || "",
            name: nameField.text.trim(),
            tags: tagsField.text,
            icon: iconField.currentText
        });
        if (category) {
            r.kind = categoryKind.currentText;
            r.color = colorField.text;
            r.parent = parentField.currentValue || "";
            if (!/^#[0-9a-fA-F]{6}$/.test(r.color)) {
                app.notice = qsTr("Choose a color in #RRGGBB format.");
                return;
            }
        } else {
            if (!/^-?\d{1,10}(\.\d{1,2})?$/.test(amountField.text)) {
                app.notice = qsTr("Enter a decimal amount, for example 24.50.");
                return;
            }
            r.amount = Math.round(Number(amountField.text) * 100);
            r.currency = currencyField.text.trim().toUpperCase();
            if (transaction) {
                r.account = accountField.currentValue || "";
                delete r.currency; // Transaction currency comes from its account.
                r.destination = destinationField.currentValue || "";
                r.category = categoryField.currentValue || "";
                r.type = typeField.currentText;
                r.date = dateField.text;
            }
            if (table === "plans") {
                r.type = typeField.currentText;
                r.date = dateField.text;
                r.month = r.date.slice(0, 7);
                r.category = categoryField.currentValue || "";
            }
            if (table === "budgets") {
                r.month = monthField.text;
                r.category = categoryField.currentValue || "";
            }
            if (table === "bills") {
                r.category = categoryField.currentValue || "";
                r.date = dateField.text;
                r.frequency = frequencyField.currentText;
            }
            if (["goals", "debts"].includes(table)) {
                if (!/^\d{1,10}(\.\d{1,2})?$/.test(savedField.text)) {
                    app.notice = qsTr("Enter a valid progress amount.");
                    return;
                }
                r.saved = Math.round(Number(savedField.text) * 100);
            }
        }
        if (app.completingPlan ? backend.completePlan(app.completingPlan, r) : backend.saveEditedRecord(table, r, app.original)) {
            dialog.close();
            app.notice = qsTr("Saved on this device.");
        } else {
            const flick = form.contentItem as Flickable;
            if (flick)
                flick.contentY = 0;
        }
    }
    function revealFocus() {
        if (!opened || !app.activeFocusItem)
            return;
        const flick = form.contentItem as Flickable;
        if (!flick)
            return;
        let node = app.activeFocusItem;
        while (node && node !== flick.contentItem)
            node = node.parent;
        if (!node)
            return;
        const field = app.activeFocusItem;
        const y = field.mapToItem(flick.contentItem, 0, 0).y;
        if (y < flick.contentY)
            flick.contentY = y;
        else if (y + field.height > flick.contentY + flick.height)
            flick.contentY = Math.min(Math.max(0, flick.contentHeight - flick.height), y + field.height - flick.height + 6);
    }
    onHeightChanged: focusReveal.restart()
    Connections {
        target: Qt.inputMethod
        function onKeyboardRectangleChanged() {
            focusReveal.restart();
        }
        function onVisibleChanged() {
            focusReveal.restart();
        }
    }
    Timer {
        id: focusReveal
        interval: 100
        onTriggered: dialog.revealFocus()
    }
    onOpened: {
        app.entryEditing = true;
        nameField.forceActiveFocus();
    }
    onClosed: {
        const owner = app;
        Qt.callLater(function () {
            if (owner && (!owner.activeEditor || !owner.activeEditor.opened))
                owner.entryEditing = false;
        });
    }
    header: Item {
        implicitHeight: 72
        ColumnLayout {
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: dialog.app.mobile ? 20 : 24
                rightMargin: 76
                topMargin: 24
            }
            spacing: 5
            LedgerLabel {
                text: dialog.app.original.id ? qsTr("Edit record") : dialog.recordTitle
                font.pixelSize: dialog.app.mobile ? 18 : 20
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
            }
            LedgerLabel {
                text: dialog.transaction ? qsTr("Record an expense, income, or transfer") : dialog.table === "plans" ? qsTr("Schedule expected income or a payment") : dialog.category ? qsTr("Organize your income and spending") : qsTr("Saved locally in your workspace")
                font.pixelSize: 10
                color: LedgerStyle.muted
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
        DesktopIconButton {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 20
            symbol: "close"
            fill: LedgerStyle.surface
            ink: LedgerStyle.ink
            accessibleLabel: qsTr("Close")
            onClicked: dialog.close()
        }
    }
    contentItem: ScrollView {
        id: form
        objectName: "entryForm"
        clip: true
        contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ColumnLayout {
            id: formBody
            width: form.availableWidth
            spacing: dialog.app.mobile ? 12 : 16
            LedgerLabel {
                objectName: "entryError"
                visible: backend.error !== "" || dialog.app.notice !== ""
                text: backend.error || dialog.app.notice
                font.pixelSize: 11
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            LedgerButton {
                visible: dialog.transaction && !accountField.count
                text: qsTr("Create an account first")
                Layout.fillWidth: true
                onClicked: {
                    dialog.close();
                    dialog.app.page = 3;
                }
            }
            DesktopSegment {
                visible: dialog.transaction || dialog.table === "plans"
                Layout.fillWidth: true
                objectName: "transactionTypeTabs"
                options: dialog.transaction ? [qsTr("Expense"), qsTr("Income"), qsTr("Transfer")] : [qsTr("Payment / Expense"), qsTr("Income")]
                currentIndex: typeField.currentIndex
                activeFill: dialog.transaction ? dialog.amountFill : LedgerStyle.ink
                onSelected: function (index) {
                    if (!dialog.app.completingPlan)
                        typeField.currentIndex = index;
                }
            }
            DesktopSegment {
                visible: dialog.category
                Layout.fillWidth: true
                options: dialog.app.mobile ? [qsTr("Expense"), qsTr("Income"), qsTr("Shared")] : [qsTr("Shared"), qsTr("Expense"), qsTr("Income")]
                currentIndex: dialog.app.mobile ? [1, 2, 0].indexOf(categoryKind.currentIndex) : categoryKind.currentIndex
                onSelected: function (index) {
                    categoryKind.currentIndex = dialog.app.mobile ? [1, 2, 0][index] : index;
                }
            }
            DesktopSegment {
                visible: !dialog.app.original.id && ["goals", "budgets"].includes(dialog.table)
                Layout.fillWidth: true
                options: [qsTr("Savings goal"), qsTr("Category budget")]
                currentIndex: dialog.table === "goals" ? 0 : 1
                activeFill: dialog.table === "goals" ? LedgerStyle.neon : LedgerStyle.ink
                onSelected: function (index) {
                    dialog.app.openEditor(index ? "budgets" : "goals", {});
                }
            }
            DesktopSegment {
                visible: !dialog.app.original.id && ["bills", "debts"].includes(dialog.table)
                Layout.fillWidth: true
                options: [qsTr("Bill / subscription"), qsTr("Loan")]
                currentIndex: dialog.table === "debts" ? 1 : 0
                onSelected: function (index) {
                    dialog.app.openEditor(index ? "debts" : "bills", {});
                }
            }
            DesktopPanel {
                objectName: "desktopAmountCard"
                visible: !dialog.category
                Layout.fillWidth: true
                padding: 16
                spacing: 8
                radius: 16
                color: dialog.amountFill
                border.width: 0
                RowLayout {
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: dialog.table === "accounts" ? qsTr("Opening balance") : dialog.table === "budgets" ? qsTr("Monthly limit") : dialog.table === "goals" ? qsTr("Target amount") : dialog.table === "debts" ? qsTr("Original balance") : dialog.table === "plans" ? qsTr("Scheduled amount") : qsTr("Amount")
                        color: dialog.amountInk
                        font.pixelSize: 11
                        Layout.fillWidth: true
                    }
                    LedgerBadge {
                        text: dialog.transaction ? dialog.app.currencyFor({
                            account: accountField.currentValue || ""
                        }) : currencyField.text.toUpperCase()
                        tint: LedgerStyle.paper
                    }
                }
                LedgerField {
                    id: amountField
                    objectName: "amountField"
                    Layout.fillWidth: true
                    implicitHeight: 48
                    Layout.minimumHeight: 48
                    leftPadding: 0
                    rightPadding: 0
                    topPadding: 0
                    bottomPadding: 0
                    font.family: LedgerStyle.mono
                    font.pixelSize: 30
                    font.weight: Font.Bold
                    color: dialog.amountInk
                    placeholderTextColor: dialog.amountInk
                    placeholderText: "0.00"
                    readOnly: Qt.platform.os === "android" && dialog.app.numericPadAvailable
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                    background: Item {}
                    Accessible.name: qsTr("Amount")
                }
            }
            RowLayout {
                visible: dialog.iconSelection
                Layout.fillWidth: true
                LedgerLabel {
                    text: qsTr("Select icon")
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerButton {
                    objectName: "moreIcons"
                    visible: dialog.app.mobile
                    text: qsTr("More icons")
                    font.pixelSize: 11
                    fill: LedgerStyle.surface
                    onClicked: dialog.showAllIcons = !dialog.showAllIcons
                }
            }
            GridLayout {
                visible: dialog.iconSelection
                Layout.fillWidth: true
                columns: Math.max(3, Math.min(6, Math.floor((form.availableWidth + 8) / 52)))
                columnSpacing: 8
                rowSpacing: 8
                Repeater {
                    model: dialog.suggested
                    delegate: DesktopIconButton {
                        required property string modelData
                        Layout.fillWidth: true
                        symbol: modelData
                        cornerRadius: 16
                        objectName: "desktopIcon" + modelData
                        fill: iconField.currentText === modelData ? LedgerStyle.ink : LedgerStyle.surface
                        ink: iconField.currentText === modelData ? LedgerStyle.paper : LedgerStyle.ink
                        accessibleLabel: dialog.app.iconText(modelData)
                        Accessible.checked: iconField.currentText === modelData
                        onClicked: iconField.currentIndex = Math.max(0, iconField.model.indexOf(modelData))
                    }
                }
            }
            LedgerCombo {
                id: iconField
                objectName: "iconPicker"
                visible: dialog.iconSelection && dialog.showAllIcons
                Layout.fillWidth: true
                implicitHeight: 44
                Layout.minimumHeight: 44
                model: dialog.iconOptions
                accessibleLabel: qsTr("Icon")
                displayText: dialog.app.iconText(currentText)
                delegate: ItemDelegate {
                    required property string modelData
                    required property int index
                    width: iconField.width
                    height: 46
                    contentItem: RowLayout {
                        DesktopIcon {
                            name: modelData
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                        }
                        LedgerLabel {
                            text: dialog.app.iconText(modelData)
                            font.pixelSize: 12
                            Layout.fillWidth: true
                        }
                    }
                }
            }
            LedgerLabel {
                text: dialog.table === "accounts" ? qsTr("Account name") : dialog.category ? qsTr("Category name") : dialog.transaction ? (dialog.app.mobile ? qsTr("Title") : qsTr("Payee / description")) : qsTr("Name")
                font.pixelSize: 11
                font.weight: Font.Bold
            }
            LedgerField {
                id: nameField
                objectName: "nameField"
                Layout.fillWidth: true
                implicitHeight: 46
                Layout.minimumHeight: 46
                font.pixelSize: 13
                placeholderText: dialog.transaction ? qsTr("Who was it for?") : qsTr("Give it a name")
                maximumLength: 200
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 12
                rowSpacing: 8
                ColumnLayout {
                    visible: dialog.transaction
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    LedgerLabel {
                        text: qsTr("Account")
                        font.pixelSize: 11
                    }
                    LedgerCombo {
                        id: accountField
                        objectName: "accountPicker"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        model: dialog.app.completingPlan ? backend.data.accounts.filter(a => a.currency === dialog.app.completionCurrency) : backend.data.accounts
                        textRole: "name"
                        valueRole: "id"
                        iconRole: "icon"
                        accessibleLabel: qsTr("Account")
                    }
                }
                ColumnLayout {
                    visible: !dialog.category && !dialog.transaction
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    LedgerLabel {
                        text: qsTr("Currency")
                        font.pixelSize: 11
                    }
                    LedgerField {
                        id: currencyField
                        objectName: "currencyField"
                        Layout.fillWidth: true
                        font.family: LedgerStyle.mono
                        implicitHeight: 46
                        Layout.minimumHeight: 46
                        maximumLength: 3
                        placeholderText: "USD"
                        Accessible.name: qsTr("Currency")
                    }
                }
                ColumnLayout {
                    visible: ["transactions", "plans", "budgets", "bills"].includes(dialog.table)
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    LedgerLabel {
                        text: qsTr("Category")
                        font.pixelSize: 11
                    }
                    LedgerCombo {
                        id: categoryField
                        objectName: "categoryPicker"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        model: [
                            {
                                id: "",
                                name: qsTr("Uncategorized"),
                                icon: "other"
                            }
                        ].concat(backend.data.categories.filter(c => !c.kind || c.kind === "both" || c.id === dialog.app.original.category || c.kind === (["budgets", "bills"].includes(dialog.table) ? "expense" : typeField.currentText)))
                        textRole: "name"
                        valueRole: "id"
                        iconRole: "icon"
                        accessibleLabel: qsTr("Category")
                        onActivated: {
                            const glyphIndex = iconField.model.indexOf(selectedIcon);
                            if (glyphIndex >= 0)
                                iconField.currentIndex = glyphIndex;
                        }
                    }
                }
                ColumnLayout {
                    visible: dialog.transaction && typeField.currentText === "transfer"
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    LedgerLabel {
                        text: qsTr("Destination account")
                        font.pixelSize: 11
                    }
                    LedgerCombo {
                        id: destinationField
                        objectName: "destinationPicker"
                        Layout.fillWidth: true
                        model: backend.data.accounts
                        textRole: "name"
                        valueRole: "id"
                        iconRole: "icon"
                        accessibleLabel: qsTr("Destination account")
                    }
                }
                ColumnLayout {
                    visible: ["goals", "debts"].includes(dialog.table)
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    LedgerLabel {
                        text: dialog.table === "debts" ? qsTr("Repaid so far") : qsTr("Starting balance")
                        font.pixelSize: 11
                    }
                    LedgerField {
                        id: savedField
                        objectName: "savedField"
                        Layout.fillWidth: true
                        font.family: LedgerStyle.mono
                        implicitHeight: 46
                        Layout.minimumHeight: 46
                        placeholderText: "0.00"
                        Accessible.name: dialog.table === "debts" ? qsTr("Repaid so far") : qsTr("Saved so far")
                    }
                }
                ColumnLayout {
                    visible: ["transactions", "plans", "bills"].includes(dialog.table)
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    LedgerLabel {
                        text: dialog.transaction ? qsTr("Date") : qsTr("Due date")
                        font.pixelSize: 11
                    }
                    LedgerDatePicker {
                        id: dateField
                        objectName: "entryDate"
                        app: dialog.app
                        compactCalendar: true
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                    }
                }
                ColumnLayout {
                    visible: dialog.table === "bills"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    LedgerLabel {
                        text: qsTr("Repeat")
                        font.pixelSize: 11
                    }
                    LedgerCombo {
                        id: frequencyField
                        objectName: "recurrencePicker"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        model: ["monthly", "yearly", "once"]
                        displayText: dialog.app.frequencyText(currentText)
                        accessibleLabel: qsTr("Recurrence")
                    }
                }
                ColumnLayout {
                    visible: dialog.table === "budgets"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    LedgerLabel {
                        text: qsTr("Month")
                        font.pixelSize: 11
                    }
                    LedgerField {
                        id: monthField
                        Layout.fillWidth: true
                        implicitHeight: 46
                        Layout.minimumHeight: 46
                        font.family: LedgerStyle.mono
                        placeholderText: qsTr("YYYY-MM")
                    }
                }
                ColumnLayout {
                    visible: dialog.category
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    LedgerLabel {
                        text: qsTr("Parent category")
                        font.pixelSize: 11
                    }
                    LedgerCombo {
                        id: parentField
                        objectName: "parentPicker"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        model: [
                            {
                                id: "",
                                name: qsTr("None")
                            }
                        ].concat(backend.data.categories.filter(c => c.id !== dialog.app.original.id))
                        textRole: "name"
                        valueRole: "id"
                        iconRole: "icon"
                        accessibleLabel: qsTr("Parent category")
                    }
                }
                ColumnLayout {
                    visible: dialog.category
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    LedgerLabel {
                        text: qsTr("Color")
                        font.pixelSize: 11
                    }
                    LedgerField {
                        id: colorField
                        objectName: "categoryColor"
                        Layout.fillWidth: true
                        implicitHeight: 46
                        Layout.minimumHeight: 46
                        font.family: LedgerStyle.mono
                        placeholderText: "#RRGGBB"
                        Accessible.name: qsTr("Category color")
                    }
                }
            }
            Flow {
                visible: dialog.category
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: ["#00E013", "#09090B", "#FF6B2C", "#3EA2F0", "#D92D55", "#8B6FE8"]
                    delegate: LedgerButton {
                        required property string modelData
                        objectName: "color" + modelData
                        fill: modelData
                        implicitWidth: 44
                        implicitHeight: 44
                        outlined: true
                        Accessible.name: qsTr("Use color %1").arg(modelData)
                        onClicked: colorField.text = modelData
                    }
                }
            }
            LedgerLabel {
                text: qsTr("Tags / notes")
                font.pixelSize: 11
                font.weight: Font.Bold
            }
            LedgerField {
                id: tagsField
                objectName: "tagsField"
                Layout.fillWidth: true
                implicitHeight: 46
                Layout.minimumHeight: 46
                maximumLength: 500
                placeholderText: qsTr("Optional note…")
            }
            LedgerCombo {
                id: typeField
                objectName: "typePicker"
                visible: false
                model: dialog.table === "plans" ? ["expense", "income"] : ["expense", "income", "transfer"]
            }
            LedgerCombo {
                id: categoryKind
                objectName: "categoryKind"
                visible: false
                model: ["both", "expense", "income"]
            }
        }
    }
    footer: ColumnLayout {
        spacing: 8
        GridLayout {
            visible: dialog.app.numericPadAvailable && dialog.app.amountPadOpen
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            columns: 3
            rowSpacing: 6
            columnSpacing: 6
            LayoutMirroring.enabled: false
            Repeater {
                model: ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "⌫"]
                delegate: LedgerButton {
                    required property string modelData
                    objectName: "keypad" + modelData
                    Layout.fillWidth: true
                    implicitHeight: 44
                    font.family: LedgerStyle.mono
                    font.pixelSize: 22
                    focusPolicy: Qt.NoFocus
                    text: modelData
                    Accessible.name: modelData === "⌫" ? qsTr("Backspace") : modelData
                    onClicked: {
                        if (modelData === "⌫")
                            amountField.text = amountField.text.slice(0, -1);
                        else if (modelData !== "." || !amountField.text.includes("."))
                            amountField.text += modelData;
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            LedgerButton {
                visible: !!dialog.app.original.id
                text: qsTr("Delete")
                fill: LedgerStyle.surface
                onClicked: {
                    dialog.close();
                    dialog.app.askDelete(dialog.table, dialog.app.original.id);
                }
            }
            Layout.margins: 16
            spacing: 10
            Item {
                visible: !dialog.app.mobile
                Layout.fillWidth: true
            }
            LedgerButton {
                text: qsTr("Cancel")
                Layout.fillWidth: dialog.app.mobile
                fill: LedgerStyle.surface
                onClicked: dialog.close()
            }
            LedgerButton {
                objectName: "saveEntry"
                text: dialog.saveLabel
                Layout.fillWidth: dialog.app.mobile
                font.pixelSize: dialog.app.mobile ? 12 : 13
                fill: dialog.table === "plans" ? LedgerStyle.neon : LedgerStyle.ink
                onClicked: dialog.save()
            }
        }
    }
    Shortcut {
        sequence: "Escape"
        enabled: dialog.opened
        onActivated: dialog.close()
    }
    Shortcut {
        sequence: "Ctrl+Return"
        enabled: dialog.opened
        onActivated: dialog.save()
    }
}
