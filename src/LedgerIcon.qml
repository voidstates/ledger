import QtQuick
import QtQuick.Layouts

Item {
    property string name: "wallet"
    readonly property var knownNames: ["accounts", "activity", "arrow", "backup", "basket", "budget", "calendar", "chart", "check", "chevron-left", "chevron-right", "close", "coffee", "coin", "download", "education", "eye", "eye-off", "folder", "gift", "health", "hero", "home", "jar", "loan", "lock", "more", "other", "penguin", "penguin-calendar", "penguin-chart", "penguin-coin", "penguin-jar", "penguin-magnifier", "penguin-padlock", "penguin-waving", "plan", "plus", "reports", "salary", "savings", "search", "settings", "shopping", "star", "subscription", "transfer", "transport", "travel", "upload", "wallet", "warning"]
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
