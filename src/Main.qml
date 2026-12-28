import "RecordOrder.js" as RecordOrder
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
    palette.window: LedgerStyle.paper
    palette.windowText: LedgerStyle.ink
    palette.text: LedgerStyle.ink
    palette.buttonText: LedgerStyle.ink
    palette.base: LedgerStyle.surface
    palette.button: LedgerStyle.surface
    palette.highlight: LedgerStyle.neon
    palette.highlightedText: LedgerStyle.ink
    Material.theme: Material.Light
    Material.accent: LedgerStyle.ink
    Material.background: LedgerStyle.paper
    Material.foreground: LedgerStyle.ink
    readonly property bool mobile: Qt.platform.os === "android" || width < 760
    readonly property bool shortWindow: height < 800
    readonly property bool tinyWindow: height < 600
    readonly property real systemTopInset: Qt.platform.os === "android" ? SafeArea.margins.top : 0
    readonly property real systemBottomInset: Qt.platform.os === "android" ? SafeArea.margins.bottom : 0
    readonly property real usableHeight: height - systemTopInset - systemBottomInset
    readonly property bool compactEditor: usableHeight < 500
    readonly property bool numericPadAvailable: mobile && editTable === "transactions" && usableHeight >= 620
    property bool amountPadOpen: false
    onActiveFocusItemChanged: {
        if(entryEditor && entryEditor.opened && win.mobile) {
            const focus=activeFocusItem;
            if(focus === entryEditor.amountInput) { amountPadOpen=win.numericPadAvailable; if(Qt.platform.os === "android" && amountPadOpen) Qt.inputMethod.hide(); }
            else if(focus && ("cursorPosition" in focus || "currentIndex" in focus)) amountPadOpen=false;
        }
        Qt.callLater(function() { win.revealFocusedFormField(); });
    }
    onHeightChanged: Qt.callLater(function() { win.revealFocusedFormField(); })
    function revealFocusedFormField() { if(entryEditor) entryEditor.revealFocus(); }
    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property color ink: LedgerStyle.ink
    readonly property color muted: LedgerStyle.muted
    readonly property color panel: LedgerStyle.card
    readonly property color line: LedgerStyle.border
    // The rounded card silhouette is part of the requested visual design.
    readonly property real cardRadius: LedgerStyle.cardRadius
    readonly property var pages: [qsTr("Overview"), qsTr("Transactions"), qsTr("Monthly plan"), qsTr("Accounts"), qsTr("Categories"), qsTr("Budgets"), qsTr("Savings goals"), qsTr("Bills & subscriptions"), qsTr("Loans & debts"), qsTr("Reports"), qsTr("Workspaces & backups")]
    readonly property var pageIcons: ["home", "arrow", "calendar", "wallet", "basket", "coin", "savings", "calendar", "wallet", "chart", "folder"]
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
    property bool entryEditing: false
    readonly property var activeEditor: entryEditor
    readonly property bool typing: !!activeEditor && activeEditor.opened || files.opened || workspaceDialog.opened || payment.opened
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
            spotify: "Spotify", claude: "Claude", card: qsTr("Card"), exchange: qsTr("Currency exchange"), wifi: qsTr("Internet"), phone: qsTr("Mobile"), cloud: qsTr("Cloud"), bolt: qsTr("Utilities"), shield: qsTr("Safety net"), computer: qsTr("Computer"), flight: qsTr("Travel"), money: qsTr("Money"), gym: qsTr("Gym"),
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
    function recentRecords(records, completedLast) {
        if (!completedLast) return RecordOrder.newest(records, false);
        const postedIds = new Set(backend.data.transactions.map(t => t.id));
        return RecordOrder.newest(records.map(r => Object.assign({}, r, {
            _done: !!r._done || (!!r.transactionId && postedIds.has(r.transactionId))
        })), true);
    }
    function visibleRecords() {
        let t = tables[page];
        let list = (t === "accounts" ? backend.summary.accounts : t === "budgets" ? backend.summary.budgets : backend.data[t]) || [];
        return list.filter(r => (!search || (r.name + " " + (r.tags || "")).toLowerCase().includes(search.toLowerCase())) && (!(t === "transactions" || t === "plans" || t === "budgets") || (r.date || r.month || "").slice(0, 7) === backend.month)).slice();
    }
    function typeText(value) {
        return value === "income" ? qsTr("Income") : value === "expense" ? qsTr("Expenses") : qsTr("Transfer");
    }
    function frequencyText(value) {
        return value === "monthly" ? qsTr("Monthly") : value === "yearly" ? qsTr("Yearly") : qsTr("One time");
    }
    function completePlannedItem(plan) {
        const accounts=backend.data.accounts.filter(a => a.currency === plan.currency);
        const account=accounts.length ? accounts[0].id : "";
        openEditor("transactions",{name:plan.name,amount:plan.amount,type:plan.type,category:plan.category || "",currency:plan.currency,tags:plan.tags || "",account:account,date:today});
        completingPlan=plan.id;
        entryEditor.selectAccount(account);
    }
    function openEditor(table,record) {
        completingPlan="";
        notice="";
        editTable=table;
        original=record && record.id ? (backend.data[table].find(r => r.id === record.id) || record) : (record || {});
        backend.clearError();
        amountPadOpen=false;
        entryEditor.prepare(original);
        entryEditor.open();
    }
    function saveEditor() { entryEditor.save(); }
    function openMonthPicker() { mainHeader.openMonth(); }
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
    Shortcut { sequence: "Ctrl+F"; enabled: !typing; onActivated: win.mobile ? win.page = 1 : mainHeader.focusSearch() }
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
    LedgerBottomBar {
        app: win
        parent: Overlay.overlay
        visible: win.mobile && !win.welcoming && (!activeEditor || !activeEditor.visible) && !files.visible && !workspaceDialog.visible && !payment.visible && !help.visible && !discard.visible && !confirmDelete.visible
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: win.systemBottomInset + 20
        width: Math.min(348, win.width - 24)
        height: 56
        z: 12
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true
    }
    onClosing: function (close) {
        if (activeEditor && activeEditor.opened) {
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
        MobileDashboardPage { app: win }
    }
    Component {
        id: desktopDashboardView
        DesktopDashboardPage { app: win }
    }
    Component {
        id: planView
        MobilePlanPage { app: win }
    }
    Component {
        id: desktopPlanView
        DesktopPlanPage { app: win }
    }
    Component {
        id: activityView
        MobileActivityPage { app: win }
    }
    Component {
        id: desktopActivityView
        DesktopActivityPage { app: win }
    }
    Component {
        id: budgetsView
        MobileBudgetsPage { app: win }
    }
    Component {
        id: desktopBudgetsView
        DesktopBudgetsPage { app: win }
    }
    Component {
        id: reportsView
        MobileReportsPage { app: win }
    }
    Component {
        id: desktopReportsView
        DesktopReportsPage { app: win }
    }
    Component {
        id: backupView
        MobileBackupPage { app: win }
    }
    Component {
        id: desktopBackupView
        DesktopBackupPage { app: win }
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
                Layout.preferredWidth: 240
                Layout.fillHeight: true
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0
                LedgerHeader { id: mainHeader; app: win; visible: !win.mobile; Layout.fillWidth: true }
                MobileHeader { app: win; visible: win.mobile; Layout.fillWidth: true }
                LedgerCard {
                    visible: backend.error !== "" || win.notice !== ""
                    Layout.fillWidth: true
                    Layout.leftMargin: win.mobile ? 20 : 32
                    Layout.rightMargin: win.mobile ? 20 : 32
                    Layout.bottomMargin: 12
                    color: backend.error !== "" ? LedgerStyle.surface : LedgerStyle.surface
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
                            spacing: win.mobile ? 12 : 16
                            Item {
                                Layout.fillWidth: true
                                implicitHeight: win.mobile ? 1 : 16
                            }
                            Loader {
                                id: pageLoader
                                objectName: "currentView"
                                Layout.maximumWidth: win.mobile ? 408 : 1088
                                Layout.alignment: (win.mobile ? Qt.AlignHCenter : Qt.AlignLeft) | Qt.AlignTop
                                active: !win.welcoming && (win.workspaceAvailable || win.page === 10)
                                asynchronous: true
                                Layout.fillWidth: true
                                Layout.leftMargin: win.mobile ? 20 : 32
                                Layout.rightMargin: win.mobile ? 20 : 32
                                Layout.preferredHeight: item ? (item as Item).implicitHeight : 0
                                sourceComponent: win.page === 0 ? (win.mobile ? dashboardView : desktopDashboardView) : win.page === 2 ? (win.mobile ? planView : desktopPlanView) : [1, 3].includes(win.page) ? (win.mobile ? activityView : desktopActivityView) : [5, 6, 7, 8].includes(win.page) ? (win.mobile ? budgetsView : desktopBudgetsView) : win.page === 9 ? (win.mobile ? reportsView : desktopReportsView) : (win.mobile ? backupView : desktopBackupView)
                                onLoaded: pageFlick.contentY = 0
                                opacity: status === Loader.Ready ? 1 : 0
                                Behavior on opacity {
                                    enabled: pageLoader.status === Loader.Ready && LedgerStyle.motionEnabled
                                    NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                                }
                            }
                            LedgerState {
                                objectName: "workspaceError"
                                visible: !win.workspaceAvailable && win.page !== 10
                                Layout.fillWidth: true
                                Layout.leftMargin: win.mobile ? 20 : 32
                                Layout.rightMargin: win.mobile ? 20 : 32
                                heading: qsTr("Workspace unavailable")
                                detail: qsTr("Choose an existing workspace or create a new one. Your files have not been changed.")
                                action: qsTr("Open workspaces")
                                onRetry: win.page = 10
                            }
                            LedgerState {
                                id: loadingState
                                objectName: "viewLoadingState"
                                property bool delayed: false
                                readonly property bool pending: pageLoader.status === Loader.Loading || LedgerStyle.loading
                                visible: pending && delayed
                                onPendingChanged: {
                                    delayed = false;
                                    if (pending) loadingDelay.restart();
                                    else loadingDelay.stop();
                                }
                                Timer {
                                    id: loadingDelay
                                    interval: 180
                                    onTriggered: loadingState.delayed = loadingState.pending
                                }
                                Layout.fillWidth: true
                                Layout.leftMargin: win.mobile ? 20 : 32
                                Layout.rightMargin: win.mobile ? 20 : 32
                                busy: true
                                heading: qsTr("Getting your view ready…")
                                detail: qsTr("Your data stays local, with optional device sync.")
                            }
                            LedgerState {
                                visible: pageLoader.status === Loader.Error || LedgerStyle.failed
                                Layout.fillWidth: true
                                Layout.leftMargin: win.mobile ? 20 : 32
                                Layout.rightMargin: win.mobile ? 20 : 32
                                heading: qsTr("This view could not be loaded.")
                                detail: qsTr("Check the app installation and try again. Your financial files are unchanged.")
                                action: qsTr("Try again")
                                onRetry: {
                                    pageLoader.active = false;
                                    pageLoader.active = true;
                                }
                            }
                            Item { Layout.fillWidth: true; implicitHeight: win.mobile ? 100+win.systemBottomInset : 16 }

                        }
                    }
                }
            }
        }
    }
    WelcomePage {
        app: win
        anchors.fill: parent
        visible: win.welcoming
        z: 20
    }
    LedgerEntryEditor { id: entryEditor; app: win }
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
            if(activeEditor) activeEditor.close();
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
