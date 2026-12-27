import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

LedgerCard {
    id: panel
    objectName: "localSyncPanel"
    readonly property var hostWindow: panel.Window.window
    property var service: backend.sync
    readonly property var syncState: service.state
    implicitHeight: content.implicitHeight + 40
    color: LedgerStyle.mint
    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 20
        spacing: 14
        RowLayout {
            Layout.fillWidth: true
            LedgerIcon { name: "lock" }
            LedgerLabel {
                text: qsTr("Local device sync")
                font.pixelSize: 21
                font.weight: Font.ExtraBold
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            LedgerBadge {
                text: panel.syncState.connected ? qsTr("Connected") : panel.syncState.enabled ? qsTr("Waiting") : qsTr("Off")
                tint: LedgerStyle.paper
            }
        }
        LedgerLabel {
            text: qsTr("Pair your desktop and phone on the same Wi-Fi or hotspot. No Google account, cloud server, or internet connection is needed.")
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: 13
        }
        LedgerLabel {
            objectName: "localSyncStatus"
            text: panel.syncState.status
            font.weight: Font.Bold
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            Accessible.role: Accessible.StaticText
        }
        LedgerLabel {
            visible: panel.syncState.host && panel.syncState.enabled
            text: qsTr("Listening on %1:%2").arg(panel.syncState.address).arg(panel.syncState.port)
            font.pixelSize: 12
            Layout.fillWidth: true
            wrapMode: Text.WrapAnywhere
            elide: Text.ElideNone
        }
        BusyIndicator {
            visible: panel.syncState.busy && !panel.syncState.conflicts.length
            running: visible
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            Accessible.name: qsTr("Syncing saved workspaces")
        }
        LedgerLabel {
            visible: panel.syncState.error !== ""
            objectName: "localSyncError"
            text: qsTr("Sync error: %1").arg(panel.syncState.error)
            color: LedgerStyle.red
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: 13
        }
        ColumnLayout {
            visible: !panel.syncState.paired && !panel.service.canScan
            Layout.fillWidth: true
            LedgerLabel {
                text: qsTr("Desktop network address")
                font.weight: Font.Bold
                font.pixelSize: 12
            }
            LedgerCombo {
                id: address
                objectName: "localSyncAddress"
                model: panel.service.addresses
                accessibleLabel: qsTr("Desktop network address")
                Layout.fillWidth: true
            }
            LedgerLabel {
                visible: address.count === 0
                text: qsTr("Connect to Wi-Fi or a hotspot, then reopen this page to refresh the addresses.")
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.pixelSize: 12
            }
            LedgerButton {
                objectName: "localSyncShowQr"
                text: panel.syncState.code ? qsTr("Refresh pairing QR") : qsTr("Show pairing QR")
                enabled: address.count > 0 && !panel.syncState.approval
                fill: LedgerStyle.yellow
                onClicked: panel.service.host(address.currentText)
            }
        }
        Image {
            objectName: "localSyncQr"
            visible: panel.syncState.code !== ""
            source: panel.syncState.qr
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(300, content.width, Math.max(140, panel.hostWindow.height - (panel.hostWindow.mobile ? 260 : 190)))
            Layout.preferredHeight: Layout.preferredWidth
            sourceSize.width: 900
            sourceSize.height: 900
            smooth: false
            Accessible.role: Accessible.Graphic
            Accessible.name: qsTr("Ledger pairing QR code. Scan with your phone.")
        }
        LedgerLabel {
            visible: panel.syncState.code !== ""
            text: qsTr("On your phone, open Backup & workspaces and tap Scan desktop QR. This code expires in 10 minutes and can be used once. Keep it private.")
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: 12
        }
        LedgerButton {
            visible: panel.syncState.code !== ""
            text: qsTr("Copy pairing code")
            onClicked: panel.service.copyCode()
        }
        ColumnLayout {
            visible: panel.syncState.approval !== ""
            Layout.fillWidth: true
            LedgerLabel {
                text: qsTr("A device scanned your QR code. Approve only if you are pairing it now.")
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.weight: Font.Bold
            }
            LedgerLabel {
                text: qsTr("Device ID: %1").arg(panel.syncState.approval)
                font.pixelSize: 11
                Layout.fillWidth: true
                wrapMode: Text.WrapAnywhere
                elide: Text.ElideNone
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                LedgerButton {
                    objectName: "localSyncApprove"
                    text: qsTr("Approve pairing")
                    fill: LedgerStyle.yellow
                    onClicked: panel.service.approve(true)
                }
                LedgerButton { text: qsTr("Decline"); onClicked: panel.service.approve(false) }
            }
        }
        ColumnLayout {
            visible: panel.syncState.conflicts.length > 0
            Layout.fillWidth: true
            LedgerLabel {
                text: qsTr("Both devices changed the same records in: %1").arg(panel.syncState.conflicts.join(", "))
                font.weight: Font.Bold
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            LedgerLabel {
                text: qsTr("Independent changes are combined. Choose which device wins for conflicting records. If related changes cannot be combined safely, that workspace uses the chosen device's complete version. Recovery copies preserve the previous data.")
                font.pixelSize: 12
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                LedgerButton {
                    text: qsTr("Use desktop changes")
                    fill: LedgerStyle.yellow
                    onClicked: panel.service.resolve(false)
                }
                LedgerButton { text: qsTr("Use phone changes"); onClicked: panel.service.resolve(true) }
                LedgerButton { text: qsTr("Decide later"); onClicked: panel.service.pause() }
            }
        }
        LedgerButton {
            visible: panel.service.canScan && !panel.syncState.paired
            objectName: "localSyncScan"
            text: qsTr("Scan desktop QR")
            fill: LedgerStyle.yellow
            onClicked: panel.service.scan()
        }
        ColumnLayout {
            visible: !panel.syncState.paired
            Layout.fillWidth: true
            LedgerField {
                id: pairingCode
                objectName: "localSyncCode"
                placeholderText: qsTr("Or paste a Ledger pairing code")
                Accessible.name: qsTr("Ledger pairing code")
                Layout.fillWidth: true
                maximumLength: 4096
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhSensitiveData
            }
            LedgerButton {
                objectName: "localSyncPair"
                text: qsTr("Pair with desktop")
                enabled: pairingCode.text.trim().length > 0
                onClicked: { panel.service.pair(pairingCode.text); pairingCode.clear(); }
            }
        }
        LedgerLabel {
            visible: panel.syncState.paired
            text: qsTr("Paired device: %1").arg(panel.syncState.peer)
            font.pixelSize: 11
            Layout.fillWidth: true
            wrapMode: Text.WrapAnywhere
            elide: Text.ElideNone
        }
        LedgerLabel {
            visible: panel.syncState.lastSync !== ""
            text: qsTr("Last synced: %1").arg(Qt.formatDateTime(new Date(panel.syncState.lastSync), Qt.locale().dateTimeFormat(Locale.ShortFormat)))
            font.pixelSize: 12
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            LedgerButton {
                visible: panel.syncState.paired
                text: panel.syncState.enabled ? qsTr("Sync now") : qsTr("Resume sync")
                enabled: !panel.syncState.busy
                fill: LedgerStyle.yellow
                onClicked: panel.syncState.enabled ? panel.service.syncNow() : panel.service.resume()
            }
            LedgerButton {
                visible: panel.syncState.enabled
                objectName: "localSyncPause"
                text: qsTr("Pause sync")
                onClicked: panel.service.pause()
            }
            LedgerButton {
                visible: panel.syncState.paired || panel.syncState.error !== ""
                text: panel.syncState.paired ? qsTr("Unpair device") : qsTr("Reset pairing")
                onClicked: unpair.open()
            }
        }
        LedgerLabel {
            text: qsTr("Saved changes sync automatically while both apps are open. All workspaces sync; device settings and unsaved forms stay local. One paired device is supported. Changed network address? Unpair both devices and scan a new code.")
            font.pixelSize: 12
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        LedgerLabel {
            text: qsTr("Transfers use TLS encryption. Local workspace files and sync recovery copies remain unencrypted in app-private storage. Recovery copies are kept in .device-sync/recovery. Pausing closes the connection; unpairing revokes access without deleting your finances.")
            font.pixelSize: 11
            color: LedgerStyle.muted
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
    }
    Dialog {
        id: unpair
        title: qsTr("Unpair this device?")
        modal: true
        anchors.centerIn: Overlay.overlay
        width: Math.min(360, panel.hostWindow.width - 24)
        standardButtons: Dialog.Yes | Dialog.Cancel
        onAccepted: panel.service.forget()
        contentItem: LedgerLabel {
            text: qsTr("The connection and pairing secret will be removed. Your financial data and recovery copies will stay on this device.")
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
    }
}
