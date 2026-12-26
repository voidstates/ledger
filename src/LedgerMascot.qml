import QtQuick

Item {
    id: mascot
    scale: LedgerStyle.motionEnabled && hover.hovered ? 1.035 : 1
    rotation: LedgerStyle.motionEnabled && hover.hovered ? -3 : 0
    Behavior on scale { NumberAnimation { duration: LedgerStyle.motionNormal; easing.type: Easing.OutCubic } }
    Behavior on rotation { NumberAnimation { duration: LedgerStyle.motionNormal; easing.type: Easing.OutCubic } }
    HoverHandler { id: hover; enabled: LedgerStyle.motionEnabled }

    property string pose: "coin"
    implicitWidth: 220
    implicitHeight: 198
    Image {
        anchors.fill: parent
        source: "qrc:/art/penguin-" + parent.pose + ".svg"
        sourceSize.width: 480
        sourceSize.height: 432
        fillMode: Image.PreserveAspectFit
    }
    Accessible.ignored: true
}
