import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1320; height: 900
    minimumWidth: 360; minimumHeight: 600
    visible: true
    title: "Ledger — " + backend.workspace
    color: theme.background
    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground
    readonly property bool mobile: width < 760
    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property color ink: theme.foreground
    readonly property color muted: Qt.alpha(theme.foreground, 0.58)
    readonly property color panel: theme.light ? Qt.darker(theme.background, 1.025) : Qt.lighter(theme.background, 1.36)
    readonly property color line: Qt.alpha(theme.foreground, 0.09)
    // The rounded card silhouette is part of the requested visual design.
    readonly property real cardRadius: Math.max(20, theme.radius)
    readonly property var pages: [qsTr("Overview"),qsTr("Transactions"),qsTr("Monthly plan"),qsTr("Accounts"),qsTr("Categories"),qsTr("Budgets"),qsTr("Savings goals"),qsTr("Bills & subscriptions"),qsTr("Loans & debts"),qsTr("Reports"),qsTr("Workspaces & backups")]
    readonly property var pageIcons: ["penguin","arrow","calendar","wallet","basket","coin","savings","calendar","wallet","chart","folder"]
    readonly property var tables: ["","transactions","plans","accounts","categories","budgets","goals","bills","debts","",""]
    property int page: 0
    property string search: ""
    property string notice: ""
    property string editTable: "transactions"
    property var original: ({})
    property string deleteId: ""
    property string deleteTable: ""
    property string fileAction: "backup"
    property string payingBill: ""
    readonly property bool typing: editor.opened || files.opened || workspaceDialog.opened || payment.opened
    function money(cents, code) {
        const language = translator.language
        return (code || backend.currency) + " " + (Number(cents || 0)/100).toLocaleString(Qt.locale(language), 'f', 2)
    }
    function labelFor(table, key) {
        let records = backend.data[table] || []
        for (let r of records) if (r.id === key) return r.name
        return "—"
    }
    function currencyFor(r) {
        if (r.currency) return r.currency
        let a = backend.data.accounts || []
        for (let v of a) if (v.id === r.account) return v.currency
        return backend.currency
    }
    function visibleRecords() {
        let t = tables[page]
        let list = (t === "accounts" ? backend.summary.accounts : t === "budgets" ? backend.summary.budgets : backend.data[t]) || []
        return list.filter(r => (!search || (r.name + " " + (r.tags || "")).toLowerCase().includes(search.toLowerCase())) && (!(t === "transactions" || t === "plans" || t === "budgets") || (r.date || r.month || "").slice(0,7) === backend.month)).slice().reverse()
    }
    function typeText(value) { return value==="income"?qsTr("Income"):value==="expense"?qsTr("Expenses"):qsTr("Transfer") }
    function frequencyText(value) { return value==="monthly"?qsTr("Monthly"):value==="yearly"?qsTr("Yearly"):qsTr("One time") }
    function openEditor(table, record) {
        notice = ""
        editTable = table; original = record || {}
        nameField.text = original.name || ""
        amountField.text = original.amount === undefined ? "" : (original.amount / 100).toFixed(2)
        savedField.text = ((original.saved || 0)/100).toFixed(2)
        currencyField.text = original.currency || backend.currency
        dateField.text = original.date || new Date().toISOString().slice(0,10)
        monthField.text = original.month || backend.month
        tagsField.text = original.tags || ""
        colorField.text = original.color || "#a6c9ee"
        typeField.currentIndex = Math.max(0, typeField.model.indexOf(original.type || "expense"))
        frequencyField.currentIndex = Math.max(0, frequencyField.model.indexOf(original.frequency || "monthly"))
        iconField.currentIndex = Math.max(0, iconField.model.indexOf(original.icon || "wallet"))
        accountField.currentIndex = Math.max(0, accountField.model.findIndex(r => r.id === original.account))
        destinationField.currentIndex = Math.max(0, destinationField.model.findIndex(r => r.id === original.destination))
        categoryField.currentIndex = Math.max(0, categoryField.model.findIndex(r => r.id === original.category))
        parentField.currentIndex = Math.max(0, parentField.model.findIndex(r => r.id === original.parent))
        backend.clearError(); editor.open()
    }
    function saveEditor() {
        let r = {id: original.id || "", name: nameField.text.trim(), tags: tagsField.text}
        if(editTable === "categories") {
            r.color = colorField.text; r.icon = iconField.currentText; r.parent = parentField.currentValue || ""
            if(!/^#[0-9a-fA-F]{6}$/.test(r.color)) { notice=qsTr("Choose a color in #RRGGBB format."); return }
        } else {
            if(!/^-?\d{1,10}(\.\d{1,2})?$/.test(amountField.text)) { notice=qsTr("Enter a decimal amount, for example 24.50."); return }
            r.amount = Math.round(Number(amountField.text)*100)
            r.currency = currencyField.text.trim().toUpperCase()
            if(editTable === "accounts") r.icon = iconField.currentText
            if(editTable === "transactions") {r.account=accountField.currentValue || ""; r.destination=destinationField.currentValue || ""; r.category=categoryField.currentValue || ""; r.type=typeField.currentText; r.date=dateField.text}
            if(editTable === "plans") r.type=typeField.currentText
            if(editTable === "plans" || editTable === "budgets") {r.month=monthField.text; r.category=categoryField.currentValue || ""}
            if(editTable === "bills") {r.date=dateField.text; r.frequency=frequencyField.currentText}
            if(editTable === "goals" || editTable === "debts") {
                if(!/^\d{1,10}(\.\d{1,2})?$/.test(savedField.text)) {notice=qsTr("Enter a valid progress amount."); return}
                r.saved=Math.round(Number(savedField.text)*100)
            }
        }
        if(backend.saveRecord(editTable,r)) {editor.close(); notice=qsTr("Saved on this device.")}
    }
    Shortcut { sequence: "Ctrl+N"; onActivated: openEditor(tables[page] || "transactions", {}) }
    Shortcut { sequence: "Space"; enabled: !typing && !searchField.activeFocus; onActivated: openEditor("transactions", {}) }
    Shortcut { sequence: "Ctrl+Z"; enabled: !typing && !searchField.activeFocus; onActivated: backend.undo() }
    Shortcut { sequence: "Ctrl+Shift+Z"; enabled: !typing && !searchField.activeFocus; onActivated: backend.redo() }
    Shortcut { sequence: "F1"; onActivated: help.open() }
    Shortcut { sequence: "Ctrl+?"; onActivated: help.open() }
    Shortcut { sequence: "?"; enabled: !typing && !searchField.activeFocus; onActivated: help.open() }
    Shortcut { sequence: "Ctrl+Q"; onActivated: win.close() }
    Shortcut { sequence: "Ctrl+W"; onActivated: win.close() }
    Shortcut { sequence: "Q"; enabled: !typing && !searchField.activeFocus; onActivated: win.close() }
    Shortcut { sequence: "Ctrl+B"; onActivated: { fileAction="backup"; files.open() } }
    Shortcut { sequence: "Ctrl+1"; onActivated: page=0 }
    Shortcut { sequence: "Ctrl+2"; onActivated: page=1 }
    Shortcut { sequence: "Ctrl+3"; onActivated: page=9 }
    footer: ToolBar {
        visible: win.mobile
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true
        height: visible?66:0
        background: Rectangle { color: win.panel; border.color: win.line }
        RowLayout { anchors.fill: parent; anchors.margins: 6; spacing: 4
            Repeater { model: [0,1,2,9]
                delegate: Rectangle {
                    required property int modelData
                    Layout.fillWidth: true; Layout.fillHeight: true; radius: Math.min(12,win.cardRadius)
                    color: win.page===modelData?Qt.alpha(theme.accent,0.14):"transparent"
                    ColumnLayout { anchors.centerIn: parent; spacing: 2
                        Icon { name: win.pageIcons[modelData]; Layout.preferredWidth: 22; Layout.preferredHeight: 24; Layout.alignment: Qt.AlignHCenter }
                        Small { text: win.pages[modelData]; font.pixelSize: Math.round(9*theme.textScale); Layout.alignment: Qt.AlignHCenter }
                    }
                    MouseArea { anchors.fill: parent; onClicked: win.page=modelData }
                }
            }
        }
    }
    onClosing: function(close) {
        if(editor.opened) {close.accepted=false; discard.open()}
    }
    component Icon: Image { property string name: "wallet"; source: "qrc:/art/"+name+".svg"; sourceSize.width: 44; sourceSize.height: 44; fillMode: Image.PreserveAspectFit; Layout.preferredWidth: 32; Layout.preferredHeight: 34 }
    component Txt: Label { color: win.ink; font.pixelSize: Math.round(14*theme.textScale); elide: Text.ElideRight }
    component Small: Txt { color: win.muted; font.pixelSize: Math.round(12*theme.textScale) }
    component Action: Button {
        id: actionControl
        Material.roundedScale: theme.radius
        font.pixelSize: Math.round(12*theme.textScale)
        leftPadding: 14; rightPadding: 14
        background: Rectangle { implicitHeight: 36; implicitWidth: 44; radius: Math.min(10,win.cardRadius); color: actionControl.highlighted ? theme.accent : Qt.alpha(win.ink,actionControl.down?0.12:0.055); border.color: actionControl.highlighted ? "transparent" : win.line }
        contentItem: Label { text: actionControl.text; font: actionControl.font; color: actionControl.highlighted?theme.accentForeground:win.ink; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
    }
    component Card: Rectangle { color: win.panel; radius: win.cardRadius; border.color: win.line; implicitHeight: 180 }
    component Progress: Rectangle {
        property real value: 0
        property color tint: "#8dc6b0"
        implicitHeight: 8; radius: 4; color: Qt.alpha(tint,0.2)
        Rectangle { width: parent.width * Math.max(0,Math.min(1,parent.value)); height: parent.height; radius: 4; color: parent.tint }
    }
    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true
        RowLayout {
            anchors.fill: parent; spacing: 0
            Rectangle {
                visible: !win.mobile
                Layout.preferredWidth: 220; Layout.fillHeight: true
                color: win.panel
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 22; spacing: win.height<780?3:7
                    RowLayout {
                        Layout.bottomMargin: win.height<780?12:28
                        Image { source: "qrc:/ledger.svg"; Layout.preferredWidth: 38; Layout.preferredHeight: 38 }
                        ColumnLayout { spacing: 0; Txt { text: "ledger"; font.pixelSize: Math.round(26*theme.textScale); font.bold: true } Small { text: qsTr("A little more peace of mind."); font.pixelSize: Math.round(10*theme.textScale) } }
                    }
                    Small { text: qsTr("YOUR WORKSPACE"); font.letterSpacing: 1.6; Layout.bottomMargin: 8 }
                    Repeater {
                        model: win.pages
                        delegate: Rectangle {
                            required property int index
                            required property string modelData
                            Layout.fillWidth: true; implicitHeight: win.height<780?34:42; radius: Math.min(10,win.cardRadius)
                            color: win.page === index ? (theme.light ? "#ffe2ba" : Qt.alpha(theme.accent,0.15)) : "transparent"
                            RowLayout { anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 8; spacing: 12
                                Icon { name: win.pageIcons[index]; Layout.preferredWidth: 23; Layout.preferredHeight: 25 }
                                Txt { text: modelData; Layout.fillWidth: true; font.pixelSize: Math.round(11*theme.textScale); font.bold: win.page===index; wrapMode: Text.WordWrap; elide: Text.ElideNone; maximumLineCount: 2 }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: {win.page=index; win.search=""} }
                        }
                    }
                    Item { Layout.fillHeight: true }
                    Card {
                        visible: win.height>820; Layout.fillWidth: true; implicitHeight: 132
                        color: theme.light ? "#e2ede7" : Qt.alpha("#a7d7be",0.1)
                        ColumnLayout { anchors.fill: parent; anchors.margins: 15; spacing: 5
                            Icon { name: "lock"; Layout.preferredWidth: 26; Layout.preferredHeight: 28 }
                            Txt { text: qsTr("Yours. And only yours."); font.bold: true; font.pixelSize: Math.round(11*theme.textScale) }
                            Small { Layout.fillWidth: true; text: qsTr("Offline by design. No cloud, no tracking."); wrapMode: Text.WordWrap; elide: Text.ElideNone; font.pixelSize: Math.round(10*theme.textScale) }
                        }
                    }
                    Small { visible: win.height>820; text: "LEDGER  /  0.1.0"; font.pixelSize: Math.round(10*theme.textScale); Layout.topMargin: 10; font.letterSpacing: 1.8 }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 0
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: win.mobile ? 108 : 82; color: win.color
                    ColumnLayout { anchors.fill: parent; anchors.leftMargin: win.mobile?16:32; anchors.rightMargin: win.mobile?16:32; spacing: 0
                        RowLayout { Layout.fillWidth: true
                            ColumnLayout { spacing: 2; Small { text: qsTr("PERSONAL FINANCE, A LITTLE LIGHTER"); font.pixelSize: win.mobile?8:10; font.letterSpacing: 1.5 }
                                Txt { text: win.pages[win.page]; font.pixelSize: Math.round(26*theme.textScale); font.bold: true }
                            }
                            Item { Layout.fillWidth: true }
                            Action { text: win.mobile ? "+" : qsTr("+  Add transaction"); onClicked: win.openEditor("transactions",{}); highlighted: true }
                        }
                        ComboBox { visible: win.mobile; Layout.fillWidth: true; model: win.pages; currentIndex: win.page; onActivated: win.page=currentIndex; Material.roundedScale: theme.radius }
                    }
                }
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: win.line }
                RowLayout {
                    Layout.fillWidth: true; Layout.leftMargin: win.mobile?16:32; Layout.rightMargin: win.mobile?16:32; Layout.topMargin: 10; Layout.bottomMargin: 8
                    Action { text: "‹"; onClicked: {let d=new Date(backend.month+"-15"); d.setMonth(d.getMonth()-1); backend.month=d.getFullYear()+"-"+String(d.getMonth()+1).padStart(2,"0")} }
                    Txt { text: {const language=translator.language; return new Date(backend.month+"-15").toLocaleDateString(Qt.locale(language),"MMMM yyyy")} font.bold: true; Layout.fillWidth: true }
                    Action { text: "›"; onClicked: {let d=new Date(backend.month+"-15"); d.setMonth(d.getMonth()+1); backend.month=d.getFullYear()+"-"+String(d.getMonth()+1).padStart(2,"0")} }
                    ComboBox { id: currencySelect; model: ["USD","EUR","GBP","LKR","INR","JPY","AUD","CAD","CHF","AED"]; currentIndex: Math.max(0,model.indexOf(backend.currency)); implicitWidth: 90; onActivated: backend.currency=currentText; Material.roundedScale: theme.radius }
                }
                Rectangle {
                    visible: backend.error !== "" || win.notice !== ""
                    Layout.fillWidth: true; implicitHeight: message.implicitHeight+20
                    color: backend.error ? Qt.alpha("#ff958b",0.18) : Qt.alpha(theme.accent,0.12)
                    RowLayout { anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 12
                        Label { id: message; Layout.fillWidth: true; text: backend.error || win.notice; color: win.ink; wrapMode: Text.Wrap; font.pixelSize: Math.round(12*theme.textScale) }
                        Action { text: "×"; onClicked: {backend.clearError(); win.notice=""} }
                    }
                }
                ScrollView {
                    id: scroll
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    contentWidth: availableWidth
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ColumnLayout {
                        width: scroll.availableWidth
                        spacing: 18
                        Item { implicitHeight: 1; Layout.fillWidth: true }
                        ColumnLayout {
                            visible: win.page===0
                            Layout.fillWidth: true; Layout.leftMargin: win.mobile?16:32; Layout.rightMargin: win.mobile?16:32; spacing: 16
                            GridLayout {
                                Layout.fillWidth: true; columns: win.mobile ? 1 : 2; columnSpacing: 16; rowSpacing: 16
                                Card {
                                    Layout.fillWidth: true; Layout.preferredWidth: 3; implicitHeight: 246
                                    color: theme.light ? "#dcebf3" : "#263c4e"
                                    clip: true
                                    Image { source: "qrc:/art/hero.svg"; anchors.right: parent.right; anchors.bottom: parent.bottom; width: parent.width*0.68; height: 220; fillMode: Image.PreserveAspectFit; opacity: 1 }
                                    ColumnLayout { anchors.fill: parent; anchors.margins: 24; spacing: 8
                                        Small { text: qsTr("YOUR MONEY, IN A GOOD PLACE"); color: theme.light?"#394e5d":"#cee2f1"; font.pixelSize: Math.round(9*theme.textScale); font.bold: true; font.letterSpacing: 1.2 }
                                        Txt { text: qsTr("Small steps.\nBrighter days."); font.pixelSize: Math.round((win.mobile?22:29)*theme.textScale); font.bold: true; color: theme.light?"#202a36":"#f4f7f9"; Layout.maximumWidth: parent.width*0.7; wrapMode: Text.Wrap; elide: Text.ElideNone }
                                        Item { Layout.fillHeight: true }
                                        Action { text: qsTr("Make a plan  ↗"); onClicked: win.page=2 }
                                    }
                                }
                                Card {
                                    Layout.fillWidth: true; Layout.preferredWidth: 2; implicitHeight: 246
                                    color: theme.light ? "#ffe0bc" : "#533c2e"
                                    ColumnLayout { anchors.fill: parent; anchors.margins: 24; spacing: 10
                                        RowLayout { Layout.fillWidth: true; Txt { text: qsTr("Total balance"); font.bold: true } Item { Layout.fillWidth: true } Icon { name: "wallet" } }
                                        Txt { objectName: "balance"; text: win.money(backend.summary.balance); font.pixelSize: win.mobile?32:34; font.bold: true; Layout.fillWidth: true; fontSizeMode: Text.Fit; minimumPixelSize: 20 }
                                        Small { text: qsTr("Across your accounts · %1").arg(backend.currency) }
                                        Item { Layout.fillHeight: true }
                                        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: win.line }
                                        RowLayout { Layout.fillWidth: true; Small { text: qsTr("Monthly cash flow") } Item { Layout.fillWidth: true } Txt { text: win.money(backend.summary.net); font.bold: true } }
                                    }
                                }
                            }
                            GridLayout {
                                Layout.fillWidth: true; columns: win.mobile?2:4; columnSpacing: 14; rowSpacing: 14
                                Repeater {
                                    model: [{label:qsTr("Income"),value:backend.summary.income,icon:"wallet",tint:"#dcecdf"},{label:qsTr("Expenses"),value:backend.summary.expense,icon:"basket",tint:"#f9dfd8"},{label:qsTr("Net savings"),value:backend.summary.net,icon:"savings",tint:"#e9dff0"},{label:qsTr("Outstanding debt"),value:backend.summary.debt,icon:"coin",tint:"#ece6cf"}]
                                    delegate: Card {
                                        required property var modelData
                                        Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 132
                                        ColumnLayout { anchors.fill: parent; anchors.margins: 18; spacing: 8
                                            RowLayout { Layout.fillWidth: true; Icon { name: modelData.icon; Layout.preferredWidth: 26; Layout.preferredHeight: 28 } Item { Layout.fillWidth: true } Small { text: "↗" } }
                                            Small { text: modelData.label; Layout.fillWidth: true }
                                            Txt { text: win.money(modelData.value); font.pixelSize: Math.round(21*theme.textScale); font.bold: true; Layout.fillWidth: true; fontSizeMode: Text.Fit; minimumPixelSize: 13 }
                                        }
                                    }
                                }
                            }
                        }
                        GridLayout {
                            visible: win.page===0 || win.page===9
                            Layout.fillWidth: true; Layout.leftMargin: win.mobile?16:32; Layout.rightMargin: win.mobile?16:32
                            columns: win.mobile?1:2; columnSpacing: 16; rowSpacing: 16
                            Card {
                                Layout.fillWidth: true; Layout.preferredWidth: 3; implicitHeight: 286
                                ColumnLayout { anchors.fill: parent; anchors.margins: 22; spacing: 12
                                    RowLayout { Layout.fillWidth: true; Txt { text: qsTr("The bigger picture"); font.bold: true; font.pixelSize: Math.round(17*theme.textScale) } Item { Layout.fillWidth: true } Icon { name: "chart" } }
                                    Small { text: qsTr("Six months of income and expenses · %1").arg(backend.currency); Layout.fillWidth: true }
                                    RowLayout { Layout.fillWidth: true; Layout.fillHeight: true; spacing: 12
                                        Repeater {
                                            model: backend.summary.trend
                                            delegate: ColumnLayout {
                                                required property var modelData
                                                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                                                readonly property real peak: Math.max(1,...backend.summary.trend.map(r=>Math.max(r.income,r.expense)))
                                                Item { Layout.fillHeight: true; Layout.fillWidth: true
                                                    RowLayout { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; spacing: 4
                                                        Rectangle { Layout.alignment: Qt.AlignBottom; implicitWidth: win.mobile?13:20; implicitHeight: Math.max(3, Number(modelData.income)/peak*115); color: "#9dc9af"; radius: Math.min(4,theme.radius) }
                                                        Rectangle { Layout.alignment: Qt.AlignBottom; implicitWidth: win.mobile?13:20; implicitHeight: Math.max(3, Number(modelData.expense)/peak*115); color: "#ffad82"; radius: Math.min(4,theme.radius) }
                                                    }
                                                }
                                                Small { text: {const language=translator.language; return new Date(modelData.month+"-15").toLocaleDateString(Qt.locale(language),"MMM")} Layout.alignment: Qt.AlignHCenter; font.pixelSize: Math.round(10*theme.textScale) }
                                            }
                                        }
                                    }
                                    Small { text: qsTr("● Income     ● Expenses"); color: win.muted; font.pixelSize: Math.round(10*theme.textScale) }
                                }
                            }
                            Card {
                                Layout.fillWidth: true; Layout.preferredWidth: 2; implicitHeight: 286
                                ColumnLayout { anchors.fill: parent; anchors.margins: 22; spacing: 13
                                    Txt { text: qsTr("Where it went"); font.pixelSize: Math.round(17*theme.textScale); font.bold: true }
                                    Small { visible: backend.summary.breakdown.length===0; text: qsTr("No spending recorded this month."); Layout.fillWidth: true; wrapMode: Text.Wrap }
                                    Repeater { model: backend.summary.breakdown.slice(0,4)
                                        delegate: ColumnLayout { required property var modelData; Layout.fillWidth: true; spacing: 6
                                            RowLayout { Layout.fillWidth: true; Small { text: modelData.name; Layout.fillWidth: true } Txt { text: win.money(modelData.amount); font.pixelSize: Math.round(12*theme.textScale); font.bold: true } }
                                            Progress { Layout.fillWidth: true; value: modelData.amount/Math.max(1,backend.summary.expense); tint: modelData.color || "#a6c9ee" }
                                        }
                                    }
                                    Item { Layout.fillHeight: true }
                                    RowLayout { visible: win.page===9; Layout.fillWidth: true; Small { text: qsTr("Net worth") } Item { Layout.fillWidth: true } Txt { text: win.money(backend.summary.netWorth); font.bold: true } }
                                }
                            }
                        }
                        GridLayout {
                            visible: win.page===0; columns: win.mobile?1:2; Layout.fillWidth: true; Layout.leftMargin: win.mobile?16:32; Layout.rightMargin: win.mobile?16:32; rowSpacing: 16; columnSpacing: 16
                            Card {
                                Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 240
                                ColumnLayout { anchors.fill: parent; anchors.margins: 22; spacing: 14
                                    RowLayout { Layout.fillWidth: true; Txt { text: qsTr("A little room to spend"); font.bold: true; font.pixelSize: Math.round(17*theme.textScale) } Item { Layout.fillWidth: true } Icon { name: "basket" } }
                                    Small { visible: backend.summary.budgets.length===0; text: qsTr("Set a budget to keep things comfortable."); Layout.fillWidth: true; wrapMode: Text.Wrap }
                                    Repeater { model: backend.summary.budgets.slice(0,2)
                                        delegate: ColumnLayout { required property var modelData; Layout.fillWidth: true; spacing: 7
                                            RowLayout { Layout.fillWidth: true; Small { text: modelData.name; Layout.fillWidth: true } Small { text: win.money(modelData.spent)+" / "+win.money(modelData.amount) } }
                                            Progress { Layout.fillWidth: true; value: modelData.spent/modelData.amount; tint: value>1?"#ed938b":"#aacbb8" }
                                        }
                                    }
                                    Item { Layout.fillHeight: true }
                                    Action { text: qsTr("View budgets  ↗"); onClicked: win.page=5 }
                                }
                            }
                            Card {
                                Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 240
                                color: theme.light?"#ede4f1":"#3b3247"
                                ColumnLayout { anchors.fill: parent; anchors.margins: 22; spacing: 10
                                    RowLayout { Layout.fillWidth: true; Txt { text: qsTr("Something to look forward to"); font.bold: true; font.pixelSize: Math.round(16*theme.textScale); Layout.fillWidth: true } Icon { name: "savings" } }
                                    Txt { text: backend.data.goals.length?backend.data.goals[0].name:qsTr("Give your next dream a name."); font.pixelSize: Math.round(22*theme.textScale); font.bold: true; Layout.fillWidth: true; wrapMode: Text.Wrap }
                                    Small { text: backend.data.goals.length ? win.money(backend.data.goals[0].saved,backend.data.goals[0].currency)+" / "+win.money(backend.data.goals[0].amount,backend.data.goals[0].currency):qsTr("Start small. It adds up."); Layout.fillWidth: true }
                                    Progress { Layout.fillWidth: true; value: backend.data.goals.length?backend.data.goals[0].saved/backend.data.goals[0].amount:0; tint: "#c294c0" }
                                    Item { Layout.fillHeight: true }
                                    Action { text: qsTr("Your savings goals  ↗"); onClicked: win.page=6 }
                                }
                            }
                        }
                        GridLayout {
                            visible: win.page===0
                            Layout.fillWidth: true; Layout.leftMargin: win.mobile?16:32; Layout.rightMargin: win.mobile?16:32
                            columns: win.mobile?1:2; rowSpacing: 16; columnSpacing: 16
                            Card {
                                Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 290
                                ColumnLayout { anchors.fill: parent; anchors.margins: 22; spacing: 12
                                    Txt { text: qsTr("Coming up next"); font.bold: true; font.pixelSize: Math.round(18*theme.textScale) }
                                    Small { visible: backend.data.bills.length===0; text: qsTr("No bills on the horizon.") }
                                    Repeater {
                                        model: backend.data.bills.filter(r=>r.currency===backend.currency).slice().sort((a,b)=>a.date.localeCompare(b.date)).slice(0,3)
                                        delegate: RowLayout {
                                            required property var modelData
                                            Layout.fillWidth: true; spacing: 12
                                            Icon { name: "calendar"; Layout.preferredWidth: 26; Layout.preferredHeight: 28 }
                                            ColumnLayout { Layout.fillWidth: true; spacing: 3
                                                Txt { text: modelData.name; Layout.fillWidth: true; font.bold: true; font.pixelSize: Math.round(12*theme.textScale) }
                                                Small { text: modelData.date; font.pixelSize: Math.round(10*theme.textScale) }
                                            }
                                            Txt { text: win.money(modelData.amount,modelData.currency); font.bold: true; font.pixelSize: Math.round(12*theme.textScale) }
                                        }
                                    }
                                    Item { Layout.fillHeight: true }
                                    Action { text: qsTr("Manage bills  ↗"); onClicked: win.page=7 }
                                }
                            }
                            Card {
                                Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 290
                                ColumnLayout { anchors.fill: parent; anchors.margins: 22; spacing: 12
                                    Txt { text: qsTr("Little ins & outs"); font.bold: true; font.pixelSize: Math.round(18*theme.textScale) }
                                    Small { visible: backend.data.transactions.length===0; text: qsTr("Your story starts with one transaction."); Layout.fillWidth: true; wrapMode: Text.Wrap }
                                    Repeater {
                                        model: backend.data.transactions.filter(r=>r.date.slice(0,7)===backend.month && win.currencyFor(r)===backend.currency).slice().sort((a,b)=>b.date.localeCompare(a.date)).slice(0,3)
                                        delegate: RowLayout {
                                            required property var modelData
                                            Layout.fillWidth: true; spacing: 12
                                            Icon { name: modelData.type==="income"?"wallet":"basket"; Layout.preferredWidth: 26; Layout.preferredHeight: 28 }
                                            ColumnLayout { Layout.fillWidth: true; spacing: 3
                                                Txt { text: modelData.name; Layout.fillWidth: true; font.bold: true; font.pixelSize: Math.round(12*theme.textScale) }
                                                Small { text: modelData.date; font.pixelSize: Math.round(10*theme.textScale) }
                                            }
                                            Txt { text: (modelData.type==="income"?"+":"−")+win.money(modelData.amount); font.bold: true; font.pixelSize: Math.round(12*theme.textScale) }
                                        }
                                    }
                                    Item { Layout.fillHeight: true }
                                    Action { text: qsTr("All transactions  ↗"); onClicked: win.page=1 }
                                }
                            }
                        }
                        ColumnLayout {
                            visible: win.page>0 && win.page<9
                            Layout.fillWidth: true; Layout.leftMargin: win.mobile?16:32; Layout.rightMargin: win.mobile?16:32; spacing: 14
                            RowLayout { Layout.fillWidth: true
                                TextField { id: searchField; Layout.fillWidth: true; placeholderText: qsTr("Search names or tags…"); text: win.search; onTextEdited: win.search=text; Material.roundedScale: theme.radius }
                                Action { text: qsTr("+ Add"); onClicked: win.openEditor(win.tables[win.page],{}) }
                            }
                            Card {
                                visible: win.page===2; Layout.fillWidth: true; implicitHeight: 160
                                ColumnLayout { anchors.fill: parent; anchors.margins: 20; spacing: 12
                                    Txt { text: qsTr("Planned versus actual"); font.pixelSize: Math.round(18*theme.textScale); font.bold: true }
                                    Small { text: qsTr("Income: %1 planned / %2 received").arg(win.money(backend.summary.plannedIncome)).arg(win.money(backend.summary.income)); Layout.fillWidth: true }
                                    Small { text: qsTr("Expenses: %1 planned / %2 spent").arg(win.money(backend.summary.plannedExpense)).arg(win.money(backend.summary.expense)); Layout.fillWidth: true }
                                    Small { text: qsTr("Forecast cash flow: %1").arg(win.money(backend.summary.plannedIncome-backend.summary.plannedExpense)); Layout.fillWidth: true }
                                }
                            }
                            Small { visible: win.page===7; text: qsTr("Record a payment to add an expense and advance the recurring due date."); Layout.fillWidth: true; wrapMode: Text.Wrap }
                            Small { visible: win.page===8; text: qsTr("Track total owed and repayments. Net worth subtracts the remaining debt."); Layout.fillWidth: true; wrapMode: Text.Wrap }
                            Small { visible: win.page===3; text: qsTr("Opening balance plus recorded transactions. Future transactions are excluded."); Layout.fillWidth: true; wrapMode: Text.Wrap }
                            Repeater {
                                model: win.visibleRecords()
                                delegate: Card {
                                    required property var modelData
                                    Layout.fillWidth: true; implicitHeight: [5,6,8].includes(win.page)?(win.mobile?184:132):(win.mobile?148:98)
                                    ColumnLayout { anchors.fill: parent; anchors.margins: 16; spacing: 4
                                        RowLayout { Layout.fillWidth: true
                                            Icon { name: modelData.icon || win.pageIcons[win.page] }
                                            ColumnLayout { Layout.fillWidth: true; spacing: 4
                                                Txt { text: modelData.name; font.bold: true; Layout.fillWidth: true; font.pixelSize: Math.round(15*theme.textScale) }
                                                Small { Layout.fillWidth: true; text: win.page===1 ? (modelData.date+" · "+win.labelFor("accounts",modelData.account)+" · "+win.labelFor("categories",modelData.category)) : (modelData.date || modelData.month || modelData.tags || (modelData.parent ? win.labelFor("categories",modelData.parent) : qsTr("On this device"))); elide: Text.ElideRight }
                                            }
                                            Txt { visible: win.page!==4; text: (win.page===1?(modelData.type==="income"?"+":modelData.type==="expense"?"−":"↔ "):"")+win.money(win.page===3?modelData.balance:modelData.amount,win.currencyFor(modelData)); font.pixelSize: win.mobile?15:20; font.bold: true }
                                            RowLayout { visible: !win.mobile; Action { visible: win.page===7; text: qsTr("Record payment"); onClicked: {win.payingBill=modelData.id; payment.open()} }
                                            Action { text: qsTr("Edit"); onClicked: win.openEditor(win.tables[win.page],modelData) } Action { text: "×"; onClicked: {win.deleteTable=win.tables[win.page]; win.deleteId=modelData.id; confirmDelete.open()} } }
                                        }
                                        Progress { visible: [5,6,8].includes(win.page); Layout.fillWidth: true; value: (win.page===5?(modelData.spent||0):(modelData.saved||0))/Math.max(1,modelData.amount); tint: "#c1a3cf" }
                                        Small { visible: [5,6,8].includes(win.page); text: win.page===5?qsTr("Spent: %1").arg(win.money(modelData.spent,modelData.currency)):qsTr("Progress: %1").arg(win.money(modelData.saved,modelData.currency)) }
                                        RowLayout { visible: win.mobile; Layout.alignment: Qt.AlignRight; Action { visible: win.page===7; text: qsTr("Record payment"); onClicked: {win.payingBill=modelData.id; payment.open()} }
                                            Action { text: qsTr("Edit"); onClicked: win.openEditor(win.tables[win.page],modelData) } Action { text: qsTr("Delete"); onClicked: {win.deleteTable=win.tables[win.page]; win.deleteId=modelData.id; confirmDelete.open()} } }
                                    }
                                }
                            }
                            Card {
                                visible: win.visibleRecords().length===0; Layout.fillWidth: true; implicitHeight: 260
                                ColumnLayout { anchors.centerIn: parent; width: parent.width-48; spacing: 14
                                    Icon { name: win.pageIcons[win.page]; Layout.preferredWidth: 60; Layout.preferredHeight: 64; Layout.alignment: Qt.AlignHCenter }
                                    Txt { text: qsTr("A fresh page for your money."); font.pixelSize: Math.round(20*theme.textScale); font.bold: true; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter }
                                    Small { text: qsTr("Add your first record, or explore a demo in Workspaces & backups."); Layout.fillWidth: true; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideNone }
                                    Action { text: qsTr("+ Add a record"); Layout.alignment: Qt.AlignHCenter; onClicked: win.openEditor(win.tables[win.page],{}) }
                                }
                            }
                        }
                        ColumnLayout {
                            visible: win.page===10; Layout.fillWidth: true; Layout.leftMargin: win.mobile?16:32; Layout.rightMargin: win.mobile?16:32; spacing: 16
                            Card {
                                Layout.fillWidth: true; implicitHeight: 270
                                ColumnLayout { anchors.fill: parent; anchors.margins: 22; spacing: 12
                                    RowLayout { Layout.fillWidth: true; Icon { name: "folder" } Txt { text: qsTr("A space for every part of life"); font.pixelSize: Math.round(20*theme.textScale); font.bold: true; Layout.fillWidth: true } }
                                    Small { text: qsTr("Keep personal, family, and business finances separate."); wrapMode: Text.Wrap; Layout.fillWidth: true }
                                    ComboBox { model: backend.workspaces; currentIndex: Math.max(0,model.indexOf(backend.workspace)); Layout.fillWidth: true; onActivated: backend.selectWorkspace(currentText); Material.roundedScale: theme.radius }
                                    Flow { Layout.fillWidth: true; spacing: 8
                                        Action { text: qsTr("New workspace"); onClicked: {demoCheck.checked=false; workspaceDialog.open()} }
                                        Action { text: qsTr("Explore a demo"); onClicked: {workspaceName.text="Demo"; demoCheck.checked=true; workspaceDialog.open()} }
                                    }
                                }
                            }
                            Card {
                                Layout.fillWidth: true; implicitHeight: 295
                                ColumnLayout { anchors.fill: parent; anchors.margins: 22; spacing: 12
                                    Txt { text: qsTr("Your data, in your hands"); font.pixelSize: Math.round(20*theme.textScale); font.bold: true; Layout.fillWidth: true }
                                    Small { text: qsTr("Create local JSON backups or move transactions with CSV. Files stay on your device."); wrapMode: Text.Wrap; elide: Text.ElideNone; Layout.fillWidth: true }
                                    Flow { Layout.fillWidth: true; spacing: 8
                                        Repeater { model: [qsTr("Back up"),qsTr("Restore"),qsTr("Export CSV"),qsTr("Import CSV")]
                                            delegate: Action { required property string modelData; required property int index; text: modelData; onClicked: {win.fileAction=["backup","restore","export","import"][index]; files.open()} }
                                        }
                                    }
                                    Small { text: qsTr("Storage: %1").arg(backend.location); wrapMode: Text.Wrap; elide: Text.ElideNone; Layout.fillWidth: true; font.pixelSize: Math.round(11*theme.textScale) }
                                    Small { text: qsTr("Backups are plain files. Store them somewhere private."); Layout.fillWidth: true; wrapMode: Text.Wrap }
                                    Item { Layout.fillHeight: true }
                                }
                            }
                        }
                        Small { visible: win.page===9; Layout.fillWidth: true; Layout.leftMargin: 32; Layout.rightMargin: 32; text: qsTr("Reports use posted transactions in the selected currency. Savings = income − expenses. Net worth = account balances − outstanding debt."); wrapMode: Text.Wrap; elide: Text.ElideNone }
                        RowLayout { Layout.fillWidth: true; Layout.leftMargin: win.mobile?16:32; Layout.rightMargin: win.mobile?16:32; Layout.bottomMargin: 24
                            Small { text: "●  "+qsTr("Local-first. Offline-ready."); font.pixelSize: Math.round(10*theme.textScale); Layout.fillWidth: true }
                            Small { text: backend.workspace; font.pixelSize: Math.round(10*theme.textScale) }
                            Action { text: "?"; onClicked: help.open() }
                        }
                    }
                }
            }
        }
    }
    Dialog {
        id: editor; objectName: "editor"
        anchors.centerIn: Overlay.overlay; width: Math.min(win.width-24,490); height: Math.min(win.height-32,700)
        modal: true; focus: true; title: original.id ? qsTr("Edit record") : qsTr("A new little entry")
        closePolicy: Popup.NoAutoClose
        Material.roundedScale: theme.radius
        background: Rectangle { color: win.panel; radius: win.cardRadius; border.color: win.line }
        onOpened: nameField.forceActiveFocus()
        footer: DialogButtonBox {
            LayoutMirroring.enabled: win.rightToLeft; LayoutMirroring.childrenInherit: true
            Button { text: qsTr("Cancel"); DialogButtonBox.buttonRole: DialogButtonBox.RejectRole; Material.roundedScale: theme.radius }
            Button { objectName: "saveEntry"; text: qsTr("Save"); DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole; Material.roundedScale: theme.radius }
            onRejected: editor.close()
            onAccepted: win.saveEditor()
        }
        ScrollView { anchors.fill: parent; contentWidth: availableWidth; clip: true
            ColumnLayout { width: parent.width; spacing: 10; LayoutMirroring.enabled: win.rightToLeft; LayoutMirroring.childrenInherit: true
                TextField { id: nameField; objectName: "nameField"; Layout.fillWidth: true; placeholderText: qsTr("Name"); maximumLength: 200; Material.roundedScale: theme.radius }
                TextField { id: amountField; objectName: "amountField"; Layout.fillWidth: true; visible: win.editTable!=="categories"; placeholderText: win.editTable==="accounts" ? qsTr("Opening balance") : qsTr("Amount / target"); inputMethodHints: Qt.ImhFormattedNumbersOnly; Material.roundedScale: theme.radius }
                TextField { id: currencyField; Layout.fillWidth: true; visible: win.editTable!=="categories" && win.editTable!=="transactions"; placeholderText: qsTr("Currency (USD, EUR, LKR…)"); maximumLength: 3; Material.roundedScale: theme.radius }
                Small { visible: win.editTable==="transactions"; text: qsTr("Type"); Layout.fillWidth: true }
                ComboBox { id: typeField; displayText: win.typeText(currentText)
                    delegate: ItemDelegate { required property string modelData; required property int index; width: typeField.width; text: win.typeText(modelData); highlighted: typeField.highlightedIndex===index; Material.roundedScale: theme.radius }
                    visible: win.editTable==="transactions" || win.editTable==="plans"; Layout.fillWidth: true; model: win.editTable==="plans"?["expense","income"]:["expense","income","transfer"]; Material.roundedScale: theme.radius }
                Small { visible: win.editTable==="transactions"; text: qsTr("Account"); Layout.fillWidth: true }
                ComboBox { id: accountField; visible: win.editTable==="transactions"; Layout.fillWidth: true; model: backend.data.accounts; textRole: "name"; valueRole: "id"; Material.roundedScale: theme.radius }
                Small { visible: win.editTable==="transactions" && typeField.currentText==="transfer"; text: qsTr("Destination account"); Layout.fillWidth: true }
                ComboBox { id: destinationField; visible: win.editTable==="transactions" && typeField.currentText==="transfer"; Layout.fillWidth: true; model: backend.data.accounts; textRole: "name"; valueRole: "id"; Material.roundedScale: theme.radius }
                Small { visible: ["transactions","budgets","plans"].includes(win.editTable); text: qsTr("Category"); Layout.fillWidth: true }
                ComboBox { id: categoryField; visible: ["transactions","budgets","plans"].includes(win.editTable); Layout.fillWidth: true; model: [{id:"",name:qsTr("Uncategorized")}].concat(backend.data.categories); textRole: "name"; valueRole: "id"; Material.roundedScale: theme.radius }
                Small { visible: win.editTable==="categories"; text: qsTr("Parent category"); Layout.fillWidth: true }
                ComboBox { id: parentField; visible: win.editTable==="categories"; Layout.fillWidth: true; model: [{id:"",name:qsTr("None")}].concat(backend.data.categories); textRole: "name"; valueRole: "id"; Material.roundedScale: theme.radius }
                TextField { id: dateField; visible: win.editTable==="transactions" || win.editTable==="bills"; Layout.fillWidth: true; placeholderText: qsTr("Date (YYYY-MM-DD)"); Material.roundedScale: theme.radius }
                TextField { id: monthField; visible: win.editTable==="plans" || win.editTable==="budgets"; Layout.fillWidth: true; placeholderText: qsTr("Month (YYYY-MM)"); Material.roundedScale: theme.radius }
                TextField { id: savedField; visible: win.editTable==="goals" || win.editTable==="debts"; Layout.fillWidth: true; placeholderText: win.editTable==="debts"?qsTr("Repaid so far"):qsTr("Saved so far"); Material.roundedScale: theme.radius }
                Small { visible: win.editTable==="bills"; text: qsTr("Recurrence"); Layout.fillWidth: true }
                ComboBox { id: frequencyField; displayText: win.frequencyText(currentText)
                    delegate: ItemDelegate { required property string modelData; required property int index; width: frequencyField.width; text: win.frequencyText(modelData); highlighted: frequencyField.highlightedIndex===index; Material.roundedScale: theme.radius }
                    visible: win.editTable==="bills"; Layout.fillWidth: true; model: ["monthly","yearly","once"]; Material.roundedScale: theme.radius }
                Small { visible: win.editTable==="categories" || win.editTable==="accounts"; text: qsTr("Icon"); Layout.fillWidth: true }
                ComboBox { id: iconField; visible: win.editTable==="categories" || win.editTable==="accounts"; Layout.fillWidth: true; model: ["wallet","home","basket","star","savings","chart","calendar","coin","penguin"]; Material.roundedScale: theme.radius }
                TextField { id: colorField; visible: win.editTable==="categories"; Layout.fillWidth: true; placeholderText: qsTr("Color (#RRGGBB)"); Material.roundedScale: theme.radius }
                TextField { id: tagsField; Layout.fillWidth: true; placeholderText: qsTr("Tags / notes"); maximumLength: 500; Material.roundedScale: theme.radius }
                Label { visible: backend.error!==""; text: backend.error; color: win.ink; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12*theme.textScale) }
                Label { visible: win.notice!==""; text: win.notice; color: win.ink; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12*theme.textScale) }
            }
        }
    }
    Dialog {
        id: discard; objectName: "discard"; anchors.centerIn: Overlay.overlay; width: Math.min(win.width-24,420)
        modal: true; focus: true; title: qsTr("Discard this unfinished entry?")
        standardButtons: Dialog.Discard | Dialog.Cancel; Material.roundedScale: theme.radius
        background: Rectangle { color: win.panel; radius: win.cardRadius }
        contentItem: Item { implicitWidth: 360; implicitHeight: 80; Label { anchors.fill: parent; text: qsTr("This entry has not been saved. Cancel to keep editing."); color: win.ink; wrapMode: Text.Wrap } }
        onDiscarded: {editor.close(); win.close()}
    }
    Dialog {
        id: payment; objectName: "payment"; anchors.centerIn: Overlay.overlay
        width: Math.min(win.width-24,430); modal: true; focus: true
        title: qsTr("Record bill payment"); standardButtons: Dialog.Save | Dialog.Cancel
        Material.roundedScale: theme.radius
        background: Rectangle { color: win.panel; radius: win.cardRadius }
        contentItem: ColumnLayout { LayoutMirroring.enabled: win.rightToLeft; LayoutMirroring.childrenInherit: true; implicitWidth: 360; spacing: 12
            Label { text: qsTr("This records an expense today. No money is sent. Recurring bills move to the next due date."); color: win.ink; Layout.fillWidth: true; wrapMode: Text.Wrap }
            ComboBox { id: payingAccount; model: backend.data.accounts; textRole: "name"; valueRole: "id"; Layout.fillWidth: true; Material.roundedScale: theme.radius }
        }
        onAccepted: if(backend.payBill(win.payingBill,payingAccount.currentValue || "")) win.notice=qsTr("Payment recorded.")
    }
    Dialog {
        id: confirmDelete; objectName: "confirmDelete"; anchors.centerIn: Overlay.overlay; width: Math.min(win.width-32,420); modal: true; focus: true
        title: qsTr("Delete this record?"); standardButtons: Dialog.Yes | Dialog.Cancel; Material.roundedScale: theme.radius
        background: Rectangle { color: win.panel; radius: win.cardRadius }
        contentItem: Item { implicitWidth: 360; implicitHeight: 90; Label { anchors.fill: parent; text: qsTr("You can undo this while the workspace stays open. Records in use cannot be deleted."); wrapMode: Text.Wrap; color: win.ink } }
        onAccepted: backend.removeRecord(win.deleteTable,win.deleteId)
    }
    Dialog {
        id: workspaceDialog; objectName: "workspaceDialog"; anchors.centerIn: Overlay.overlay; width: Math.min(win.width-24,440); modal: true; focus: true; title: qsTr("New workspace"); Material.roundedScale: theme.radius
        background: Rectangle { color: win.panel; radius: win.cardRadius }
        standardButtons: Dialog.Save | Dialog.Cancel
        contentItem: ColumnLayout { LayoutMirroring.enabled: win.rightToLeft; LayoutMirroring.childrenInherit: true; implicitWidth: 360
            TextField { id: workspaceName; Layout.fillWidth: true; placeholderText: qsTr("Workspace name"); maximumLength: 40; Material.roundedScale: theme.radius }
            CheckBox { id: demoCheck; text: qsTr("Include made-up demo data") }
        }
        onAccepted: if(backend.createWorkspace(workspaceName.text.trim(),demoCheck.checked)) {win.page=0; win.notice=qsTr("Your workspace is ready.")}
    }
    Dialog {
        id: files; objectName: "files"; anchors.centerIn: Overlay.overlay; width: Math.min(win.width-24,480); modal: true; focus: true; title: qsTr("Local file"); Material.roundedScale: theme.radius
        background: Rectangle { color: win.panel; radius: win.cardRadius }
        standardButtons: Dialog.Ok | Dialog.Cancel
        onOpened: {pathField.text=""; pathField.forceActiveFocus()}
        contentItem: ColumnLayout { LayoutMirroring.enabled: win.rightToLeft; LayoutMirroring.childrenInherit: true; implicitWidth: 360; spacing: 12
            Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: win.ink; text: win.fileAction==="restore"?qsTr("Restore replaces this workspace. A recovery copy is saved first. Undo is also available."):qsTr("Enter an absolute local file path. Exports create a new file and never overwrite existing files.") }
            TextField { id: pathField; Layout.fillWidth: true; placeholderText: qsTr("Absolute file path"); Material.roundedScale: theme.radius }
            Small { visible: win.fileAction==="import"; Layout.fillWidth: true; wrapMode: Text.Wrap; elide: Text.ElideNone; text: qsTr("Use Ledger's CSV format. Account and category IDs must exist in this workspace. Duplicate IDs are rejected.") }
        }
        onAccepted: {
            let ok=false
            if(win.fileAction==="backup") ok=backend.backup(pathField.text)
            if(win.fileAction==="restore") ok=backend.restore(pathField.text)
            if(win.fileAction==="export") ok=backend.exportCsv(pathField.text)
            if(win.fileAction==="import") ok=backend.importCsv(pathField.text)
            if(ok) win.notice=qsTr("File operation completed.")
        }
    }
    Popup {
        id: help; objectName: "help"; anchors.centerIn: Overlay.overlay; width: Math.min(win.width-32,440); padding: 24; modal: true; focus: true
        background: Rectangle { color: win.panel; radius: win.cardRadius; border.color: win.line }
        contentItem: ColumnLayout { LayoutMirroring.enabled: win.rightToLeft; LayoutMirroring.childrenInherit: true; implicitWidth: 360; spacing: 12
            Txt { text: qsTr("A few handy shortcuts"); font.pixelSize: Math.round(21*theme.textScale); font.bold: true; Layout.fillWidth: true }
            Repeater { model: [{key:"Ctrl+N / Space",action:qsTr("Add a record")},{key:"Ctrl+Z",action:qsTr("Undo")},{key:"Ctrl+Shift+Z",action:qsTr("Redo")},{key:"Ctrl+B",action:qsTr("Back up")},{key:"Ctrl+1 / 2 / 3",action:qsTr("Overview / transactions / reports")},{key:"F1 / ?",action:qsTr("Keyboard shortcuts")},{key:"Ctrl+Q",action:qsTr("Quit")}]
                delegate: RowLayout { required property var modelData; Layout.fillWidth: true
                    Small { text: modelData.key; Layout.preferredWidth: 140 } Txt { text: modelData.action; Layout.fillWidth: true; font.pixelSize: Math.round(12*theme.textScale) }
                }
            }
            Action { text: qsTr("Got it"); onClicked: help.close() }
        }
    }
}
