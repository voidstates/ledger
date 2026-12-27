import QtQuick

Rectangle {
    id: card
    property bool appeared: false
    opacity: appeared || !LedgerStyle.motionEnabled ? 1 : 0
    scale: appeared || !LedgerStyle.motionEnabled ? 1 : 0.985
    Component.onCompleted: Qt.callLater(function() { if (card) card.appeared = true; })
    Behavior on opacity { NumberAnimation { duration: LedgerStyle.motionNormal; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: LedgerStyle.motionNormal; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: LedgerStyle.motionFast } }

    color: LedgerStyle.paper
    radius: LedgerStyle.cardRadius
    implicitHeight: 180
    border.width: 1
    border.color: LedgerStyle.border
}
