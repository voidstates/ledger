import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: header
    required property LedgerPalette colors
    required property string title
    property string subtitle: ""
    property string headingName: ""
    property alias actions: buttons.data
    spacing: 8
    ColumnLayout {
        Layout.minimumWidth: 0
        Layout.fillWidth: true
        spacing: 4
        Label {
            objectName: header.headingName
            Layout.fillWidth: true
            text: header.title
            textFormat: Text.PlainText
            color: header.colors.ink
            font.family: header.colors.family
            font.pixelSize: 24
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Label {
            Layout.fillWidth: true
            visible: !!text
            text: header.subtitle
            textFormat: Text.PlainText
            color: header.colors.muted
            font.family: header.colors.family
            font.pixelSize: 12
            elide: Text.ElideRight
        }
    }
    RowLayout { id: buttons; spacing: 8 }
}
