import QtQuick
import QtQuick.Layouts

Item {
    id: sticker
    property bool active: false
    property real wobble: 0
    scale: LedgerStyle.motionEnabled && hover.hovered ? 1.12 : active ? 1.04 : 1
    rotation: LedgerStyle.motionEnabled ? (hover.hovered ? -6 : wobble) : 0
    Behavior on scale { NumberAnimation { duration: LedgerStyle.motionFast; easing.type: Easing.OutCubic } }
    Behavior on rotation { NumberAnimation { duration: LedgerStyle.motionFast; easing.type: Easing.OutCubic } }
    HoverHandler { id: hover; enabled: LedgerStyle.motionEnabled }
    onActiveChanged: if (active && LedgerStyle.motionEnabled) nudge.restart()
    SequentialAnimation {
        id: nudge
        NumberAnimation { target: sticker; property: "wobble"; to: -9; duration: 80 }
        NumberAnimation { target: sticker; property: "wobble"; to: 6; duration: 90 }
        NumberAnimation { target: sticker; property: "wobble"; to: 0; duration: 90 }
    }
    property string name: "wallet"
    readonly property var knownNames: ["accounts", "activity", "arrow", "backup", "basket", "budget", "calendar", "chart", "check", "chevron-left", "chevron-right", "close", "coffee", "coin", "download", "education", "eye", "eye-off", "folder", "gift", "health", "hero", "home", "jar", "loan", "lock", "more", "other", "penguin", "penguin-calendar", "penguin-chart", "penguin-coin", "penguin-jar", "penguin-magnifier", "penguin-padlock", "penguin-waving", "plan", "plus", "reports", "salary", "savings", "search", "settings", "shopping", "star", "subscription", "transfer", "transport", "travel", "upload", "wallet", "warning", "spotify", "claude", "money", "gym", "pool", "store", "grocery", "freelance", "investment"]
    implicitWidth: 40
    implicitHeight: 40
    Layout.preferredWidth: 40
    Layout.preferredHeight: 40
    Image {
        anchors.fill: parent
        source: "qrc:/art/" + (parent.knownNames.includes(parent.name) ? parent.name : "other") + ".svg"
        sourceSize.width: 64
        sourceSize.height: 64
        fillMode: Image.PreserveAspectFit
    }
    Accessible.ignored: true
}
