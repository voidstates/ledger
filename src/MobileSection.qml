import QtQuick
import QtQuick.Layouts

LedgerFrame {
    id: section
    default property alias contents: body.data
    implicitHeight: body.implicitHeight + 35
    Layout.topMargin: legend ? 7 : 0
    ColumnLayout {
        id: body
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 15
        anchors.topMargin: section.legend ? 20 : 15
        spacing: 10
    }
}
