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
    implicitHeight: 250
    color: LedgerStyle.neon
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 28
        spacing: 15
        RowLayout {
            Layout.fillWidth: true
            LedgerLabel {
                text: hero.label
                font.pixelSize: 14
                font.weight: Font.Bold
                Layout.fillWidth: true
            }
            LedgerBadge {
                visible: hero.badge !== ""
                text: hero.badge
                tint: LedgerStyle.paper
            }
        }
        Item {
            Layout.fillHeight: true
        }
        LedgerAmount {
            objectName: hero.amountObjectName
            text: hero.value
            font.pixelSize: 36
            font.weight: Font.Bold
            fontSizeMode: Text.Fit
            minimumPixelSize: 17
            Layout.fillWidth: true
        }
        LedgerLabel {
            text: hero.subtitle
            font.pixelSize: 13
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            Layout.fillWidth: true
        }
        Item {
            Layout.fillHeight: true
        }
        ColumnLayout {
            id: extra
            Layout.fillWidth: true
            spacing: 12
        }
    }
}
