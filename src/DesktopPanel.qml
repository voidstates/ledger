import QtQuick
import QtQuick.Layouts

LedgerCard {
    id: panel
    Layout.alignment: Qt.AlignTop
    property real padding: 24
    property real spacing: 16
    default property alias contents: body.data
    implicitHeight: body.implicitHeight + padding * 2
    ColumnLayout {
        id: body
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: panel.padding
        }
        spacing: panel.spacing
    }
}
