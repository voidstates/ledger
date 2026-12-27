import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: header
    required property var app
    color: LedgerStyle.paper
    implicitHeight: app.mobile ? (app.tinyWindow ? 116 : 128) + app.systemTopInset : 84
    readonly property string desktopTitle: [5,6].includes(app.page) ? qsTr("Budgets & goals") : [7,8].includes(app.page) ? qsTr("Bills & debt") : [4,10].includes(app.page) ? qsTr("Settings") : app.pages[app.page]
    readonly property string actionLabel: app.page === 3 ? qsTr("Add account") : [5,6].includes(app.page) ? qsTr("Add goal") : [7,8].includes(app.page) ? qsTr("Add bill") : app.page === 9 ? qsTr("Export CSV") : qsTr("Add transaction")
    function primaryAction() {
        if(app.page === 9) app.openFile("export");
        else app.openEditor(app.page === 3 ? "accounts" : [5,6].includes(app.page) ? "goals" : [7,8].includes(app.page) ? "bills" : "transactions",{});
    }
    function openMonth() { month.open(); }
    function focusSearch() { search.forceActiveFocus(); search.selectAll(); }
    Rectangle { visible: !header.app.mobile; anchors.bottom: parent.bottom; width: parent.width; height: 1; color: LedgerStyle.border }
    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: header.app.mobile ? 20 : 32
        anchors.rightMargin: header.app.mobile ? 20 : 32
        anchors.topMargin: header.app.mobile ? header.app.systemTopInset + 14 : 15
        anchors.bottomMargin: header.app.mobile ? 8 : 15
        spacing: header.app.tinyWindow ? 8 : 14
        RowLayout {
            Layout.fillWidth: true
            spacing: 9
            LedgerBrand { visible: header.app.mobile; compact: true }
            LedgerLabel {
                visible: !header.app.mobile
                text: header.desktopTitle || "Ledger"
                Layout.fillWidth: true
                font.pixelSize: 24
                font.weight: Font.ExtraBold
                font.letterSpacing: -0.8
                fontSizeMode: Text.Fit
                minimumPixelSize: 18
            }
            Item { visible: header.app.mobile; Layout.fillWidth: true }
            LedgerField {
                id: search
                objectName: "headerSearch"
                visible: !header.app.mobile && header.app.width > 1120 && ![4,7,8,9,10].includes(header.app.page)
                Layout.preferredWidth: 218
                implicitHeight: 44
                Layout.minimumHeight: 44
                font.pixelSize: 12
                placeholderText: header.app.page === 2 ? qsTr("Search plan…") : header.app.page === 3 ? qsTr("Search accounts…") : [5,6].includes(header.app.page) ? qsTr("Search budgets or goals…") : qsTr("Search transactions…")
                leftPadding: 40
                LedgerIcon { name: "search"; badge: false; ink: LedgerStyle.muted; width: 18; height: 18; anchors.left: parent.left; anchors.leftMargin: 13; anchors.verticalCenter: parent.verticalCenter }
                text: header.app.search
                Accessible.name: qsTr("Search transactions")
                onTextEdited: {
                    const term = text;
                    if (![1,2,3,4,5,6,7,8].includes(header.app.page)) header.app.page = 1;
                    header.app.search = term;
                }
            }
            LedgerButton {
                objectName: header.app.mobile ? "desktopMonthPicker" : "monthPicker"
                text: {
                    const language = translator.language;
                    return new Date(backend.month + "-15").toLocaleDateString(Qt.locale(language), "MMM yyyy") + (header.app.mobile ? "" : " · " + backend.currency);
                }
                font.family: LedgerStyle.mono
                font.pixelSize: header.app.mobile ? 10 : 11
                fill: header.app.mobile ? LedgerStyle.surface : LedgerStyle.paper
                Accessible.name: qsTr("Month and currency")
                onClicked: month.open()
            }
            LedgerButton {
                visible: !header.app.mobile && header.app.width >= 1040 && [7,8].includes(header.app.page)
                text: qsTr("Add loan")
                fill: LedgerStyle.surface
                onClicked: header.app.openEditor("debts",{})
            }
            LedgerButton {
                visible: !header.app.mobile && ![2,4,10].includes(header.app.page)
                text: (header.app.page === 9 ? "" : "+ ") + header.actionLabel
                fill: LedgerStyle.ink
                enabled: header.app.workspaceAvailable
                Accessible.name: header.actionLabel
                onClicked: header.primaryAction()
            }
            LedgerIconButton { visible: header.app.mobile; symbol: "settings"; accessibleLabel: qsTr("Settings"); onClicked: header.app.page = 10 }
        }
        RowLayout {
            visible: header.app.mobile
            Layout.fillWidth: true
            spacing: 8
            LedgerLabel { text: header.app.pages[header.app.page] || "Ledger"; Layout.fillWidth: true; font.pixelSize: 24; font.weight: Font.ExtraBold; font.letterSpacing: -0.8; fontSizeMode: Text.Fit; minimumPixelSize: 17 }
            LedgerIconButton { symbol: "edit"; fill: LedgerStyle.surface; accessibleLabel: qsTr("Categories"); onClicked: header.app.page = 4 }
            LedgerIconButton { objectName: "addTransaction"; symbol: "plus"; accessibleLabel: qsTr("Add transaction"); enabled: header.app.workspaceAvailable; onClicked: header.app.openEditor("transactions",{}) }
        }
    }
    Popup {
        id: month
        objectName: "monthPopup"
        parent: Overlay.overlay
        width: Math.min(360, header.app.width - 28)
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 20
        background: Rectangle { color: LedgerStyle.paper; radius: 24; border.color: LedgerStyle.border }
        contentItem: ColumnLayout {
            spacing: 16
            LedgerLabel { text: qsTr("Month and currency"); font.pixelSize: 19; font.weight: Font.ExtraBold; Layout.fillWidth: true }
            RowLayout {
                Layout.fillWidth: true
                LedgerIconButton { symbol: "chevron-left"; fill: LedgerStyle.surface; accessibleLabel: qsTr("Previous month"); onClicked: backend.month = header.app.monthKey(-1) }
                LedgerAmount { text: { const language = translator.language; return new Date(backend.month + "-15").toLocaleDateString(Qt.locale(language),"MMM yyyy"); } Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 15 }
                LedgerIconButton { symbol: "chevron-right"; fill: LedgerStyle.surface; accessibleLabel: qsTr("Next month"); onClicked: backend.month = header.app.monthKey(1) }
            }
            LedgerLabel { text: qsTr("Reporting currency"); font.pixelSize: 12; color: LedgerStyle.muted }
            LedgerCombo {
                objectName: "reportingCurrency"
                Layout.fillWidth: true
                font.family: LedgerStyle.mono
                model: header.app.currencies
                currentIndex: Math.max(0, model.indexOf(backend.currency))
                accessibleLabel: qsTr("Reporting currency")
                onActivated: { backend.currency = currentText; month.close(); }
            }
            LedgerButton { text: qsTr("Done"); fill: LedgerStyle.ink; Layout.fillWidth: true; onClicked: month.close() }
        }
    }
}
