import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ItemDelegate {
    id: row
    required property LedgerPalette colors
    required property string title
    required property string subtitle
    required property string amount
    property string qualifier: ""
    property string glyph: "tag"
    property color tone: colors.accent
    property bool filled: false
    padding: 0
    implicitHeight: 46
    Accessible.name: [title, subtitle, amount, qualifier].filter(value => !!value).join(", ")
    background: Rectangle { color: row.down || row.activeFocus ? row.colors.hover : "transparent" }
    component Caption: Label {
        color: row.colors.ink
        font.family: row.colors.family
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    contentItem: RowLayout {
        spacing: 9
        Rectangle {
            Layout.preferredWidth: 31
            Layout.preferredHeight: 31
            radius: row.filled ? 1 : 8
            color: row.filled ? row.tone : row.colors.panel
            LedgerGlyph {
                anchors.centerIn: parent
                symbol: row.glyph
                ink: row.filled ? row.colors.accentText : row.tone
                width: 17
                height: width
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 2
            Caption { Layout.fillWidth: true; text: row.title; font.pixelSize: 13 }
            Caption { Layout.fillWidth: true; visible: !!text; text: row.subtitle; font.pixelSize: 11; color: row.colors.muted }
        }
        ColumnLayout {
            Layout.maximumWidth: row.width * 0.47
            spacing: 2
            Caption { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; text: row.amount; font.pixelSize: 13 }
            Caption { Layout.fillWidth: true; visible: !!text; horizontalAlignment: Text.AlignRight; text: row.qualifier; font.pixelSize: 10; color: row.colors.muted }
        }
    }
}
