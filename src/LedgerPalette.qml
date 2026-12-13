import QtQuick

QtObject {
    required property var desktopTheme
    property string appearance: "system"
    readonly property bool light: appearance === "system" ? desktopTheme.light : appearance === "light"
    readonly property bool matchesDesktop: light && desktopTheme.light
    readonly property color canvas: matchesDesktop
                                    ? Qt.tint("#f4f6ff", Qt.alpha(desktopTheme.background, 0.20))
                                    : light ? "#f4f6ff" : "#0b1813"
    readonly property color ink: matchesDesktop
                                 ? desktopTheme.foreground
                                 : light ? "#292e46" : "#e8f3ee"
    readonly property color edge: light ? Qt.tint(canvas, Qt.alpha(ink, 0.33)) : "#24433a"
    readonly property color muted: light ? Qt.tint(canvas, Qt.alpha(ink, 0.74)) : "#93b0a4"
    readonly property color panel: light ? Qt.tint(canvas, Qt.alpha(ink, 0.05)) : "#12241d"
    readonly property color accent: light ? "#345cb0" : "#5ee3a1"
    readonly property color accentText: light ? "white" : canvas
    readonly property color positive: light ? "#386923" : "#5ee3a1"
    readonly property color caution: light ? "#8c581d" : "#f0b75e"
    readonly property color negative: light ? "#ab304e" : "#ff837c"
    readonly property color hover: Qt.tint(canvas, Qt.alpha(accent, 0.12))
    readonly property color down: Qt.tint(canvas, Qt.alpha(accent, 0.23))
    property string family: "monospace"

    function amountTone(tone: string): color {
        switch (tone) {
        case "negative": return negative
        case "positive": return positive
        case "warning": return caution
        default: return ink
        }
    }
}
