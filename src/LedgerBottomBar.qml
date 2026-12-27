import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: dock
    objectName: "mobileDock"
    required property var app
    color: LedgerStyle.ink
    radius: height / 2
    implicitHeight: 56
    implicitWidth: 296
    RowLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: 5
        Repeater {
            model: [
                {page: 0, label: qsTr("Home"), icon: "home"},
                {page: 2, label: qsTr("Plan"), icon: "calendar"},
                {page: 1, label: qsTr("Activity"), icon: "activity"},
                {page: 3, label: qsTr("Accounts"), icon: "wallet"},
                {page: 5, label: qsTr("Budgets"), icon: "jar"}
            ]
            delegate: AbstractButton {
                id: tab
                required property var modelData
                objectName: "mobileNav" + modelData.page
                readonly property bool selected: dock.app.page === modelData.page || (modelData.page === 5 && [6,7,8].includes(dock.app.page))
                Layout.minimumWidth: 44
                Layout.preferredWidth: 44
                Layout.fillWidth: true
                Layout.fillHeight: true
                focusPolicy: Qt.StrongFocus
                Accessible.name: modelData.label
                Accessible.role: Accessible.PageTab
                Accessible.checked: selected
                onClicked: dock.app.page = modelData.page
                background: Rectangle {
                    radius: height / 2
                    color: tab.selected ? LedgerStyle.neon : "transparent"
                    border.width: tab.visualFocus ? 2 : 0
                    border.color: LedgerStyle.neon
                    Behavior on color { ColorAnimation { duration: LedgerStyle.motionFast } }
                }
                contentItem: LedgerIcon {
                    name: tab.modelData.icon
                    badge: false
                    ink: tab.selected ? LedgerStyle.ink : LedgerStyle.secondaryOnDark
                    scale: 0.56
                }
                ToolTip.visible: hovered
                ToolTip.text: modelData.label
            }
        }
    }
}
