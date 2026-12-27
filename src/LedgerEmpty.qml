import QtQuick
import QtQuick.Layouts

LedgerCard {
    id: empty
    property string title: qsTr("A fresh start.")
    property string detail: ""
    property string action: ""
    property string icon: "wallet"
    signal triggered
    implicitHeight: emptyBody.implicitHeight + 44
    ColumnLayout {
        id: emptyBody
        anchors.fill: parent
        anchors.margins: 22
        spacing: 12
        LedgerIcon { name: empty.icon; Layout.preferredWidth: 48; Layout.preferredHeight: 48; Layout.alignment: Qt.AlignHCenter }
        LedgerLabel { text: empty.title; font.pixelSize: 19; font.weight: Font.ExtraBold; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; elide: Text.ElideNone }
        LedgerLabel { text: empty.detail; color: LedgerStyle.muted; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; elide: Text.ElideNone; font.pixelSize: 12 }
        LedgerButton { text: empty.action; visible: text !== ""; Layout.alignment: Qt.AlignHCenter; fill: LedgerStyle.ink; onClicked: empty.triggered() }
    }
}
