import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: bar
    required property LedgerPalette colors
    required property int page
    required property bool canAdd
    signal navigate(int page)
    signal addRequested()
    signal menuRequested()
    implicitHeight: 76

    component Symbol: Canvas {
        id: icon
        required property string name
        required property color ink
        implicitWidth: 21
        implicitHeight: 21
        onInkChanged: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            c.scale(width / 24, height / 24)
            c.strokeStyle = ink
            c.lineWidth = 1.8
            c.beginPath()
            if (name === "home") {
                c.moveTo(4, 11); c.lineTo(12, 4); c.lineTo(20, 11)
                c.lineTo(20, 20); c.lineTo(4, 20); c.closePath()
            } else if (name === "plan") {
                c.rect(4, 6, 16, 14)
                c.moveTo(4, 10); c.lineTo(20, 10)
                c.moveTo(8, 3); c.lineTo(8, 8); c.moveTo(16, 3); c.lineTo(16, 8)
            } else if (name === "add") {
                c.lineWidth = 2.4
                c.moveTo(4, 12); c.lineTo(20, 12); c.moveTo(12, 4); c.lineTo(12, 20)
            } else if (name === "reports") {
                c.moveTo(5, 20); c.lineTo(5, 13); c.moveTo(12, 20); c.lineTo(12, 4)
                c.moveTo(19, 20); c.lineTo(19, 9)
            } else {
                for (let y = 7; y <= 17; y += 5) {
                    c.moveTo(4, y); c.lineTo(20, y)
                }
            }
            c.stroke()
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 9
        color: bar.colors.panel
        border.color: bar.colors.edge
        border.width: 2
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 7
        anchors.rightMargin: 7
        anchors.bottomMargin: 7
        spacing: 2
        Repeater {
            model: [
                { icon: "home", title: qsTr("Home"), page: 0 },
                { icon: "plan", title: qsTr("Plan"), page: 1 },
                { icon: "add", title: qsTr("Add transaction"), page: -1 },
                { icon: "reports", title: qsTr("Reports"), page: 9 },
                { icon: "more", title: qsTr("More"), page: -2 }
            ]
            delegate: Button {
                id: tab
                required property var modelData
                readonly property bool add: modelData.page === -1
                readonly property bool selected: modelData.page === bar.page || (modelData.page === -2 && ![0,1,9].includes(bar.page))
                readonly property color foreground: add ? bar.colors.accent : selected ? bar.colors.accentText : bar.colors.muted
                objectName: add ? "mobileAddTransaction" : modelData.page === -2 ? "openPhoneNavigation" : "mobileNav_" + modelData.icon
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                Layout.maximumWidth: add ? 56 : Infinity
                Layout.preferredHeight: add ? 54 : 52
                Layout.alignment: add ? Qt.AlignTop : Qt.AlignBottom
                padding: 0
                enabled: !add || bar.canAdd
                Accessible.name: modelData.page === -2 ? qsTr("Open navigation") : modelData.title
                onClicked: {
                    if (add) bar.addRequested()
                    else if (modelData.page === -2) bar.menuRequested()
                    else bar.navigate(modelData.page)
                }
                background: Rectangle {
                    color: tab.add ? bar.colors.panel : tab.selected ? bar.colors.accent : tab.down ? bar.colors.hover : "transparent"
                    border.color: tab.activeFocus || tab.add ? bar.colors.accent : "transparent"
                    border.width: 2
                }
                contentItem: Item {
                    Column {
                        anchors.centerIn: parent
                        spacing: 4
                        Symbol {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: tab.modelData.icon
                            ink: tab.enabled ? tab.foreground : bar.colors.muted
                            width: tab.add ? 23 : 19
                            height: width
                        }
                        Label {
                            visible: !tab.add
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: tab.modelData.title
                            font.family: bar.colors.family
                            font.pixelSize: 11
                            color: tab.foreground
                        }
                    }
                }
            }
        }
    }
}
