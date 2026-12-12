import QtQuick

QtObject {
    required property var desktopTheme
    property string appearance: "system"
    readonly property bool light: appearance === "system" ? desktopTheme.light : appearance === "light"
    readonly property bool matchesDesktop: light === desktopTheme.light
    readonly property color canvas: matchesDesktop
                                    ? Qt.tint(light ? "#f4f6ff" : "#191b26", Qt.alpha(desktopTheme.background, 0.20))
                                    : light ? "#f4f6ff" : "#191b26"
    readonly property color ink: matchesDesktop
                                 ? (light ? desktopTheme.foreground : Qt.tint("#c5cff8", Qt.alpha(desktopTheme.foreground, 0.28)))
                                 : light ? "#292e46" : "#c5cff8"
    readonly property color edge: light ? Qt.tint(canvas, Qt.alpha(ink, 0.33)) : "#424a69"
    readonly property color muted: Qt.tint(canvas, Qt.alpha(ink, 0.74))
    readonly property color accent: light ? "#345cb0" : "#83a9ff"
    readonly property color accentText: light ? "white" : canvas
    readonly property color positive: light ? "#386923" : "#a0d174"
    readonly property color caution: light ? "#8c581d" : "#e6b36b"
    readonly property color negative: light ? "#ab304e" : "#ff7793"
    readonly property color hover: Qt.tint(canvas, Qt.alpha(accent, 0.12))
    readonly property color down: Qt.tint(canvas, Qt.alpha(accent, 0.23))
    readonly property string family: "monospace"

    function amountTone(tone: string): color {
        switch (tone) {
        case "negative": return negative
        case "positive": return positive
        case "warning": return caution
        default: return ink
        }
    }
}
