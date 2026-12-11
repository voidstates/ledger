import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Rectangle {
    id: card
    required property var group
    required property color surface
    required property color line
    required property color muted
    property bool selectRows: false
    property real firstWeight: 2.4
    readonly property bool hasRowActions: (group.rows || []).some(row => (row.actions || []).length > 0)
    property var selected: ({})
    signal operated(var operation)
    signal toggled(string key, bool enabled)
    signal amountEdited(string key, string value)

    implicitHeight: body.implicitHeight + 26
    color: surface
    radius: theme.radius
    border.color: line

    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: 13
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Label {
                    Layout.fillWidth: true
                    text: card.group.title || ""
                    textFormat: Text.PlainText
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    color: theme.foreground
                }
                Label {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: card.group.note || ""
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                    color: card.muted
                }
            }
            Repeater {
                model: card.group.ops || []
                delegate: Button {
                    required property var modelData
                    text: modelData.label
                    Material.roundedScale: theme.radius
                    onClicked: card.operated(modelData)
                }
            }
        }

        Label {
            Layout.fillWidth: true
            visible: !card.group.rows || card.group.rows.length === 0
            text: qsTr("No records to show.")
            color: card.muted
            bottomPadding: 10
        }

        RowLayout {
            Layout.fillWidth: true
            visible: !!card.group.rows && card.group.rows.length > 0
            spacing: 9
            Item { visible: card.selectRows; Layout.preferredWidth: 26 }
            Repeater {
                model: card.group.columns || []
                delegate: Label {
                    required property int index
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: index === 0 ? card.firstWeight : 1
                    Layout.minimumWidth: 0
                    text: modelData
                    color: card.muted
                    font.weight: Font.DemiBold
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    Accessible.name: modelData
                    ToolTip.visible: hover.hovered && truncated
                    ToolTip.text: modelData
                    HoverHandler { id: hover }
                }
            }
            Item { visible: card.hasRowActions; Layout.preferredWidth: 38 }
        }

        Repeater {
            model: card.group.rows || []
            delegate: ColumnLayout {
                id: record
                required property var modelData
                Layout.fillWidth: true
                spacing: 1
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: card.line }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 9
                    CheckBox {
                        visible: card.selectRows
                        Layout.preferredWidth: 26
                        leftPadding: 0
                        rightPadding: 0
                        checked: !!card.selected[record.modelData.id]
                        Accessible.name: qsTr("Select %1").arg(record.modelData.cells[0])
                        onToggled: card.toggled(record.modelData.id, checked)
                    }
                    Repeater {
                        model: record.modelData.cells
                        delegate: Item {
                            id: slot
                            required property int index
                            required property string modelData
                            readonly property bool editable: slot.index === 2 && !!record.modelData.inline
                            Layout.fillWidth: true
                            Layout.preferredWidth: index === 0 ? card.firstWeight : 1
                            Layout.minimumWidth: 0
                            implicitHeight: slot.editable ? 44 : index === 0 && modelData.includes("\n") ? 45 : 35
                            TextField {
                                id: inlineAmount
                                visible: slot.editable
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: record.modelData.inline || ""
                                inputMethodHints: Qt.ImhFormattedNumbersOnly
                                Accessible.name: qsTr("Expected amount for %1").arg(record.modelData.cells[0].split("\n")[0])
                                Material.roundedScale: theme.radius
                                onEditingFinished: {
                                    if (text !== record.modelData.inline)
                                        card.amountEdited(record.modelData.id, text)
                                }
                            }
                            Label {
                                visible: !slot.editable
                                anchors.fill: parent
                                text: slot.modelData
                                textFormat: Text.PlainText
                                verticalAlignment: Text.AlignVCenter
                                color: ["Overdue","Overspent"].includes(slot.modelData) ? theme.colors.red || theme.foreground
                                       : ["Paid","Finalized","On track"].includes(slot.modelData) ? theme.colors.green || theme.foreground
                                       : ["Pending","Partially paid"].includes(slot.modelData) ? theme.colors.yellow || theme.foreground
                                       : theme.foreground
                                font.pixelSize: slot.index === 0 ? 14 : 13
                                font.weight: slot.index === 0 ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                                wrapMode: Text.WordWrap
                                maximumLineCount: slot.index === 0 ? 2 : 1
                                ToolTip.visible: cellHover.hovered && truncated
                                ToolTip.text: slot.modelData
                                HoverHandler { id: cellHover }
                            }
                        }
                    }
                    ToolButton {
                        id: menuButton
                        visible: card.hasRowActions
                        enabled: !!record.modelData.actions && record.modelData.actions.length > 0
                        opacity: enabled ? 1 : 0
                        Layout.preferredWidth: 38
                        text: "⋯"
                        font.pixelSize: 19
                        Accessible.name: qsTr("Actions for %1").arg(record.modelData.cells[0].split("\n")[0])
                        Material.roundedScale: theme.radius
                        onClicked: rowMenu.open()
                        Menu {
                            id: rowMenu
                            y: menuButton.height
                            Instantiator {
                                model: record.modelData.actions || []
                                delegate: MenuItem {
                                    required property var modelData
                                    text: modelData.label
                                    onTriggered: card.operated(modelData)
                                }
                                onObjectAdded: (index, object) => rowMenu.insertItem(index, object)
                                onObjectRemoved: (index, object) => rowMenu.removeItem(object)
                            }
                        }
                    }
                }
                ProgressBar {
                    visible: record.modelData.progress !== undefined
                    Layout.fillWidth: true
                    Layout.leftMargin: card.selectRows ? 36 : 0
                    Layout.rightMargin: card.hasRowActions ? 44 : 0
                    value: record.modelData.progress || 0
                    from: 0
                    to: 1
                    Accessible.name: qsTr("Progress for %1").arg(record.modelData.cells[0].split("\n")[0])
                }
            }
        }
    }
}
