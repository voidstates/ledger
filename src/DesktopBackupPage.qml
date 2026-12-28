import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
    id: settings
    required property var app
    readonly property bool categoriesOnly: app.page === 4
    property int categoryFilter: 0
    readonly property var categories: backend.data.categories.filter(c => (!app.search || (c.name + " " + (c.tags || "")).toLowerCase().includes(app.search.toLowerCase())) && (!categoryFilter || !c.kind || c.kind === "both" || c.kind === (categoryFilter === 1 ? "expense" : "income")))
    spacing: 24
    Flow {
        Layout.fillWidth: true
        spacing: 8
        LedgerButton {
            text: qsTr("Settings")
            fill: !settings.categoriesOnly ? LedgerStyle.ink : LedgerStyle.surface
            onClicked: settings.app.page = 10
        }
        LedgerButton {
            text: qsTr("Categories")
            fill: settings.categoriesOnly ? LedgerStyle.ink : LedgerStyle.surface
            onClicked: settings.app.page = 4
        }
    }
    GridLayout {
        visible: !settings.categoriesOnly
        Layout.fillWidth: true
        columns: settings.width > 850 ? 2 : 1
        columnSpacing: 16
        rowSpacing: 16
        DesktopPanel {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 5
            color: LedgerStyle.ink
            padding: 28
            RowLayout {
                Layout.fillWidth: true
                LedgerBadge {
                    text: qsTr("Personal workspace")
                    tint: LedgerStyle.neon
                }
                Item {
                    Layout.fillWidth: true
                }
                DesktopIcon {
                    name: "lock"
                    badge: false
                    ink: LedgerStyle.neon
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                }
            }
            LedgerLabel {
                text: qsTr("Offline & private")
                color: LedgerStyle.paper
                font.pixelSize: 25
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
            }
            LedgerLabel {
                text: qsTr("Entries, goals, and categories stay on your devices. Local device sync is optional; no cloud account is used.")
                color: LedgerStyle.secondaryOnDark
                font.pixelSize: 12
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 82
                radius: 16
                color: "#18181B"
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    ColumnLayout {
                        Layout.fillWidth: true
                        LedgerLabel {
                            text: qsTr("Local backup")
                            color: LedgerStyle.paper
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                        LedgerLabel {
                            text: qsTr("Unencrypted JSON file")
                            color: LedgerStyle.secondaryOnDark
                            font.pixelSize: 10
                        }
                    }
                    LedgerButton {
                        text: qsTr("Back up")
                        fill: LedgerStyle.neon
                        enabled: settings.app.workspaceAvailable
                        onClicked: settings.app.openFile("backup")
                    }
                }
            }
        }
        DesktopPanel {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 7
            LedgerLabel {
                text: qsTr("Preferences")
                font.pixelSize: 18
                font.weight: Font.ExtraBold
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 12
                rowSpacing: 12
                DesktopPanel {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    padding: 14
                    color: LedgerStyle.surface
                    radius: 16
                    border.width: 0
                    spacing: 8
                    LedgerLabel {
                        text: qsTr("Reporting currency")
                        color: LedgerStyle.muted
                        font.pixelSize: 11
                        Layout.fillWidth: true
                    }
                    LedgerCombo {
                        Layout.fillWidth: true
                        model: settings.app.currencies
                        currentIndex: Math.max(0, model.indexOf(backend.currency))
                        accessibleLabel: qsTr("Primary currency")
                        onActivated: backend.currency = currentText
                    }
                }
                DesktopPanel {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    padding: 14
                    color: LedgerStyle.surface
                    radius: 16
                    border.width: 0
                    spacing: 8
                    LedgerLabel {
                        text: qsTr("Currencies")
                        color: LedgerStyle.muted
                        font.pixelSize: 11
                        Layout.fillWidth: true
                    }
                    LedgerLabel {
                        text: [...new Set(backend.data.accounts.map(a => a.currency))].join(" · ") || backend.currency
                        font.pixelSize: 14
                        font.weight: Font.Bold
                        Layout.fillWidth: true
                    }
                    LedgerLabel {
                        text: qsTr("No automatic conversion")
                        font.pixelSize: 10
                        color: LedgerStyle.muted
                        Layout.fillWidth: true
                    }
                }
                DesktopPanel {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    padding: 14
                    color: LedgerStyle.surface
                    radius: 16
                    border.width: 0
                    spacing: 8
                    LedgerLabel {
                        text: qsTr("Hide balances")
                        font.pixelSize: 11
                    }
                    Switch {
                        checked: settings.app.hideBalances
                        text: qsTr("Privacy mask")
                        font.family: LedgerStyle.family
                        onToggled: settings.app.hideBalances = checked
                        Layout.fillWidth: true
                        implicitHeight: 44
                    }
                }
                DesktopPanel {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    padding: 14
                    color: LedgerStyle.surface
                    radius: 16
                    border.width: 0
                    spacing: 8
                    LedgerLabel {
                        text: qsTr("Animations")
                        font.pixelSize: 11
                    }
                    Switch {
                        objectName: "reducedMotion"
                        checked: backend.reducedMotion
                        text: qsTr("Reduce motion")
                        font.family: LedgerStyle.family
                        onToggled: backend.reducedMotion = checked
                        Layout.fillWidth: true
                        implicitHeight: 44
                    }
                }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: !settings.categoriesOnly && settings.width > 850 ? 2 : 1
        columnSpacing: 16
        rowSpacing: 16
        DesktopPanel {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 7
            RowLayout {
                Layout.fillWidth: true
                LedgerLabel {
                    text: qsTr("Categories")
                    font.pixelSize: 18
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                }
                LedgerBadge {
                    text: qsTr("%1 active").arg(settings.app.count(settings.categories.length))
                }
                LedgerButton {
                    text: qsTr("Add category")
                    fill: LedgerStyle.neon
                    font.pixelSize: 11
                    onClicked: settings.app.openEditor("categories", {})
                }
            }
            LedgerField {
                Layout.fillWidth: true
                placeholderText: qsTr("Search categories…")
                text: settings.app.search
                onTextEdited: settings.app.search = text
                Accessible.name: qsTr("Search categories")
            }
            DesktopSegment {
                options: [qsTr("All"), qsTr("Expenses"), qsTr("Income")]
                currentIndex: settings.categoryFilter
                onSelected: function (index) {
                    settings.categoryFilter = index;
                }
            }
            GridLayout {
                Layout.fillWidth: true
                columns: parent.width > 560 ? 2 : 1
                columnSpacing: 12
                rowSpacing: 12
                Repeater {
                    model: settings.categories
                    delegate: DesktopCategoryTile {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        app: settings.app
                        record: modelData
                    }
                }
            }
            LedgerLabel {
                visible: !settings.categories.length
                text: qsTr("Create income, expense, or shared categories. Choose icons, colors, subcategories, and tags in one form.")
                font.pixelSize: 12
                color: LedgerStyle.muted
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
        DesktopPanel {
            visible: !settings.categoriesOnly
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 5
            LedgerLabel {
                text: qsTr("Security & data")
                font.pixelSize: 18
                font.weight: Font.ExtraBold
            }
            LedgerLabel {
                text: qsTr("Your data stays local. Workspace and backup files are not encrypted by Ledger. Use your device's disk encryption for protection at rest.")
                font.pixelSize: 12
                color: LedgerStyle.muted
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                LedgerButton {
                    text: qsTr("Restore backup")
                    onClicked: settings.app.openFile("restore")
                }
                LedgerButton {
                    text: qsTr("Import CSV")
                    onClicked: settings.app.openFile("import")
                }
                LedgerButton {
                    text: qsTr("Export CSV")
                    onClicked: settings.app.openFile("export")
                }
            }
            LedgerLabel {
                text: qsTr("Restore validates a backup and saves a recovery copy before replacing the current workspace.")
                font.pixelSize: 10
                color: LedgerStyle.muted
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            LedgerLabel {
                text: qsTr("Storage: %1").arg(backend.location)
                font.pixelSize: 10
                color: LedgerStyle.muted
                Layout.fillWidth: true
                wrapMode: Text.WrapAnywhere
                elide: Text.ElideNone
            }
        }
    }
    DesktopPanel {
        visible: !settings.categoriesOnly
        Layout.fillWidth: true
        LedgerLabel {
            text: qsTr("Workspaces")
            font.pixelSize: 18
            font.weight: Font.ExtraBold
        }
        RowLayout {
            Layout.fillWidth: true
            LedgerCombo {
                objectName: "workspacePicker"
                Layout.fillWidth: true
                model: backend.workspaces
                currentIndex: Math.max(0, model.indexOf(backend.workspace))
                onActivated: backend.selectWorkspace(currentText)
                accessibleLabel: qsTr("Current workspace")
            }
            LedgerButton {
                text: qsTr("New workspace")
                fill: LedgerStyle.ink
                onClicked: settings.app.newWorkspace()
            }
        }
    }
    LedgerSyncPanel {
        visible: !settings.categoriesOnly
        Layout.fillWidth: true
    }
}
