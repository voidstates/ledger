pragma Singleton
import QtQuick

QtObject {
    property bool motionEnabled: true
    property bool compactLayout: false
    readonly property int motionFast: motionEnabled ? 140 : 0
    readonly property int motionNormal: motionEnabled ? 220 : 0
    readonly property color paper: "#FFFFFF"
    readonly property color card: "#F2F3F7"
    readonly property color ink: "#16161A"
    readonly property color muted: "#60616D"
    readonly property color orange: "#FF6B2C"
    readonly property color yellow: "#FFC93C"
    readonly property color sky: "#3EA2F0"
    readonly property color blue: "#BFE1FB"
    readonly property color mint: "#DDF5E9"
    readonly property color green: "#2DBE7E"
    readonly property color pink: "#FFDCE6"
    readonly property color butter: "#FFEBB0"
    readonly property color red: "#D92D55"
    readonly property color violet: "#8B6FE8"
    readonly property color indigo: "#343859"
    readonly property color border: "#E0E1E8"
    readonly property real cardRadius: 24
    readonly property real fieldRadius: 16
    readonly property real desktopGap: 16
    readonly property real mobileGap: 10
    readonly property FontLoader bundledFont: FontLoader {
        source: "qrc:/fonts/Figtree-Variable.ttf"
    }
    readonly property string family: bundledFont.name
}
