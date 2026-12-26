import QtQuick

Item {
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
