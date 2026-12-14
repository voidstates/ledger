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
    implicitHeight: 60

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
                c.lineTo(20, 20); c.lineTo(15, 20); c.lineTo(15, 14)
                c.lineTo(9, 14); c.lineTo(9, 20); c.lineTo(4, 20); c.closePath()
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

    RowLayout {
        anchors.fill: parent
        spacing: 10

        Rectangle {
            Layout.fillHeight: true
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            radius: height / 2
            color: bar.colors.panel
            border.color: bar.colors.edge
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 5
                spacing: 1
                Repeater {
                    model: [
                        { icon: "home", title: qsTr("Home"), page: 0 },
                        { icon: "plan", title: qsTr("Plan"), page: 1 },
                        { icon: "reports", title: qsTr("Reports"), page: 9 },
                        { icon: "more", title: qsTr("More"), page: -2 }
                    ]
                    delegate: Button {
                        id: tab
                        required property var modelData
                        readonly property bool selected: modelData.page === bar.page
                            || (modelData.page === -2 && ![0, 1, 9].includes(bar.page))
                        readonly property color foreground: selected ? bar.colors.ink : bar.colors.muted
                        objectName: modelData.page === -2 ? "openPhoneNavigation" : "mobileNav_" + modelData.icon
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: selected ? 88 : 54
                        padding: 0
                        topInset: 0
                        bottomInset: 0
                        leftInset: 0
                        rightInset: 0
                        Accessible.name: modelData.page === -2 ? qsTr("Open navigation") : modelData.title
                        onClicked: {
                            if (modelData.page === -2)
                                bar.menuRequested()
                            else
                                bar.navigate(modelData.page)
                        }
                        background: Rectangle {
                            radius: height / 2
                            color: tab.selected ? bar.colors.edge : tab.down ? bar.colors.hover : "transparent"
                            border.color: tab.activeFocus ? bar.colors.accent : "transparent"
                        }
                        contentItem: Item {
                            Row {
                                anchors.centerIn: parent
                                spacing: 7
                                Symbol {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: tab.modelData.icon
                                    ink: tab.foreground
                                    width: 22
                                    height: 22
                                }
                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: tab.selected
                                    width: Math.min(implicitWidth, Math.max(0, tab.width - 42))
                                    text: tab.modelData.title
                                    font.family: bar.colors.family
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    color: tab.foreground
                                }
                            }
                        }
                    }
                }
            }
        }

        Button {
            id: add
            objectName: "mobileAddTransaction"
            Layout.preferredWidth: bar.width < 340 ? 53 : 60
            Layout.preferredHeight: Layout.preferredWidth
            padding: 0
            topInset: 0
            bottomInset: 0
            leftInset: 0
            rightInset: 0
            enabled: bar.canAdd
            Accessible.name: qsTr("Add transaction")
            onClicked: bar.addRequested()
            background: Rectangle {
                radius: width / 2
                color: !add.enabled ? bar.colors.edge : add.down ? bar.colors.down : bar.colors.accent
                border.color: add.activeFocus ? bar.colors.ink : "transparent"
                border.width: 2
            }
            contentItem: Item {
                Symbol {
                    anchors.centerIn: parent
                    name: "add"
                    ink: bar.colors.accentText
                    width: 23
                    height: width
                }
            }
        }
    }
}
