import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

LedgerFrame {
    id: card
    required property var group
    property bool selectRows: false
    readonly property bool narrow: width < 470
    property var menuActions: null
    property real firstWeight: 2.4
    readonly property bool hasRowActions: (group.rows || []).length > 0
        && (!!menuActions || group.rows.some(row => (row.actions || []).length > 0))
    property var selected: ({})
    signal operated(var operation)
    signal toggled(string key, bool enabled)

    implicitHeight: body.implicitHeight + 32
    Layout.topMargin: 7
    legend: group.title || ""

    function tone(text: string): color {
        switch (text) {
        case "Overdue":
        case "Overspent": return colors.negative
        case "Paid":
        case "Finalized":
        case "On track": return colors.positive
        case "Draft":
        case "Pending":
        case "Partially paid": return colors.caution
        default: return colors.ink
        }
    }

    function numericColumn(index: int): bool {
        const first = (group.rows || [])[0]
        return !!first && /^[A-Z]{3} /.test(first.cells[index] || "")
    }

    function dateColumn(index: int): bool {
        const first = (group.rows || [])[0]
        return !!first && /^[0-9]{4}-[0-9]{2}-[0-9]{2}/.test(first.cells[index] || "")
    }

    function columnWeight(index: int): real {
        if (index === 0)
            return width < 790 && (group.columns || []).length > 5 ? Math.min(firstWeight, 1.65) : firstWeight
        if (numericColumn(index))
            return 1.45
        return dateColumn(index) ? 1.15 : 1
    }

    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: 13
        anchors.topMargin: 19
        spacing: 4

        ColumnLayout {
            visible: !!card.group.note || (card.group.ops || []).length > 0
            Layout.fillWidth: true
            Label {
                Layout.fillWidth: true
                visible: !!card.group.note
                text: card.group.note || ""
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
                color: card.colors.muted
                font.family: card.colors.family
            }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: card.group.ops || []
                    delegate: LedgerButton {
                        required property var modelData
                        colors: card.colors
                        objectName: "groupAction_" + modelData.name
                        text: modelData.label
                        implicitHeight: card.narrow ? 44 : 34
                        onClicked: card.operated(modelData)
                    }
                }
            }
        }

        Label {
            Layout.fillWidth: true
            visible: !card.group.rows || card.group.rows.length === 0
            text: qsTr("No records to show.")
            color: card.colors.muted
            font.family: card.colors.family
            bottomPadding: 10
        }

        RowLayout {
            Layout.fillWidth: true
            visible: !card.narrow && !!card.group.rows && card.group.rows.length > 0
            spacing: 9
            Item { visible: card.selectRows; Layout.preferredWidth: 26 }
            Repeater {
                model: card.group.columns || []
                delegate: Label {
                    required property int index
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: card.columnWeight(index)
                    Layout.minimumWidth: 0
                    text: modelData
                    color: card.colors.muted
                    font.family: card.colors.family
                    horizontalAlignment: card.numericColumn(index) ? Text.AlignRight : Text.AlignLeft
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

        Rectangle {
            visible: (card.group.rows || []).length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: card.colors.edge
        }

        Repeater {
            model: card.group.rows || []
            delegate: ColumnLayout {
                id: record
                required property var modelData
                readonly property var actions: card.menuActions ? card.menuActions(modelData) : modelData.actions || []
                Layout.fillWidth: true
                spacing: 1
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
                            Layout.fillWidth: true
                            visible: !card.narrow || index === 0
                            Layout.preferredWidth: card.columnWeight(index)
                            Layout.minimumWidth: 0
                            implicitHeight: index === 0 && modelData.includes("\n") ? 45 : 35
                            Label {
                                anchors.fill: parent
                                text: slot.modelData
                                textFormat: Text.PlainText
                                verticalAlignment: Text.AlignVCenter
                                color: card.tone(slot.modelData)
                                font.family: card.colors.family
                                horizontalAlignment: card.numericColumn(slot.index) ? Text.AlignRight : Text.AlignLeft
                                font.pixelSize: slot.index === 0 ? 14 : 13
                                fontSizeMode: card.numericColumn(slot.index) || card.dateColumn(slot.index) ? Text.HorizontalFit : Text.FixedSize
                                minimumPixelSize: 10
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
                        objectName: "rowOptions_" + record.modelData.id
                        visible: card.hasRowActions
                        enabled: record.actions.length > 0
                        opacity: enabled ? 1 : 0
                        Layout.preferredWidth: card.narrow ? 44 : 38
                        Layout.preferredHeight: card.narrow ? 44 : implicitHeight
                        text: "⋯"
                        font.pixelSize: 19
                        Accessible.name: qsTr("Actions for %1").arg(record.modelData.cells[0].split("\n")[0])
                        Material.roundedScale: theme.radius
                        onClicked: rowMenu.open()
                        Menu {
                            id: rowMenu
                            objectName: "rowMenu_" + record.modelData.id
                            x: menuButton.mirrored ? 0 : menuButton.width - width
                            y: menuButton.height
                            implicitWidth: 216
                            margins: 4
                            padding: 4
                            background: LedgerFrame { colors: card.colors }
                            Instantiator {
                                model: record.actions
                                delegate: MenuItem {
                                    required property var modelData
                                    objectName: "menuAction_" + modelData.name
                                    text: modelData.label
                                    enabled: !modelData.disabledReason
                                    Accessible.description: modelData.disabledReason || ""
                                    implicitHeight: 32
                                    font.family: card.colors.family
                                    onTriggered: card.operated(modelData)
                                }
                                onObjectAdded: (index, object) => rowMenu.insertItem(index, object)
                                onObjectRemoved: (index, object) => rowMenu.removeItem(object)
                            }
                        }
                    }
                }
                GridLayout {
                    visible: card.narrow
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 10
                    rowSpacing: 4
                    Repeater {
                        model: card.narrow ? record.modelData.cells.slice(1) : []
                        delegate: ColumnLayout {
                            required property int index
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.minimumWidth: 0
                            spacing: 1
                            Label {
                                Layout.fillWidth: true
                                text: card.group.columns[parent.index + 1] || ""
                                color: card.colors.muted
                                font.family: card.colors.family
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                            }
                            Label {
                                Layout.fillWidth: true
                                text: parent.modelData
                                textFormat: Text.PlainText
                                color: card.tone(text)
                                font.family: card.colors.family
                                font.pixelSize: 13
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                }
                ProgressBar {
                    id: progress
                    visible: record.modelData.progress !== undefined
                    Layout.fillWidth: true
                    Layout.leftMargin: card.selectRows ? 36 : 0
                    Layout.rightMargin: card.hasRowActions ? 44 : 0
                    value: record.modelData.progress || 0
                    from: 0
                    to: 1
                    background: Rectangle { implicitHeight: 3; color: card.colors.edge }
                    contentItem: Item {
                        implicitHeight: 3
                        Rectangle {
                            x: progress.mirrored ? parent.width - width : 0
                            width: parent.width * progress.position
                            height: parent.height
                            color: record.modelData.cells[record.modelData.cells.length - 1] === "Overspent" ? card.colors.negative : card.colors.accent
                        }
                    }
                    Accessible.name: qsTr("Progress for %1").arg(record.modelData.cells[0].split("\n")[0])
                }
            }
        }
    }
}
