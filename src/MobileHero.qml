import QtQuick
import QtQuick.Layouts

LedgerCard {
    id: hero
    property string label: ""
    property string value: ""
    property string subtitle: ""
    property string badge: ""
    property string amountObjectName: ""
    default property alias actions: extra.data
    color: LedgerStyle.neon
    implicitHeight: body.implicitHeight + 40
    ColumnLayout {
        id: body
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: 20
        }
        spacing: 16
        RowLayout {
            Layout.fillWidth: true
            LedgerLabel {
                text: hero.label
                font.pixelSize: 12
                font.weight: Font.Bold
                Layout.fillWidth: true
            }
            LedgerBadge {
                visible: hero.badge !== ""
                text: hero.badge
                tint: LedgerStyle.paper
            }
        }
        LedgerAmount {
            objectName: hero.amountObjectName
            text: hero.value
            font.pixelSize: 30
            font.weight: Font.Bold
            Layout.fillWidth: true
            fontSizeMode: Text.Fit
            minimumPixelSize: 18
        }
        LedgerLabel {
            visible: hero.subtitle !== ""
            text: hero.subtitle
            font.pixelSize: 12
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        ColumnLayout {
            id: extra
            Layout.fillWidth: true
            spacing: 10
        }
    }
}
