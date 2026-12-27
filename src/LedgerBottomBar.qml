import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: dock
    objectName: "mobileDock"
    required property var app
    readonly property int selectedPage: [5, 6].includes(app.page) ? 6 : [7, 8].includes(app.page) ? 7 : app.page
    color: LedgerStyle.ink
    radius: height / 2
    implicitWidth: 348
    implicitHeight: 56
    clip: true
    Flickable {
        id: scroll
        anchors.fill: parent
        contentHeight: height
        contentWidth: Math.max(width, 332)
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick
        RowLayout {
            x: 6
            y: 6
            width: scroll.contentWidth - 12
            height: 44
            spacing: 2
            Repeater {
                model: [
                    {
                        page: 0,
                        label: qsTr("Home"),
                        icon: "home"
                    },
                    {
                        page: 2,
                        label: qsTr("Monthly plan"),
                        icon: "calendar"
                    },
                    {
                        page: 1,
                        label: qsTr("Activity"),
                        icon: "activity"
                    },
                    {
                        page: 3,
                        label: qsTr("Accounts"),
                        icon: "wallet"
                    },
                    {
                        page: 7,
                        label: qsTr("Bills and debt"),
                        icon: "receipt"
                    },
                    {
                        page: 6,
                        label: qsTr("Goals"),
                        icon: "savings"
                    },
                    {
                        page: 9,
                        label: qsTr("Reports"),
                        icon: "chart"
                    }
                ]
                delegate: AbstractButton {
                    id: tab
                    required property var modelData
                    objectName: "mobileNav" + modelData.page
                    readonly property bool selected: dock.selectedPage === modelData.page
                    Layout.fillWidth: true
                    Layout.minimumWidth: 44
                    implicitWidth: 44
                    Layout.fillHeight: true
                    focusPolicy: Qt.StrongFocus
                    Accessible.name: modelData.label
                    Accessible.role: Accessible.PageTab
                    Accessible.checked: selected
                    onClicked: dock.app.page = modelData.page
                    onSelectedChanged: if (selected)
                        Qt.callLater(function () {
                            if (tab)
                                scroll.contentX = Math.max(0, Math.min(scroll.contentWidth - scroll.width, tab.x + tab.width + 6 - scroll.width));
                        })
                    background: Rectangle {
                        radius: height / 2
                        color: tab.selected ? LedgerStyle.neon : "transparent"
                        border.width: tab.visualFocus ? 2 : 0
                        border.color: LedgerStyle.neon
                        Behavior on color {
                            ColorAnimation {
                                duration: LedgerStyle.motionFast
                            }
                        }
                    }
                    contentItem: DesktopIcon {
                        name: tab.modelData.icon
                        badge: false
                        ink: tab.selected ? LedgerStyle.ink : LedgerStyle.secondaryOnDark
                        scale: 0.54
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: modelData.label
                }
            }
        }
    }
}
