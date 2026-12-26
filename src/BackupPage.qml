import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ColumnLayout {
    id: backup
    required property var app
    readonly property bool categories: app.page === 4
    property string categoryType: "all"
    readonly property bool compactControls: app.tinyWindow && width >= 500
    readonly property var records: app.visibleRecords().filter(r => categoryType === "all" || !r.kind || r.kind === "both" || r.kind === categoryType)
    spacing: app.mobile ? 10 : 16
    LedgerTabs {
        app: backup.app
        Layout.fillWidth: true
        items: [
            {
                page: 4,
                label: qsTr("Categories")
            },
            {
                page: 10,
                label: qsTr("Backup & workspaces")
            }
        ]
    }
    LedgerCard {
        visible: !backup.app.tinyWindow
        Layout.fillWidth: true
        implicitHeight: backup.app.shortWindow ? (backup.app.mobile ? 140 : 120) : (backup.app.mobile ? 190 : 180)
        color: backup.categories ? LedgerStyle.blue : LedgerStyle.butter
        LedgerMascot {
            pose: backup.categories ? "waving" : "padlock"
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: backup.app.shortWindow ? 120 : (backup.app.mobile ? 135 : 190)
            height: backup.app.shortWindow ? 115 : (backup.app.mobile ? 130 : 175)
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: backup.app.shortWindow ? 18 : 24
            spacing: 10
            LedgerLabel {
                visible: !backup.app.shortWindow
                text: backup.categories ? qsTr("ORGANIZED YOUR WAY") : qsTr("YOUR DATA. YOUR RULES.")
                font.pixelSize: 9
                font.weight: Font.ExtraBold
                font.letterSpacing: 1.2
            }
            LedgerLabel {
                text: backup.categories ? qsTr("A place for\nevery little thing.") : qsTr("Safe here.\nYours everywhere.")
                font.pixelSize: backup.app.shortWindow ? 24 : (backup.app.mobile ? 26 : 30)
                font.weight: Font.ExtraBold
                Layout.maximumWidth: parent.width * 0.65
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Item {
                Layout.fillHeight: true
            }
        }
    }
    RowLayout {
        visible: backup.categories && !backup.compactControls
        Layout.fillWidth: true
        LedgerLabel {
            text: qsTr("Categories & subcategories")
            font.pixelSize: 21
            font.weight: Font.ExtraBold
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        LedgerBadge {
            visible: !backup.app.mobile
            text: qsTr("Records: %1").arg(backup.app.count(backup.records.length))
            tint: LedgerStyle.mint
        }
        LedgerButton {
            text: qsTr("Add category")
            fill: LedgerStyle.yellow
            onClicked: backup.app.openEditor("categories", {})
        }
    }
    RowLayout {
        visible: backup.categories
        Layout.fillWidth: true
        spacing: 8
        LedgerField {
            Layout.fillWidth: true
            placeholderText: qsTr("Search names or tags…")
            text: backup.app.search
            onTextEdited: backup.app.search = text
            Accessible.name: qsTr("Search categories")
        }
        LedgerCombo {
            visible: backup.app.tinyWindow
            Layout.preferredWidth: 156
            model: [qsTr("All categories"), qsTr("Income"), qsTr("Expenses")]
            currentIndex: ["all", "income", "expense"].indexOf(backup.categoryType)
            onActivated: function(index) { backup.categoryType = ["all", "income", "expense"][index]; }
            accessibleLabel: qsTr("Category type")
        }
        LedgerButton {
            visible: backup.compactControls
            text: qsTr("Add category")
            fill: LedgerStyle.yellow
            onClicked: backup.app.openEditor("categories", {})
        }
    }
    Flow {
        visible: backup.categories && !backup.app.tinyWindow
        Layout.fillWidth: true
        spacing: 8
        LedgerButton { text: qsTr("All categories"); fill: backup.categoryType === "all" ? LedgerStyle.yellow : LedgerStyle.card; onClicked: backup.categoryType = "all" }
        LedgerButton { text: qsTr("Income"); fill: backup.categoryType === "income" ? LedgerStyle.yellow : LedgerStyle.card; onClicked: backup.categoryType = "income" }
        LedgerButton { text: qsTr("Expenses"); fill: backup.categoryType === "expense" ? LedgerStyle.yellow : LedgerStyle.card; onClicked: backup.categoryType = "expense" }
    }
    Repeater {
        model: backup.categories ? backup.records : []
        delegate: LedgerRecord {
            required property var modelData
            Layout.fillWidth: true
            app: backup.app
            table: "categories"
            record: modelData
        }
    }
    LedgerEmpty {
        visible: backup.categories && backup.records.length === 0
        Layout.fillWidth: true
        pose: "waving"
        title: qsTr("Make it yours.")
        detail: qsTr("Choose an icon, color, and parent category. Add tags to keep things easy to find.")
        action: qsTr("Add category")
        onTriggered: backup.app.openEditor("categories", {})
    }
    LedgerCard {
        visible: !backup.categories
        Layout.fillWidth: true
        implicitHeight: workspaces.implicitHeight + 44
        ColumnLayout {
            id: workspaces
            anchors.fill: parent
            anchors.margins: 22
            spacing: 14
            RowLayout {
                Layout.fillWidth: true
                LedgerIcon {
                    name: "folder"
                }
                LedgerLabel {
                    text: qsTr("A space for every part of life")
                    font.pixelSize: 20
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
            LedgerLabel {
                text: qsTr("Keep personal, family, and business finances separate.")
                color: LedgerStyle.muted
                font.pixelSize: 12
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            LedgerLabel {
                text: qsTr("Current workspace")
                font.pixelSize: 12
                font.weight: Font.Bold
            }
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
                fill: LedgerStyle.yellow
                onClicked: backup.app.newWorkspace()
            }
        }
    }
    LedgerCard {
        visible: !backup.categories
        Layout.fillWidth: true
        implicitHeight: localFiles.implicitHeight + 44
        ColumnLayout {
            id: localFiles
            anchors.fill: parent
            anchors.margins: 22
            spacing: 14
            RowLayout {
                Layout.fillWidth: true
                LedgerIcon {
                    name: "lock"
                }
                LedgerLabel {
                    text: qsTr("Your backup, your peace of mind")
                    font.pixelSize: 20
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
            LedgerLabel {
                text: qsTr("Save a complete local backup, restore a workspace, or move transactions with CSV.")
                color: LedgerStyle.muted
                font.pixelSize: 12
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                LedgerButton {
                    text: qsTr("Back up")
                    enabled: backup.app.workspaceAvailable
                    fill: LedgerStyle.yellow
                    onClicked: backup.app.openFile("backup")
                }
                LedgerButton {
                    text: qsTr("Restore")
                    enabled: backup.app.workspaceAvailable
                    onClicked: backup.app.openFile("restore")
                }
                LedgerButton {
                    text: qsTr("Export CSV")
                    enabled: backup.app.workspaceAvailable
                    onClicked: backup.app.openFile("export")
                }
                LedgerButton {
                    text: qsTr("Import CSV")
                    enabled: backup.app.workspaceAvailable
                    onClicked: backup.app.openFile("import")
                }
            }
            LedgerLabel {
                text: qsTr("Storage: %1").arg(backend.location)
                color: LedgerStyle.muted
                font.pixelSize: 11
                Layout.fillWidth: true
                wrapMode: Text.WrapAnywhere
                elide: Text.ElideNone
            }
            LedgerLabel {
                text: qsTr("Local backups are plain, unencrypted files. Restore creates a recovery copy before replacing data.")
                font.pixelSize: 11
                color: LedgerStyle.muted
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }
    LedgerCard {
        visible: !backup.categories
        Layout.fillWidth: true
        implicitHeight: 90
        RowLayout {
            anchors.fill: parent
            anchors.margins: 18
            LedgerIcon { name: "settings" }
            Switch {
                objectName: "reducedMotion"
                text: qsTr("Reduce motion")
                checked: backend.reducedMotion
                onToggled: backend.reducedMotion = checked
                font.family: LedgerStyle.family
                Layout.fillWidth: true
                implicitHeight: 48
            }
        }
    }
    LedgerCard {
        visible: !backup.categories
        Layout.fillWidth: true
        implicitHeight: cloud.implicitHeight + 44
        color: LedgerStyle.mint
        ColumnLayout {
            id: cloud
            anchors.fill: parent
            anchors.margins: 22
            spacing: 14
            RowLayout {
                Layout.fillWidth: true
                LedgerIcon {
                    name: "lock"
                }
                LedgerLabel {
                    text: qsTr("Google Drive sync")
                    font.pixelSize: 19
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                LedgerBadge {
                    text: qsTr("Off")
                    tint: LedgerStyle.paper
                }
            }
            LedgerLabel {
                text: qsTr("Encrypted Google Drive sync is not available in this version. No Google account is connected.")
                font.pixelSize: 12
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Switch {
                objectName: "driveSync"
                text: qsTr("Enable sync")
                checked: false
                enabled: false
                implicitHeight: 44
                font.family: LedgerStyle.family
                font.pixelSize: 13
                Accessible.description: qsTr("Unavailable. Ledger continues to work entirely offline.")
            }
            LedgerLabel {
                text: qsTr("Your local workspace is always available offline.")
                font.pixelSize: 11
                color: LedgerStyle.muted
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }
}
