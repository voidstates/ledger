import QtQuick

Item {
    id: ring
    property real value: 0
    property color foreground: LedgerStyle.paper
    property color track: "#27272A"
    implicitWidth: 94
    implicitHeight: 94
    onValueChanged: drawing.requestPaint()
    onTrackChanged: drawing.requestPaint()
    Canvas {
        id: drawing
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const thickness = Math.max(5, width * 0.08);
            const radius = (Math.min(width, height) - thickness) / 2 - 1;
            c.lineWidth = thickness;
            c.lineCap = "round";
            c.beginPath();
            c.strokeStyle = ring.track;
            c.arc(width / 2, height / 2, radius, 0, Math.PI * 2);
            c.stroke();
            if (ring.value > 0) {
                c.beginPath();
                c.strokeStyle = LedgerStyle.neon;
                c.arc(width / 2, height / 2, radius, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.min(1, Math.max(0, ring.value)));
                c.stroke();
            }
        }
    }
    LedgerAmount {
        anchors.centerIn: parent
        text: Math.round(Math.max(0, ring.value) * 100).toLocaleString(Qt.locale(translator.language), "f", 0) + "%"
        color: ring.foreground
        font.pixelSize: ring.width < 80 ? 14 : 18
    }
    Accessible.role: Accessible.ProgressBar
    Accessible.name: qsTr("%1% funded").arg(Math.round(Math.max(0, value) * 100))
}
