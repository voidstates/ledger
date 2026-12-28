import QtQuick

Rectangle {
    id: card
    // Keep data cards steady when delegates are rebuilt or pages change.
    // Individual hover/selection and progress feedback remain animated.
    readonly property bool appeared: true
    Behavior on color {
        ColorAnimation {
            duration: LedgerStyle.motionFast
        }
    }

    color: LedgerStyle.paper
    radius: LedgerStyle.cardRadius
    implicitHeight: 180
    border.width: 1
    border.color: LedgerStyle.border
}
