import QtQuick
import QtQuick.Layouts

Rectangle {
    id: tile
    required property var app
    required property var record
    implicitHeight: 76
    radius: 16
    color: LedgerStyle.surface
    RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10
        DesktopIconButton {
            symbol: tile.record.icon || "basket"
            accessibleLabel: qsTr("Edit %1").arg(tile.record.name)
            onClicked: tile.app.openEditor("categories", tile.record)
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 4
            LedgerLabel {
                text: tile.record.name
                font.pixelSize: 13
                font.weight: Font.Bold
                Layout.fillWidth: true
            }
            LedgerLabel {
                text: tile.record.parent ? tile.app.labelFor("categories", tile.record.parent) : tile.record.kind === "income" ? qsTr("Income") : tile.record.kind === "expense" ? qsTr("Expenses") : qsTr("Shared")
                font.pixelSize: 10
                color: LedgerStyle.muted
                Layout.fillWidth: true
            }
        }
        DesktopIconButton {
            symbol: "close"
            fill: LedgerStyle.paper
            ink: LedgerStyle.ink
            accessibleLabel: qsTr("Delete %1").arg(tile.record.name)
            onClicked: tile.app.askDelete("categories", tile.record.id)
        }
    }
}
