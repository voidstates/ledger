pragma Singleton
import QtQuick

QtObject {
    property bool motionEnabled: true
    property bool compactLayout: false
    readonly property int motionFast: motionEnabled ? 120 : 0
    readonly property int motionNormal: motionEnabled ? 180 : 0
    readonly property color paper: "#FFFFFF"
    readonly property color surface: "#F4F4F5"
    readonly property color card: surface
    readonly property color ink: "#09090B"
    readonly property color muted: "#52525B"
    readonly property color secondaryOnDark: "#D4D4D8"
    readonly property color neon: "#00E013"
    readonly property color border: "#E4E4E7"
    readonly property real cardRadius: 24
    readonly property real fieldRadius: 16
    readonly property real desktopGap: 16
    readonly property real mobileGap: 12
    readonly property FontLoader bundledFont: FontLoader { source: "qrc:/fonts/PlusJakartaSans.ttf" }
    readonly property FontLoader monoFont: FontLoader { source: "qrc:/fonts/JetBrainsMono.ttf" }
    readonly property FontLoader symbolFont: FontLoader { source: "qrc:/fonts/MaterialSymbolsOutlined.ttf" }
    readonly property string family: bundledFont.name
    readonly property string mono: monoFont.name
    readonly property string symbols: symbolFont.name
    readonly property bool loading: bundledFont.status === FontLoader.Loading || monoFont.status === FontLoader.Loading || symbolFont.status === FontLoader.Loading
    readonly property bool failed: bundledFont.status === FontLoader.Error || monoFont.status === FontLoader.Error || symbolFont.status === FontLoader.Error
}
