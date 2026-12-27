import QtQuick
import QtQuick.Layouts

LedgerCard {
    id: empty
    property string title: qsTr("A fresh start.")
    property string detail: ""
    property string action: ""
    property string pose: "waving"
    signal triggered
    implicitHeight: emptyBody.implicitHeight + 44
    ColumnLayout {
        id: emptyBody
        anchors.fill: parent
        anchors.margins: 22
        spacing: 10
        LedgerMascot {
            pose: empty.pose
            Layout.preferredWidth: 100
            Layout.preferredHeight: 90
            Layout.alignment: Qt.AlignHCenter
        }
        LedgerLabel {
            text: empty.title
            font.pixelSize: 21
            font.weight: Font.ExtraBold
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        LedgerLabel {
            text: empty.detail
            color: LedgerStyle.muted
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: 12
        }
        LedgerButton {
            text: empty.action
            visible: text !== ""
            Layout.alignment: Qt.AlignHCenter
            fill: LedgerStyle.yellow
            onClicked: empty.triggered()
        }
    }
}
