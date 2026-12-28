import QtQuick
import QtQuick.Layouts

Rectangle {
    id: segment
    property var options: []
    property int currentIndex: 0
    property color activeFill: LedgerStyle.ink
    signal selected(int index)
    implicitWidth: items.implicitWidth + 8
    implicitHeight: 52
    radius: 26
    color: LedgerStyle.surface
    RowLayout {
        id: items
        anchors.fill: parent
        anchors.margins: 4
        spacing: 2
        Repeater {
            model: segment.options
            delegate: LedgerButton {
                required property string modelData
                required property int index
                text: modelData
                objectName: segment.objectName + "Option" + index
                Layout.fillWidth: true
                implicitHeight: 44
                font.pixelSize: 12
                fill: index === segment.currentIndex ? segment.activeFill : "transparent"
                ink: index === segment.currentIndex ? (segment.activeFill === LedgerStyle.neon ? LedgerStyle.ink : LedgerStyle.paper) : LedgerStyle.muted
                Accessible.role: Accessible.PageTab
                Accessible.checked: index === segment.currentIndex
                onClicked: segment.selected(index)
            }
        }
    }
}
