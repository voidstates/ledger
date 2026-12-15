import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: bar
    required property LedgerPalette colors
    required property int page
    signal navigate(int page)
    signal menuRequested()
    implicitHeight: 64
    radius: height / 2
    color: colors.panel
    border.color: colors.edge
    border.width: 2

    RowLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 0
        Repeater {
            model: [
                { key: "home", glyph: "home", title: qsTr("Home"), page: 0 },
                { key: "plan", glyph: "calendar", title: qsTr("Plan"), page: 1 },
                { key: "categories", glyph: "grid", title: qsTr("Categories"), page: 10 },
                { key: "reports", glyph: "chart", title: qsTr("Reports"), page: 9 },
                { key: "transactions", glyph: "transactions", title: qsTr("Transactions"), page: 2 },
                { key: "more", glyph: "menu", title: qsTr("Open navigation"), page: -1 }
            ]
            delegate: Button {
                id: tab
                required property var modelData
                readonly property bool selected: modelData.page === bar.page
                    || (modelData.page === -1 && ![0, 1, 2, 9, 10].includes(bar.page))
                objectName: modelData.page === -1 ? "openPhoneNavigation" : "mobileNav_" + modelData.key
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                padding: 0
                topInset: 0
                bottomInset: 0
                leftInset: 0
                rightInset: 0
                Accessible.name: modelData.title
                ToolTip.visible: hovered
                ToolTip.text: modelData.page === -1 ? qsTr("Menu") : modelData.title
                onClicked: {
                    if (modelData.page === -1)
                        bar.menuRequested()
                    else
                        bar.navigate(modelData.page)
                }
                background: Item {
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 4, parent.height)
                        height: width
                        radius: width / 2
                        color: tab.selected ? bar.colors.accent : tab.down ? bar.colors.hover : "transparent"
                        border.color: tab.activeFocus ? bar.colors.accent : "transparent"
                    }
                }
                contentItem: Item {
                    LedgerGlyph {
                        anchors.centerIn: parent
                        symbol: tab.modelData.glyph
                        ink: tab.selected ? bar.colors.accentText : bar.colors.muted
                        width: 23
                        height: 23
                    }
                }
            }
        }
    }
}
