import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1320
    height: 900
    minimumWidth: Qt.platform.os === "android" ? 0 : 320
    minimumHeight: Qt.platform.os === "android" ? 0 : 380
    visible: true
    font.family: LedgerStyle.family
    font.pixelSize: 14
    font.weight: Font.Medium
    title: "Ledger — " + backend.workspace
    color: LedgerStyle.paper
    Material.theme: Material.Light
    Material.accent: LedgerStyle.orange
    Material.background: LedgerStyle.paper
    Material.foreground: LedgerStyle.ink
    readonly property bool mobile: width < 760
    readonly property bool shortWindow: height < 800
    readonly property bool tinyWindow: height < 600
    readonly property real systemTopInset: Qt.platform.os === "android" ? SafeArea.margins.top : 0
    readonly property real systemBottomInset: Qt.platform.os === "android" ? SafeArea.margins.bottom : 0
    readonly property real usableHeight: height - systemTopInset - systemBottomInset
    readonly property bool compactEditor: usableHeight < 500
    readonly property bool numericPadAvailable: mobile && editTable === "transactions" && usableHeight >= 620
    property bool amountPadOpen: false
    onActiveFocusItemChanged: {
        if (editor && editor.opened) {
            let node = activeFocusItem;
            let inForm = false;
            let inAmount = false;
            while (node) {
                if (node === formScroll) inForm = true;
                if (node === amountField) inAmount = true;
                node = node.parent;
            }
            if (inForm && (inAmount || "cursorPosition" in activeFocusItem || "currentIndex" in activeFocusItem)) amountPadOpen = inAmount;
        }
        Qt.callLater(function() { win.revealFocusedFormField(); });
    }
    onHeightChanged: Qt.callLater(function() { win.revealFocusedFormField(); })
    function revealFocusedFormField() {
        if (!editor || !editor.opened || !win.activeFocusItem) return;
        const flick = formScroll.contentItem as Flickable;
        if (!flick) return;
        let ancestor = win.activeFocusItem;
        while (ancestor && ancestor !== flick.contentItem) ancestor = ancestor.parent;
        if (!ancestor) return;
        const field = win.activeFocusItem;
        const point = field.mapToItem(flick.contentItem, 0, 0);
        let position = flick.contentY;
        if (point.y < position + 6) position = point.y - 6;
        else if (point.y + field.height > position + flick.height - 6) position = point.y + field.height - flick.height + 6;
        flick.contentY = Math.max(0, Math.min(position, Math.max(0, flick.contentHeight - flick.height)));
    }
    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property color ink: LedgerStyle.ink
    readonly property color muted: LedgerStyle.muted
    readonly property color panel: LedgerStyle.card
    readonly property color line: LedgerStyle.border
    // The rounded card silhouette is part of the requested visual design.
    readonly property real cardRadius: LedgerStyle.cardRadius
    readonly property var pages: [qsTr("Overview"), qsTr("Transactions"), qsTr("Monthly plan"), qsTr("Accounts"), qsTr("Categories"), qsTr("Budgets"), qsTr("Savings goals"), qsTr("Bills & subscriptions"), qsTr("Loans & debts"), qsTr("Reports"), qsTr("Workspaces & backups")]
    readonly property var pageIcons: ["penguin", "arrow", "calendar", "wallet", "basket", "coin", "savings", "calendar", "wallet", "chart", "folder"]
    readonly property var tables: ["", "transactions", "plans", "accounts", "categories", "budgets", "goals", "bills", "debts", "", ""]
    readonly property string workspaceLabel: backend.workspace
    readonly property bool workspaceAvailable: backend.workspace !== ""
    property bool hideBalances: false
    function monthName(month) {
        const language = translator.language;
        return new Date(month + "-15").toLocaleDateString(Qt.locale(language), "MMM");
    }
    property bool welcoming: false
    Component.onCompleted: welcoming = backend.data.accounts.length === 0
    property int page: 0
    property string search: ""
    property string notice: ""
    property string editTable: "transactions"
    property var original: ({})
    property string deleteId: ""
    property string deleteTable: ""
    property string fileAction: "backup"
    property string completingPlan: ""
    readonly property string completionCurrency: completingPlan ? ((backend.data.plans.find(r => r.id === completingPlan) || {}).currency || "") : ""
    property string payingBill: ""
    readonly property bool textEditing: activeFocusItem ? ("cursorPosition" in activeFocusItem || "currentIndex" in activeFocusItem) : false
    readonly property bool typing: editor.opened || files.opened || workspaceDialog.opened || payment.opened
    readonly property string today: Qt.formatDate(new Date(), "yyyy-MM-dd")
    function monthKey(delta) {
        let d = new Date(backend.month + "-15");
        d.setMonth(d.getMonth() + delta);
        return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0");
    }
    function askDelete(table, id) {
        deleteTable = table;
        deleteId = id;
        confirmDelete.open();
    }
    function askPayment(id) {
        payingBill = id;
        payment.open();
    }
    function iconFor(record) {
        for (let c of backend.data.categories)
            if (c.id === record.category)
                return c.icon || "basket";
        return record.type === "income" ? "wallet" : record.type === "transfer" ? "arrow" : "basket";
    }
    function openFile(operation) {
        fileAction = operation;
        files.open();
    }
    function percent(value) {
        const language = translator.language;
        return Number(value).toLocaleString(Qt.locale(language), "f", 1) + "%";
    }
    function newWorkspace() {
        workspaceName.text = "";
        workspaceDialog.open();
    }
    function count(value) {
        const language = translator.language;
        return Number(value).toLocaleString(Qt.locale(language), "f", 0);
    }
    function iconText(name) {
        const labels = {
            spotify: "Spotify", claude: "Claude", money: qsTr("Money"), gym: qsTr("Gym"),
            pool: qsTr("Swimming pool"), grocery: qsTr("Grocery store"), store: qsTr("Store"),
            salary: qsTr("Salary"), freelance: qsTr("Freelance"), investment: qsTr("Investments"),
            wallet: qsTr("Wallet"),
            home: qsTr("Home"),
            basket: qsTr("Categories"),
            star: qsTr("Savings goals"),
            savings: qsTr("Savings"),
            chart: qsTr("Chart"),
            calendar: qsTr("Calendar"),
            coin: qsTr("Coin"),
            penguin: qsTr("Penguin"),
            coffee: qsTr("Coffee"),
            transport: qsTr("Transport"),
            health: qsTr("Health"),
            shopping: qsTr("Shopping"),
            travel: qsTr("Travel"),
            education: qsTr("Education"),
            gift: qsTr("Gift"),
            jar: qsTr("Savings jar"),
            subscription: qsTr("Subscription"),
            loan: qsTr("Loan")
        };
        return labels[name] || name;
    }
    function money(cents, code) {
        const language = translator.language;
        return (code || backend.currency) + " " + (Number(cents || 0) / 100).toLocaleString(Qt.locale(language), 'f', 2);
    }
    function labelFor(table, key) {
        let records = backend.data[table] || [];
        for (let r of records)
            if (r.id === key)
                return r.name;
        return "—";
    }
    function currencyFor(r) {
        if (r.currency)
            return r.currency;
        let a = backend.data.accounts || [];
        for (let v of a)
            if (v.id === r.account)
                return v.currency;
        return backend.currency;
    }
    function visibleRecords() {
        let t = tables[page];
        let list = (t === "accounts" ? backend.summary.accounts : t === "budgets" ? backend.summary.budgets : backend.data[t]) || [];
        return list.filter(r => (!search || (r.name + " " + (r.tags || "")).toLowerCase().includes(search.toLowerCase())) && (!(t === "transactions" || t === "plans" || t === "budgets") || (r.date || r.month || "").slice(0, 7) === backend.month)).slice().reverse();
    }
    function typeText(value) {
        return value === "income" ? qsTr("Income") : value === "expense" ? qsTr("Expenses") : qsTr("Transfer");
    }
    function frequencyText(value) {
        return value === "monthly" ? qsTr("Monthly") : value === "yearly" ? qsTr("Yearly") : qsTr("One time");
    }
    function completePlannedItem(plan) {
        const accounts = backend.data.accounts.filter(a => a.currency === plan.currency);
        openEditor("transactions", {name: plan.name, amount: plan.amount, type: plan.type,
            category: plan.category || "", currency: plan.currency, tags: plan.tags || "",
            account: accounts.length ? accounts[0].id : "", date: today});
        completingPlan = plan.id;
        accountField.currentIndex = accounts.length ? 0 : -1;
    }
    function openEditor(table, record) {
        completingPlan = "";
        notice = "";
        editTable = table;
        original = record || {};
        nameField.text = original.name || "";
        amountField.text = original.amount === undefined ? "" : (original.amount / 100).toFixed(2);
        savedField.text = ((original.saved || 0) / 100).toFixed(2);
        currencyField.text = original.currency || backend.currency;
        dateField.text = original.date || (table === "plans" ? ((original.month || backend.month) === today.slice(0, 7) ? today : (original.month || backend.month) + "-01") : today);
        monthField.text = original.month || backend.month;
        tagsField.text = original.tags || "";
        categoryKind.currentIndex = Math.max(0, categoryKind.model.indexOf(original.kind || "both"));
        colorField.text = original.color || "#a6c9ee";
        typeField.currentIndex = Math.max(0, typeField.model.indexOf(original.type || "expense"));
        frequencyField.currentIndex = Math.max(0, frequencyField.model.indexOf(original.frequency || "monthly"));
        iconField.currentIndex = Math.max(0, iconField.model.indexOf(original.icon || "wallet"));
        accountField.currentIndex = Math.max(0, accountField.model.findIndex(r => r.id === original.account));
        destinationField.currentIndex = Math.max(0, destinationField.model.findIndex(r => r.id === original.destination));
        categoryField.currentIndex = Math.max(0, categoryField.model.findIndex(r => r.id === original.category));
        parentField.currentIndex = Math.max(0, parentField.model.findIndex(r => r.id === original.parent));
        backend.clearError();
        editor.open();
    }
    function saveEditor() {
        let r = Object.assign({}, original, {
            id: original.id || "",
            name: nameField.text.trim(),
            tags: tagsField.text
        });
        if (editTable === "categories") {
            r.kind = categoryKind.currentText;
            r.color = colorField.text;
            r.icon = iconField.currentText;
            r.parent = parentField.currentValue || "";
            if (!/^#[0-9a-fA-F]{6}$/.test(r.color)) {
                notice = qsTr("Choose a color in #RRGGBB format.");
                return;
            }
        } else {
            if (!/^-?\d{1,10}(\.\d{1,2})?$/.test(amountField.text)) {
                notice = qsTr("Enter a decimal amount, for example 24.50.");
                return;
            }
            r.amount = Math.round(Number(amountField.text) * 100);
            r.currency = currencyField.text.trim().toUpperCase();
            if (editTable === "accounts")
                r.icon = iconField.currentText;
            if (editTable === "transactions") {
                r.account = accountField.currentValue || "";
                r.destination = destinationField.currentValue || "";
                r.category = categoryField.currentValue || "";
                r.type = typeField.currentText;
                r.date = dateField.text;
            }
            if (editTable === "plans") {
                r.type = typeField.currentText;
                r.date = dateField.text;
            }
            if (editTable === "plans" || editTable === "budgets") {
                r.month = editTable === "plans" ? dateField.text.slice(0, 7) : monthField.text;
                r.category = categoryField.currentValue || "";
            }
            if (editTable === "bills") {
                r.category = categoryField.currentValue || "";
                r.date = dateField.text;
                r.frequency = frequencyField.currentText;
            }
            if (editTable === "goals" || editTable === "debts") {
                if (!/^\d{1,10}(\.\d{1,2})?$/.test(savedField.text)) {
                    notice = qsTr("Enter a valid progress amount.");
                    return;
                }
                r.saved = Math.round(Number(savedField.text) * 100);
            }
        }
        if (completingPlan ? backend.completePlan(completingPlan, r) : backend.saveEditedRecord(editTable, r, original)) {
            editor.close();
            notice = qsTr("Saved on this device.");
        }
    }
    Binding { target: LedgerStyle; property: "motionEnabled"; value: !backend.reducedMotion }
    Binding { target: LedgerStyle; property: "compactLayout"; value: win.shortWindow }
    Shortcut {
        sequence: "Ctrl+N"
        enabled: !typing && !welcoming && workspaceAvailable
        onActivated: openEditor(tables[page] || "transactions", {})
    }
    Shortcut {
        sequence: "Space"
        enabled: !typing && !welcoming && workspaceAvailable && !win.textEditing
        onActivated: openEditor("transactions", {})
    }
    Shortcut {
        sequence: "Ctrl+Z"
        enabled: !typing && !win.textEditing
        onActivated: backend.undo()
    }
    Shortcut {
        sequence: "Ctrl+Shift+Z"
        enabled: !typing && !win.textEditing
        onActivated: backend.redo()
    }
    Shortcut {
        sequence: "F1"
        onActivated: help.open()
    }
    Shortcut {
        sequence: "Ctrl+?"
        onActivated: help.open()
    }
    Shortcut {
        sequence: "?"
        enabled: !typing && !win.textEditing
        onActivated: help.open()
    }
    Shortcut {
        sequence: "Ctrl+Q"
        onActivated: win.close()
    }
    Shortcut {
        sequence: "Ctrl+W"
        onActivated: win.close()
    }
    Shortcut {
        sequence: "Q"
        enabled: !typing && !win.textEditing
        onActivated: win.close()
    }
    Shortcut {
        sequence: "Ctrl+B"
        enabled: !typing && !welcoming && workspaceAvailable
        onActivated: {
            fileAction = "backup";
            files.open();
        }
    }
    Shortcut {
        sequence: "Ctrl+1"
        onActivated: page = 0
    }
    Shortcut {
        sequence: "Ctrl+2"
        onActivated: page = 1
    }
    Shortcut {
        sequence: "Ctrl+3"
        onActivated: page = 9
    }
    footer: LedgerBottomBar {
        app: win
        visible: win.mobile && !win.welcoming
        bottomInset: win.systemBottomInset
        height: visible ? implicitHeight : 0
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true
    }
    onClosing: function (close) {
        if (editor.opened) {
            close.accepted = false;
            discard.open();
        }
    }
    readonly property bool viewReady: pageLoader.status === Loader.Ready
    readonly property var currencies: [backend.currency].concat(backend.data.accounts.map(r => r.currency)).concat(["USD", "EUR", "GBP", "LKR", "INR", "JPY", "AUD", "CAD", "CHF", "AED"]).filter((v, i, all) => all.indexOf(v) === i)
    onPageChanged: {
        search = "";
        if (pageFlick)
            pageFlick.contentY = 0;
    }
    component Txt: LedgerLabel {}
    component Small: LedgerLabel {
        color: LedgerStyle.muted
        font.pixelSize: 12
    }
    component Action: LedgerButton {}
    Component {
        id: dashboardView
        DashboardPage {
            app: win
        }
    }
    Component {
        id: planView
        PlanPage {
            app: win
        }
    }
    Component {
        id: activityView
        ActivityPage {
            app: win
        }
    }
    Component {
        id: budgetsView
        BudgetsPage {
            app: win
        }
    }
    Component {
        id: reportsView
        ReportsPage {
            app: win
        }
    }
    Component {
        id: backupView
        BackupPage {
            app: win
        }
    }
    Item {
        anchors.fill: parent
        visible: !win.welcoming
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true
        RowLayout {
            anchors.fill: parent
            spacing: 0
            LedgerSidebar {
                app: win
                visible: !win.mobile
                Layout.preferredWidth: win.width < 1100 ? 218 : 230
                Layout.fillHeight: true
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0
                Rectangle {
                    color: LedgerStyle.paper
                    Layout.fillWidth: true
                    implicitHeight: win.shortWindow ? (win.mobile ? 72 : 74) : (win.mobile ? 82 : 94)
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: win.mobile ? 16 : 28
                        anchors.rightMargin: win.mobile ? 16 : 28
                        spacing: 14
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            LedgerLabel {
                                text: win.mobile ? qsTr("Workspace · %1").arg(backend.workspace) : qsTr("PERSONAL FINANCE, A LITTLE LIGHTER")
                                color: LedgerStyle.muted
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                                font.letterSpacing: 1
                                Layout.fillWidth: true
                            }
                            LedgerLabel {
                                text: win.pages[win.page] || "Ledger"
                                font.pixelSize: win.mobile ? 25 : 30
                                font.weight: Font.ExtraBold
                                Layout.fillWidth: true
                                fontSizeMode: Text.Fit
                                minimumPixelSize: 18
                            }
                        }
                        LedgerBadge {
                            visible: !win.mobile && win.width > 1100
                            text: qsTr("Offline & private")
                            tint: LedgerStyle.mint
                        }
                        LedgerButton {
                            objectName: "addTransaction"
                            enabled: win.workspaceAvailable
                            text: win.mobile ? qsTr("Add") : qsTr("+ Add transaction")
                            fill: LedgerStyle.orange
                            Accessible.name: qsTr("Add transaction")
                            onClicked: win.openEditor("transactions", {})
                        }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: LedgerStyle.border
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: win.mobile ? 16 : 28
                    Layout.rightMargin: win.mobile ? 16 : 28
                    Layout.topMargin: 12
                    Layout.bottomMargin: 12
                    spacing: 8
                    LedgerButton {
                        text: "‹"
                        font.pixelSize: 24
                        implicitWidth: 44
                        fill: LedgerStyle.card
                        Accessible.name: qsTr("Previous month")
                        onClicked: backend.month = win.monthKey(-1)
                    }
                    LedgerLabel {
                        text: {
                            const language = translator.language;
                            return new Date(backend.month + "-15").toLocaleDateString(Qt.locale(language), win.width < 360 ? "MMM yyyy" : "MMMM yyyy");
                        }
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        Layout.fillWidth: true
                    }
                    LedgerButton {
                        text: "›"
                        font.pixelSize: 24
                        implicitWidth: 44
                        fill: LedgerStyle.card
                        Accessible.name: qsTr("Next month")
                        onClicked: backend.month = win.monthKey(1)
                    }
                    LedgerCombo {
                        objectName: "reportingCurrency"
                        model: win.currencies
                        currentIndex: Math.max(0, model.indexOf(backend.currency))
                        onActivated: backend.currency = currentText
                        implicitWidth: 92
                        implicitHeight: 46
                        accessibleLabel: qsTr("Reporting currency")
                    }
                }
                LedgerCard {
                    visible: backend.error !== "" || win.notice !== ""
                    Layout.fillWidth: true
                    Layout.leftMargin: win.mobile ? 16 : 28
                    Layout.rightMargin: win.mobile ? 16 : 28
                    Layout.bottomMargin: 12
                    color: backend.error !== "" ? LedgerStyle.pink : LedgerStyle.mint
                    radius: 16
                    implicitHeight: statusRow.implicitHeight + 16
                    RowLayout {
                        id: statusRow
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 10
                        LedgerIcon {
                            name: backend.error !== "" ? "warning" : "check"
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                        }
                        LedgerLabel {
                            objectName: "statusMessage"
                            text: backend.error || win.notice
                            Layout.fillWidth: true
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                        LedgerButton {
                            text: qsTr("Dismiss")
                            font.pixelSize: 11
                            onClicked: {
                                backend.clearError();
                                win.notice = "";
                            }
                        }
                    }
                }
                ScrollView {
                    id: contentScroll
                    objectName: "mainScroll"
                    ScrollBar.vertical.policy: ScrollBar.AlwaysOn
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    Flickable {
                        id: pageFlick
                        objectName: "pageFlick"
                        contentWidth: width
                        contentHeight: body.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        flickableDirection: Flickable.VerticalFlick
                        clip: true
                        ColumnLayout {
                            id: body
                            width: pageFlick.width
                            spacing: win.mobile ? 10 : 16
                            Item {
                                Layout.fillWidth: true
                                implicitHeight: 1
                            }
                            Loader {
                                id: pageLoader
                                objectName: "currentView"
                                active: !win.welcoming && (win.workspaceAvailable || win.page === 10)
                                asynchronous: true
                                Layout.fillWidth: true
                                Layout.leftMargin: win.mobile ? 16 : 28
                                Layout.rightMargin: win.mobile ? 16 : 28
                                Layout.preferredHeight: item ? (item as Item).implicitHeight : 0
                                sourceComponent: win.page === 0 ? dashboardView : win.page === 2 ? planView : [1, 3].includes(win.page) ? activityView : [5, 6, 7, 8].includes(win.page) ? budgetsView : win.page === 9 ? reportsView : backupView
                                onLoaded: { pageFlick.contentY = 0; pageArrival.restart(); }
                            }
                            LedgerState {
                                objectName: "workspaceError"
                                visible: !win.workspaceAvailable && win.page !== 10
                                Layout.fillWidth: true
                                Layout.leftMargin: win.mobile ? 16 : 28
                                Layout.rightMargin: win.mobile ? 16 : 28
                                heading: qsTr("Workspace unavailable")
                                detail: qsTr("Choose an existing workspace or create a new one. Your files have not been changed.")
                                action: qsTr("Open workspaces")
                                onRetry: win.page = 10
                            }
                            LedgerState {
                                visible: pageLoader.status === Loader.Loading || LedgerStyle.bundledFont.status === FontLoader.Loading
                                Layout.fillWidth: true
                                Layout.leftMargin: win.mobile ? 16 : 28
                                Layout.rightMargin: win.mobile ? 16 : 28
                                busy: true
                                heading: qsTr("Getting your view ready…")
                                detail: qsTr("Your data stays local, with optional device sync.")
                            }
                            LedgerState {
                                visible: pageLoader.status === Loader.Error || LedgerStyle.bundledFont.status === FontLoader.Error
                                Layout.fillWidth: true
                                Layout.leftMargin: win.mobile ? 16 : 28
                                Layout.rightMargin: win.mobile ? 16 : 28
                                heading: qsTr("This view could not be loaded.")
                                detail: qsTr("Check the app installation and try again. Your financial files are unchanged.")
                                action: qsTr("Try again")
                                onRetry: {
                                    pageLoader.active = false;
                                    pageLoader.active = true;
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: win.mobile ? 16 : 28
                                Layout.rightMargin: win.mobile ? 16 : 28
                                Layout.topMargin: 6
                                Layout.bottomMargin: 22
                                LedgerLabel {
                                    text: qsTr("Local-first. Offline-ready.")
                                    color: LedgerStyle.muted
                                    font.pixelSize: 10
                                    Layout.fillWidth: true
                                }
                                LedgerButton {
                                    text: "?"
                                    implicitWidth: 44
                                    fill: LedgerStyle.card
                                    Accessible.name: qsTr("Keyboard shortcuts")
                                    onClicked: help.open()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    SequentialAnimation {
        id: pageArrival
        PropertyAction { target: pageLoader; property: "opacity"; value: LedgerStyle.motionEnabled ? 0 : 1 }
        NumberAnimation { target: pageLoader; property: "opacity"; to: 1; duration: LedgerStyle.motionNormal; easing.type: Easing.OutCubic }
    }
    WelcomePage {
        app: win
        anchors.fill: parent
        visible: win.welcoming
        z: 20
    }
    Dialog {
        id: editor
        objectName: "editor"
        parent: Overlay.overlay
        x: (parent.width - width) / 2
        y: win.systemTopInset + (win.usableHeight - height) / 2
        width: Math.min(win.width - 24, 560)
        height: Math.min(win.usableHeight - 30, win.mobile ? 790 : 760)
        modal: true
        focus: true
        closePolicy: Popup.NoAutoClose
        padding: win.compactEditor ? 10 : win.mobile ? 16 : 24
        title: original.id ? qsTr("Edit record") : editTable === "transactions" ? qsTr("Add a transaction") : qsTr("A new little entry")
        font.family: LedgerStyle.family
        Material.roundedScale: theme.radius
        background: Rectangle {
            color: LedgerStyle.card
            radius: 24
        }
        header: Item {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            implicitHeight: win.compactEditor ? 60 : 98
            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: win.compactEditor ? 12 : 24
                spacing: 6
                LedgerLabel {
                    text: editor.title
                    font.pixelSize: win.compactEditor ? 20 : 24
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                    Layout.rightMargin: 64
                }
                LedgerLabel {
                    text: qsTr("Saved locally. Paired devices sync saved changes.")
                    font.pixelSize: 11
                    color: LedgerStyle.muted
                }
            }
            LedgerMascot {
                pose: win.editTable === "transactions" ? "magnifier" : win.editTable === "plans" || win.editTable === "bills" ? "calendar" : "jar"
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: 12
                anchors.topMargin: 10
                width: win.compactEditor ? 50 : 80
                height: win.compactEditor ? 44 : 76
            }
        }
        onOpened: {
            win.amountPadOpen = win.mobile && win.editTable === "transactions";
            if (win.mobile && win.editTable === "transactions") amountField.forceActiveFocus();
            else nameField.forceActiveFocus();
        }
        contentItem: ScrollView {
            id: formScroll
            objectName: "entryForm"
            onAvailableHeightChanged: Qt.callLater(function() { win.revealFocusedFormField(); })
            contentWidth: availableWidth
            clip: true
            ColumnLayout {
                width: formScroll.availableWidth
                LedgerLabel {
                    objectName: "entryError"
                    visible: backend.error !== "" || win.notice !== ""
                    text: backend.error || win.notice
                    color: LedgerStyle.red
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                LedgerButton {
                    visible: win.editTable === "transactions" && accountField.count === 0
                    text: qsTr("Create an account first")
                    fill: LedgerStyle.butter
                    Layout.fillWidth: true
                    onClicked: { editor.close(); win.page = 3; }
                }
                spacing: 10
                LayoutMirroring.enabled: win.rightToLeft
                LayoutMirroring.childrenInherit: true
                LedgerLabel {
                    visible: win.editTable !== "categories"
                    text: win.editTable === "accounts" ? qsTr("Opening balance") : win.editTable === "transactions" ? qsTr("Amount") : qsTr("Amount / target")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerField {
                    id: amountField
                    objectName: "amountField"
                    readOnly: Qt.platform.os === "android" && win.numericPadAvailable
                    visible: win.editTable !== "categories"
                    Layout.fillWidth: true
                    implicitHeight: win.editTable === "transactions" ? 78 : 54
                    font.pixelSize: win.editTable === "transactions" ? 34 : 18
                    font.weight: Font.ExtraBold
                    placeholderText: "0.00"
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                    Accessible.name: qsTr("Amount")
                }
                LedgerLabel {
                    visible: win.editTable === "transactions"
                    text: win.currencyFor({
                        account: accountField.currentValue || ""
                    })
                    color: LedgerStyle.muted
                    font.pixelSize: 12
                    font.weight: Font.Bold
                }
                LedgerLabel {
                    text: win.editTable === "transactions" ? qsTr("Payee / description") : qsTr("Name")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerField {
                    id: nameField
                    objectName: "nameField"
                    Layout.fillWidth: true
                    placeholderText: win.editTable === "transactions" ? qsTr("Who was it for?") : qsTr("Give it a name")
                    maximumLength: 200
                }
                LedgerLabel {
                    visible: win.editTable !== "categories" && win.editTable !== "transactions"
                    text: qsTr("Currency")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerField {
                    id: currencyField
                    visible: win.editTable !== "categories" && win.editTable !== "transactions"
                    Layout.fillWidth: true
                    placeholderText: qsTr("Three-letter code, for example USD")
                    maximumLength: 3
                }
                LedgerLabel {
                    visible: win.editTable === "transactions" || win.editTable === "plans"
                    text: qsTr("Type")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerCombo {
                    id: typeField
                    enabled: !win.completingPlan
                    objectName: "typePicker"
                    visible: win.editTable === "transactions" || win.editTable === "plans"
                    Layout.fillWidth: true
                    model: win.editTable === "plans" ? ["expense", "income"] : ["expense", "income", "transfer"]
                    accessibleLabel: qsTr("Transaction type")
                    displayText: win.typeText(currentText)
                    delegate: ItemDelegate {
                        id: typeOption
                        required property string modelData
                        required property int index
                        width: typeField.width
                        height: 46
                        text: win.typeText(modelData)
                        font.family: LedgerStyle.family
                        contentItem: LedgerLabel {
                            text: typeOption.text
                            font: typeOption.font
                            verticalAlignment: Text.AlignVCenter
                            leftPadding: 8
                            rightPadding: 8
                        }
                        highlighted: typeField.highlightedIndex === index
                    }
                }
                LedgerLabel {
                    visible: win.editTable === "transactions"
                    text: qsTr("Account")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerCombo {
                    id: accountField
                    objectName: "accountPicker"
                    visible: win.editTable === "transactions"
                    Layout.fillWidth: true
                    model: win.completingPlan ? backend.data.accounts.filter(a => a.currency === win.completionCurrency) : backend.data.accounts
                    textRole: "name"
                    valueRole: "id"
                    accessibleLabel: qsTr("Account")
                }
                LedgerLabel {
                    visible: win.editTable === "transactions" && typeField.currentText === "transfer"
                    text: qsTr("Destination account")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerCombo {
                    id: destinationField
                    visible: win.editTable === "transactions" && typeField.currentText === "transfer"
                    Layout.fillWidth: true
                    model: backend.data.accounts
                    textRole: "name"
                    valueRole: "id"
                    accessibleLabel: qsTr("Destination account")
                }
                LedgerLabel {
                    visible: ["transactions", "budgets", "plans", "bills"].includes(win.editTable)
                    text: qsTr("Category")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerCombo {
                    id: categoryField
                    objectName: "categoryPicker"
                    visible: ["transactions", "budgets", "plans", "bills"].includes(win.editTable)
                    Layout.fillWidth: true
                    model: [
                        {
                            id: "",
                            name: qsTr("Uncategorized"), icon: "other"
                        }
                    ].concat(backend.data.categories.filter(c => !c.kind || c.kind === "both" || c.id === win.original.category || c.kind === (["budgets", "bills"].includes(win.editTable) ? "expense" : typeField.currentText)))
                    textRole: "name"
                    valueRole: "id"
                    iconRole: "icon"
                    accessibleLabel: qsTr("Category")
                }
                LedgerLabel {
                    visible: win.editTable === "categories"
                    text: qsTr("Category type")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                }
                LedgerCombo {
                    id: categoryKind
                    objectName: "categoryKind"
                    visible: win.editTable === "categories"
                    Layout.fillWidth: true
                    model: ["both", "expense", "income"]
                    displayText: currentText === "both" ? qsTr("Income and expenses") : win.typeText(currentText)
                    accessibleLabel: qsTr("Category type")
                    delegate: ItemDelegate {
                        id: kindOption
                        required property string modelData
                        width: categoryKind.width
                        height: 46
                        text: modelData === "both" ? qsTr("Income and expenses") : win.typeText(modelData)
                        contentItem: LedgerLabel { text: kindOption.text; verticalAlignment: Text.AlignVCenter }
                    }
                }
                LedgerLabel {
                    visible: win.editTable === "categories"
                    text: qsTr("Parent category")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerCombo {
                    id: parentField
                    objectName: "parentPicker"
                    visible: win.editTable === "categories"
                    Layout.fillWidth: true
                    model: [
                        {
                            id: "",
                            name: qsTr("None")
                        }
                    ].concat(backend.data.categories)
                    textRole: "name"
                    valueRole: "id"
                    iconRole: "icon"
                    accessibleLabel: qsTr("Parent category")
                }
                LedgerLabel {
                    visible: ["transactions", "bills", "plans"].includes(win.editTable)
                    text: qsTr("Date")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerDatePicker {
                    id: dateField
                    objectName: "entryDate"
                    app: win
                    visible: ["transactions", "bills", "plans"].includes(win.editTable)
                    Layout.fillWidth: true
                }
                LedgerLabel {
                    visible: win.editTable === "budgets"
                    text: qsTr("Month")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerField {
                    id: monthField
                    visible: win.editTable === "budgets"
                    Layout.fillWidth: true
                    placeholderText: qsTr("YYYY-MM")
                }
                LedgerLabel {
                    visible: win.editTable === "goals" || win.editTable === "debts"
                    text: win.editTable === "debts" ? qsTr("Repaid so far") : qsTr("Saved so far")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerField {
                    id: savedField
                    visible: win.editTable === "goals" || win.editTable === "debts"
                    Layout.fillWidth: true
                    placeholderText: "0.00"
                    Accessible.name: win.editTable === "debts" ? qsTr("Repaid so far") : qsTr("Saved so far")
                }
                LedgerLabel {
                    visible: win.editTable === "bills"
                    text: qsTr("Recurrence")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerCombo {
                    id: frequencyField
                    objectName: "recurrencePicker"
                    visible: win.editTable === "bills"
                    Layout.fillWidth: true
                    model: ["monthly", "yearly", "once"]
                    accessibleLabel: qsTr("Recurrence")
                    displayText: win.frequencyText(currentText)
                    delegate: ItemDelegate {
                        id: frequencyOption
                        required property string modelData
                        required property int index
                        width: frequencyField.width
                        height: 46
                        text: win.frequencyText(modelData)
                        font.family: LedgerStyle.family
                        contentItem: LedgerLabel {
                            text: frequencyOption.text
                            font: frequencyOption.font
                            verticalAlignment: Text.AlignVCenter
                            leftPadding: 8
                            rightPadding: 8
                        }
                        highlighted: frequencyField.highlightedIndex === index
                    }
                }
                LedgerLabel {
                    visible: win.editTable === "categories" || win.editTable === "accounts"
                    text: qsTr("Icon")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                RowLayout {
                    visible: win.editTable === "categories" || win.editTable === "accounts"
                    Layout.fillWidth: true
                    LedgerIcon {
                        name: iconField.currentText || "wallet"
                    }
                    LedgerCombo {
                        id: iconField
                        displayText: win.iconText(currentText)
                        delegate: ItemDelegate {
                            required property string modelData
                            required property int index
                            width: iconField.width
                            height: 46
                            highlighted: iconField.highlightedIndex === index
                            contentItem: RowLayout {
                                spacing: 10
                                LedgerIcon {
                                    name: modelData
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                }
                                LedgerLabel {
                                    text: win.iconText(modelData)
                                    Layout.fillWidth: true
                                    font.pixelSize: 13
                                }
                            }
                        }
                        objectName: "iconPicker"
                        Layout.fillWidth: true
                        model: ["wallet", "home", "basket", "star", "savings", "chart", "calendar", "coin", "penguin", "coffee", "transport", "health", "shopping", "travel", "education", "gift", "jar", "subscription", "loan", "spotify", "claude", "money", "gym", "pool", "grocery", "store", "salary", "freelance", "investment"]
                        accessibleLabel: qsTr("Icon")
                    }
                }
                LedgerLabel {
                    visible: win.editTable === "categories"
                    text: qsTr("Color")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerField {
                    id: colorField
                    objectName: "categoryColor"
                    visible: win.editTable === "categories"
                    Layout.fillWidth: true
                    placeholderText: "#RRGGBB"
                    Accessible.name: qsTr("Category color")
                }
                Flow {
                    visible: win.editTable === "categories"
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: ["#FF6B2C", "#FFC93C", "#3EA2F0", "#2DBE7E", "#D92D55", "#8B6FE8"]
                        delegate: LedgerButton {
                            required property string modelData
                            objectName: "color" + modelData
                            implicitWidth: 44
                            implicitHeight: 44
                            fill: modelData
                            outlined: true
                            Accessible.name: qsTr("Use color %1").arg(modelData)
                            onClicked: colorField.text = modelData
                        }
                    }
                }
                LedgerLabel {
                    text: qsTr("Tags / notes")
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }
                LedgerField {
                    id: tagsField
                    Layout.fillWidth: true
                    placeholderText: qsTr("Add a little context")
                    maximumLength: 500
                }
                LedgerLabel {
                    visible: backend.error !== ""
                    text: backend.error
                    color: LedgerStyle.red
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    font.pixelSize: 12
                }
                LedgerLabel {
                    visible: win.notice !== ""
                    text: win.notice
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    font.pixelSize: 12
                }
            }
        }
        footer: ColumnLayout {
            spacing: 8
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            GridLayout {
                visible: win.numericPadAvailable && win.amountPadOpen
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                columns: 3
                layoutDirection: Qt.LeftToRight
                LayoutMirroring.enabled: false
                LayoutMirroring.childrenInherit: false
                rowSpacing: 6
                columnSpacing: 6
                Repeater {
                    model: ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "⌫"]
                    delegate: LedgerButton {
                        required property string modelData
                        objectName: "keypad" + modelData
                        focusPolicy: Qt.NoFocus
                        text: modelData
                        Layout.fillWidth: true
                        implicitHeight: 44
                        fill: LedgerStyle.paper
                        font.pixelSize: 22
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
                Layout.margins: win.compactEditor ? 8 : 16
                spacing: 10
                LedgerButton {
                    text: qsTr("Cancel")
                    Layout.fillWidth: true
                    fill: LedgerStyle.paper
                    onClicked: editor.close()
                }
                LedgerButton {
                    objectName: "saveEntry"
                    text: qsTr("Save")
                    Layout.fillWidth: true
                    fill: LedgerStyle.yellow
                    onClicked: {
                        win.saveEditor();
                        if (editor.opened && (backend.error || win.notice)) {
                            const flick = formScroll.contentItem as Flickable;
                            if (flick) flick.contentY = 0;
                        }
                    }
                }
            }
        }
    }
    Dialog {
        id: discard
        Material.accent: LedgerStyle.ink
        objectName: "discard"
        anchors.centerIn: Overlay.overlay
        width: Math.min(win.width - 24, 420)
        modal: true
        focus: true
        title: qsTr("Discard this unfinished entry?")
        standardButtons: Dialog.Discard | Dialog.Cancel
        Material.roundedScale: theme.radius
        background: Rectangle {
            color: win.panel
            radius: win.cardRadius
        }
        contentItem: Item {
            implicitWidth: 360
            implicitHeight: 80
            Label {
                anchors.fill: parent
                text: qsTr("This entry has not been saved. Cancel to keep editing.")
                color: win.ink
                wrapMode: Text.Wrap
            }
        }
        onDiscarded: {
            editor.close();
            win.close();
        }
    }
    Dialog {
        id: payment
        Material.accent: LedgerStyle.ink
        objectName: "payment"
        anchors.centerIn: Overlay.overlay
        width: Math.min(win.width - 24, 430)
        modal: true
        focus: true
        title: qsTr("Record bill payment")
        standardButtons: Dialog.Save | Dialog.Cancel
        Material.roundedScale: theme.radius
        background: Rectangle {
            color: win.panel
            radius: win.cardRadius
        }
        contentItem: ColumnLayout {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            implicitWidth: 360
            spacing: 12
            Label {
                text: qsTr("This records an expense today. No money is sent. Recurring bills move to the next due date.")
                color: win.ink
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
            ComboBox {
                id: payingAccount
                model: backend.data.accounts
                textRole: "name"
                valueRole: "id"
                Layout.fillWidth: true
                Material.roundedScale: theme.radius
            }
        }
        onAccepted: if (backend.payBill(win.payingBill, payingAccount.currentValue || ""))
            win.notice = qsTr("Payment recorded.")
    }
    Dialog {
        id: confirmDelete
        Material.accent: LedgerStyle.ink
        objectName: "confirmDelete"
        anchors.centerIn: Overlay.overlay
        width: Math.min(win.width - 32, 420)
        modal: true
        focus: true
        title: qsTr("Delete this record?")
        standardButtons: Dialog.Yes | Dialog.Cancel
        Material.roundedScale: theme.radius
        background: Rectangle {
            color: win.panel
            radius: win.cardRadius
        }
        contentItem: Item {
            implicitWidth: 360
            implicitHeight: 90
            Label {
                anchors.fill: parent
                text: qsTr("You can undo this while the workspace stays open. Records in use cannot be deleted.")
                wrapMode: Text.Wrap
                color: win.ink
            }
        }
        onAccepted: backend.removeRecord(win.deleteTable, win.deleteId)
    }
    Dialog {
        id: workspaceDialog
        Material.accent: LedgerStyle.ink
        objectName: "workspaceDialog"
        anchors.centerIn: Overlay.overlay
        width: Math.min(win.width - 24, 440)
        modal: true
        focus: true
        title: qsTr("New workspace")
        Material.roundedScale: theme.radius
        background: Rectangle {
            color: win.panel
            radius: win.cardRadius
        }
        standardButtons: Dialog.Save | Dialog.Cancel
        contentItem: ColumnLayout {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            implicitWidth: 360
            LedgerField {
                id: workspaceName
                Layout.fillWidth: true
                placeholderText: qsTr("Workspace name")
                maximumLength: 40
                Material.roundedScale: theme.radius
            }
        }
        onAccepted: if (backend.createWorkspace(workspaceName.text.trim(), false)) {
            win.page = 0;
            win.notice = qsTr("Your workspace is ready.");
        }
    }
    Dialog {
        id: files
        Material.accent: LedgerStyle.ink
        objectName: "files"
        anchors.centerIn: Overlay.overlay
        width: Math.min(win.width - 24, 480)
        modal: true
        focus: true
        title: qsTr("Local file")
        Material.roundedScale: theme.radius
        background: Rectangle {
            color: win.panel
            radius: win.cardRadius
        }
        standardButtons: Dialog.Ok | Dialog.Cancel
        onOpened: {
            pathField.text = "";
            pathField.forceActiveFocus();
        }
        contentItem: ColumnLayout {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            implicitWidth: 360
            spacing: 12
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: win.ink
                text: win.fileAction === "restore" ? qsTr("Restore replaces this workspace. A recovery copy is saved first. Undo is also available.") : qsTr("Enter an absolute local file path. Exports create a new file and never overwrite existing files.")
            }
            LedgerField {
                id: pathField
                Layout.fillWidth: true
                placeholderText: qsTr("Absolute file path")
                Material.roundedScale: theme.radius
            }
            Small {
                visible: win.fileAction === "import"
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: qsTr("Use Ledger's CSV format. Account and category IDs must exist in this workspace. Duplicate IDs are rejected.")
            }
        }
        onAccepted: {
            let ok = false;
            if (win.fileAction === "backup")
                ok = backend.backup(pathField.text);
            if (win.fileAction === "restore")
                ok = backend.restore(pathField.text);
            if (win.fileAction === "export")
                ok = backend.exportCsv(pathField.text);
            if (win.fileAction === "import")
                ok = backend.importCsv(pathField.text);
            if (ok)
                win.notice = qsTr("File operation completed.");
        }
    }
    Popup {
        id: help
        objectName: "help"
        anchors.centerIn: Overlay.overlay
        width: Math.min(win.width - 32, 440)
        padding: 24
        modal: true
        focus: true
        background: Rectangle {
            color: win.panel
            radius: win.cardRadius
            border.color: win.line
        }
        contentItem: ColumnLayout {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            implicitWidth: 360
            spacing: 12
            Txt {
                text: qsTr("A few handy shortcuts")
                font.pixelSize: Math.round(21 * theme.textScale)
                font.bold: true
                Layout.fillWidth: true
            }
            Repeater {
                model: [
                    {
                        key: "Ctrl+N / Space",
                        action: qsTr("Add a record")
                    },
                    {
                        key: "Ctrl+Z",
                        action: qsTr("Undo")
                    },
                    {
                        key: "Ctrl+Shift+Z",
                        action: qsTr("Redo")
                    },
                    {
                        key: "Ctrl+B",
                        action: qsTr("Back up")
                    },
                    {
                        key: "Ctrl+1 / 2 / 3",
                        action: qsTr("Overview / transactions / reports")
                    },
                    {
                        key: "F1 / ?",
                        action: qsTr("Keyboard shortcuts")
                    },
                    {
                        key: "Ctrl+Q",
                        action: qsTr("Quit")
                    }
                ]
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Small {
                        text: modelData.key
                        Layout.preferredWidth: 140
                    }
                    Txt {
                        text: modelData.action
                        Layout.fillWidth: true
                        font.pixelSize: Math.round(12 * theme.textScale)
                    }
                }
            }
            Action {
                text: qsTr("Got it")
                onClicked: help.close()
            }
        }
    }
}
