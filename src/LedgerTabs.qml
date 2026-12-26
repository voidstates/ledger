import QtQuick

Flickable {
    id: strip
    required property var app
    property var items: []
    implicitHeight: 46
    contentHeight: 46
    contentWidth: row.width
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.HorizontalFlick
    Row {
        id: row
        spacing: 8
        Repeater {
            model: strip.items
            delegate: LedgerButton {
                id: tab
                required property var modelData
                text: modelData.label
                fill: strip.app.page === modelData.page ? LedgerStyle.yellow : LedgerStyle.card
                onClicked: {
                    strip.app.page = modelData.page;
                    strip.app.search = "";
                }
                onActiveFocusChanged: if (activeFocus)
                    strip.contentX = Math.max(0, Math.min(strip.contentWidth - strip.width, x + width - strip.width))
                Accessible.role: Accessible.PageTab
                Accessible.checked: strip.app.page === modelData.page
            }
        }
    }
}
