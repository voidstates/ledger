import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

AbstractButton {
    id: row
    property string symbol: "settings"
    property string heading: ""
    property string detail: ""
    property string badge: ""
    property bool switchMode: false
    property bool actionable: true
    property bool darkIcon: false
    implicitHeight: 76
    checkable: switchMode
    enabled: actionable
    focusPolicy: actionable ? Qt.StrongFocus : Qt.NoFocus
    Accessible.name: heading
    Accessible.description: detail
    Accessible.role: switchMode ? Accessible.CheckBox : actionable ? Accessible.Button : Accessible.StaticText
    Accessible.checked: checked
    background: Rectangle {
        color: "transparent"
        radius: 16
        border.width: row.visualFocus ? 2 : 0
        border.color: LedgerStyle.ink
    }
    contentItem: RowLayout {
        spacing: 12
        DesktopIcon {
            name: row.symbol
            fill: row.darkIcon ? LedgerStyle.ink : LedgerStyle.surface
            ink: row.darkIcon ? LedgerStyle.paper : LedgerStyle.ink
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 4
            LedgerLabel {
                text: row.heading
                font.pixelSize: 13
                font.weight: Font.Bold
                Layout.fillWidth: true
            }
            LedgerLabel {
                visible: row.detail !== ""
                text: row.detail
                font.pixelSize: 11
                color: LedgerStyle.muted
                Layout.fillWidth: true
            }
        }
        LedgerBadge {
            visible: !row.switchMode && row.badge !== ""
            text: row.badge
        }
        Rectangle {
            visible: row.switchMode
            Layout.preferredWidth: 44
            Layout.preferredHeight: 24
            radius: 12
            color: row.checked ? LedgerStyle.neon : LedgerStyle.surface
            border.width: row.checked ? 0 : 1
            border.color: LedgerStyle.border
            Rectangle {
                width: 18
                height: 18
                radius: 9
                y: 3
                x: row.checked ? 23 : 3
                color: LedgerStyle.ink
                Behavior on x {
                    NumberAnimation {
                        duration: LedgerStyle.motionFast
                    }
                }
            }
        }
        DesktopIcon {
            visible: !row.switchMode && row.badge === "" && row.actionable
            name: "chevron-right"
            badge: false
            ink: LedgerStyle.muted
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
        }
    }
}
