import QtQuick

Rectangle {
    property real value: 0
    property color tint: LedgerStyle.neon
    implicitHeight: 10
    radius: height / 2
    color: LedgerStyle.border
    Rectangle {
        width: parent.width * Math.max(0, Math.min(1, parent.value))
        Behavior on width { NumberAnimation { duration: LedgerStyle.motionNormal; easing.type: Easing.OutCubic } }
        height: parent.height
        radius: height / 2
        color: parent.tint
    }
    Accessible.role: Accessible.ProgressBar
    Accessible.description: Math.round(value * 100) + "%"
}
