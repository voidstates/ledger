import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: header
    required property var app
    color: LedgerStyle.paper
    implicitHeight: app.mobile ? (app.tinyWindow ? 116 : 128) + app.systemTopInset : 90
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
                text: header.app.pages[header.app.page] || "Ledger"
                Layout.fillWidth: true
                font.pixelSize: 26
                font.weight: Font.ExtraBold
                font.letterSpacing: -0.8
                fontSizeMode: Text.Fit
                minimumPixelSize: 18
            }
            Item { visible: header.app.mobile; Layout.fillWidth: true }
            LedgerField {
                id: search
                objectName: "headerSearch"
                visible: !header.app.mobile && header.app.width > 1120
                Layout.preferredWidth: 218
                implicitHeight: 44
                Layout.minimumHeight: 44
                font.pixelSize: 12
                placeholderText: qsTr("Search transactions…")
                text: header.app.search
                Accessible.name: qsTr("Search transactions")
                onTextEdited: {
                    const term = text;
                    if (![1,3,4,5,6,7,8].includes(header.app.page)) header.app.page = 1;
                    header.app.search = term;
                }
            }
            LedgerButton {
                objectName: "monthPicker"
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
                visible: !header.app.mobile
                text: qsTr("+ Add transaction")
                fill: LedgerStyle.ink
                enabled: header.app.workspaceAvailable
                Accessible.name: qsTr("Add transaction")
                onClicked: header.app.openEditor("transactions",{})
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
