import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

LedgerFrame {
    id: panel
    required property var service
    legend: qsTr("Google Drive")
    implicitHeight: body.implicitHeight + 34

    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: 13
        anchors.topMargin: 19
        spacing: 8

        Label {
            Layout.fillWidth: true
            text: panel.service.account || qsTr("Connect a Google account to back up or sync this workspace.")
            wrapMode: Text.Wrap
            font.family: panel.colors.family
            color: panel.colors.ink
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8
            LedgerButton {
                visible: !panel.service.account
                enabled: !panel.service.busy
                colors: panel.colors
                text: qsTr("Connect Google Drive")
                onClicked: panel.service.connectAccount()
            }
            LedgerButton {
                visible: Qt.platform.os !== "android" && !panel.service.account
                enabled: !panel.service.busy
                colors: panel.colors
                text: qsTr("Choose OAuth credentials")
                onClicked: panel.service.chooseClient()
            }
            LedgerButton {
                visible: !!panel.service.account && !panel.service.unlocked
                enabled: !panel.service.busy
                colors: panel.colors
                text: qsTr("Unlock cloud backups")
                onClicked: passphraseDialog.open()
            }
            LedgerButton {
                visible: !!panel.service.account || panel.service.busy
                colors: panel.colors
                text: qsTr("Disconnect")
                onClicked: panel.service.disconnectAccount()
            }
        }

        Flow {
            visible: panel.service.unlocked
            Layout.fillWidth: true
            spacing: 8
            LedgerButton {
                colors: panel.colors
                enabled: !panel.service.busy
                text: qsTr("Back up now")
                onClicked: panel.service.backupNow()
            }
            LedgerButton {
                colors: panel.colors
                enabled: !panel.service.busy
                text: qsTr("Sync now")
                onClicked: panel.service.syncNow()
            }
            LedgerButton {
                colors: panel.colors
                enabled: !panel.service.busy
                text: qsTr("Refresh cloud snapshots")
                onClicked: panel.service.refreshBackups()
            }
        }
        CheckBox {
            visible: panel.service.unlocked
            enabled: !panel.service.busy
            checked: panel.service.automatic
            text: qsTr("Sync automatically while Ledger is open")
            onToggled: panel.service.automatic = checked
        }
        ComboBox {
            id: snapshots
            visible: panel.service.unlocked && count > 0
            Layout.fillWidth: true
            textRole: "label"
            valueRole: "id"
            model: panel.service.backups.map(entry => ({
                id: entry.id,
                kind: entry.kind,
                head: entry.head,
                label: (entry.kind === "backup" ? qsTr("Backup") : qsTr("Sync revision"))
                    + " · " + entry.date.toLocaleString(Qt.locale(), Locale.ShortFormat)
            }))
        }
        Flow {
            visible: panel.service.unlocked && (snapshots.count > 0 || panel.service.conflict)
            Layout.fillWidth: true
            spacing: 8
            LedgerButton {
                visible: !panel.service.conflict && snapshots.count > 0
                enabled: !panel.service.busy && snapshots.currentIndex >= 0
                colors: panel.colors
                text: qsTr("Restore selected snapshot")
                onClicked: panel.confirmRestore(false)
            }
            LedgerButton {
                visible: panel.service.conflict
                enabled: !panel.service.busy
                colors: panel.colors
                text: qsTr("Keep this device’s version")
                onClicked: panel.service.keepLocal()
            }
            LedgerButton {
                visible: panel.service.conflict
                enabled: !panel.service.busy && !!snapshots.model[snapshots.currentIndex]?.head
                colors: panel.colors
                text: qsTr("Use selected cloud version")
                onClicked: panel.confirmRestore(true)
            }
        }
        Label {
            visible: !!text
            Layout.fillWidth: true
            text: panel.service.status
            color: panel.colors.muted
            wrapMode: Text.Wrap
            font.family: panel.colors.family
            Accessible.role: Accessible.AlertMessage
        }
    }

    function confirmRestore(sync: bool) {
        restoreDialog.sync = sync
        restoreDialog.snapshot = snapshots.currentValue
        restoreDialog.open()
    }

    Dialog {
        id: passphraseDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(parent.width - 28, 490)
        modal: true
        title: qsTr("Cloud backup passphrase")
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: panel.service.unlock(backupPassphrase.text)
        onClosed: backupPassphrase.clear()
        contentItem: ColumnLayout {
            Label {
                Layout.fillWidth: true
                text: qsTr("Use the same passphrase on every device. Ledger needs it to decrypt your backups.")
                wrapMode: Text.Wrap
            }
            TextField {
                id: backupPassphrase
                Layout.fillWidth: true
                echoMode: TextInput.Password
                maximumLength: 256
                Accessible.name: qsTr("Cloud backup passphrase")
            }
        }
    }
    Dialog {
        id: restoreDialog
        property bool sync: false
        property string snapshot: ""
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(parent.width - 28, 490)
        modal: true
        title: qsTr("Replace this workspace?")
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: {
            if (sync)
                panel.service.useCloud(snapshot)
            else
                panel.service.restore(snapshot)
        }
        contentItem: Label {
            text: qsTr("The selected cloud snapshot will replace the current local workspace.")
            wrapMode: Text.Wrap
        }
    }
}
