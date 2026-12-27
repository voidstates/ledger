import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: bar
    required property var app
    color: LedgerStyle.paper
    property real bottomInset: 0
    implicitHeight: 80 + bottomInset
    Rectangle {
        width: parent.width
        height: 1
        color: LedgerStyle.border
    }
    RowLayout {
        anchors.fill: parent
        anchors.margins: 5
        anchors.bottomMargin: 5 + bar.bottomInset
        spacing: 1
        Repeater {
            model: [
                {
                    page: 0,
                    label: qsTr("Home"),
                    icon: "home"
                },
                {
                    page: 2,
                    label: qsTr("Plan"),
                    icon: "calendar"
                },
                {
                    page: -1,
                    label: qsTr("Add"),
                    icon: "plus"
                },
                {
                    page: 1,
                    label: qsTr("Activity"),
                    icon: "activity"
                },
                {
                    page: 5,
                    label: qsTr("Budgets"),
                    icon: "jar"
                }
            ]
            delegate: AbstractButton {
                id: tab
                required property var modelData
                objectName: "mobileNav" + modelData.page
                focusPolicy: Qt.StrongFocus
                readonly property bool selected: bar.app.page === modelData.page || (modelData.page === 1 && bar.app.page === 3) || (modelData.page === 5 && [6, 7, 8].includes(bar.app.page))
                Layout.fillWidth: true
                Layout.fillHeight: true
                Accessible.name: modelData.label
                Accessible.role: Accessible.PageTab
                Accessible.checked: selected
                onClicked: modelData.page === -1 ? bar.app.openEditor("transactions", {}) : bar.app.page = modelData.page
                background: Rectangle {
                    Behavior on color { ColorAnimation { duration: LedgerStyle.motionFast } }
                    radius: 16
                    color: tab.selected ? LedgerStyle.butter : "transparent"
                    border.width: tab.visualFocus ? 2 : 0
                    border.color: LedgerStyle.violet
                }
                contentItem: ColumnLayout {
                    spacing: 3
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: tab.modelData.page === -1 ? 46 : 32
                        implicitHeight: tab.modelData.page === -1 ? 46 : 32
                        radius: height / 2
                        color: tab.modelData.page === -1 ? LedgerStyle.orange : "transparent"
                        LedgerIcon {
                            anchors.centerIn: parent
                            width: 28
                            height: 28
                            name: tab.modelData.icon
                        active: tab.selected
                        }
                    }
                    LedgerLabel {
                        Layout.alignment: Qt.AlignHCenter
                        text: tab.modelData.label
                        font.pixelSize: 10
                        font.weight: tab.selected ? Font.ExtraBold : Font.DemiBold
                    }
                }
            }
        }
    }
}
