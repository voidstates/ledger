import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

ComboBox {
    id: control
    Layout.minimumHeight: 46
    Layout.minimumWidth: 44
    implicitHeight: 52
    implicitWidth: 180
    focusPolicy: Qt.StrongFocus
    leftPadding: mirrored ? 36 : 15
    rightPadding: mirrored ? 15 : 36
    font.family: LedgerStyle.family
    font.pixelSize: 14
    font.weight: Font.Medium
    readonly property var hostWindow: control.Window.window
    property string iconRole: ""
    readonly property string selectedIcon: iconRole && currentIndex >= 0 && model[currentIndex] ? (model[currentIndex][iconRole] || "other") : ""
    property string accessibleLabel: ""
    Accessible.name: accessibleLabel || displayText
    background: Rectangle {
        radius: LedgerStyle.fieldRadius
        color: LedgerStyle.surface
        border.width: control.visualFocus ? 2.5 : 1
        border.color: control.visualFocus ? LedgerStyle.ink : LedgerStyle.border
    }
    indicator: Canvas {
        width: 12
        height: 8
        x: control.mirrored ? 15 : control.width - width - 16
        y: (control.height - height) / 2
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            ctx.beginPath();
            ctx.moveTo(1, 1);
            ctx.lineTo(6, 6);
            ctx.lineTo(11, 1);
            ctx.lineWidth = 2;
            ctx.strokeStyle = LedgerStyle.ink;
            ctx.stroke();
        }
    }
    contentItem: RowLayout {
        spacing: 8
        LedgerIcon {
            visible: control.iconRole !== ""
            name: control.selectedIcon
            Layout.preferredWidth: 30
            Layout.preferredHeight: 30
        }
        LedgerLabel {
            text: control.displayText
            font: control.font
            color: control.enabled ? LedgerStyle.ink : LedgerStyle.muted
            verticalAlignment: Text.AlignVCenter
            Layout.fillWidth: true
        }
    }
    delegate: ItemDelegate {
        id: option
        required property var modelData
        required property int index
        width: control.width
        height: 46
        text: control.textRole ? modelData[control.textRole] : modelData
        font: control.font
        highlighted: control.highlightedIndex === index
        contentItem: RowLayout {
            spacing: 8
            LedgerIcon {
                visible: control.iconRole !== ""
                name: control.iconRole ? (option.modelData[control.iconRole] || "other") : "other"
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
            }
            LedgerLabel {
                objectName: control.objectName + "OptionText" + option.index
                text: option.text
                font: option.font
                verticalAlignment: Text.AlignVCenter
                leftPadding: 8
                rightPadding: 8
                Layout.fillWidth: true
            }
        }
        background: Rectangle {
            color: option.highlighted ? LedgerStyle.surface : LedgerStyle.paper
            radius: 10
        }
    }
    popup: Popup {
        objectName: "popup-" + control.objectName
        y: control.height + 5
        topMargin: 8 + (control.hostWindow ? (control.hostWindow.systemTopInset || 0) : 0)
        bottomMargin: 8 + (control.hostWindow ? (control.hostWindow.systemBottomInset || 0) : 0)
        width: control.width
        padding: 6
        implicitHeight: Math.min(contentItem.implicitHeight + 12, 280)
        background: Rectangle {
            radius: 16
            color: LedgerStyle.paper
            border.color: LedgerStyle.border
            border.width: 1.5
        }
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            ScrollIndicator.vertical: ScrollIndicator {}
        }
    }
}
