# Local device sync

Ledger 0.2.0 supports one directly paired desktop/phone link. No Google account, relay, hosted server, analytics, public discovery, or internet lookup is used. Normal finance features work with sync off.

1. Put both devices on the same private IPv4 Wi-Fi or hotspot. Guest networks may isolate devices; allow Ledger through the desktop firewall on the displayed local interface and saved TCP port.
2. Desktop: **Backup & workspaces → Local device sync**. Select the reachable address and **Show pairing QR**.
3. Android: open the same page and tap **Scan desktop QR**. Camera permission is requested only here; cancellation returns to Ledger. Alternatively copy/paste the pairing code.
4. Approve the device on the desktop. Pairing QR codes expire after ten minutes and are consumed once. Keep them private.
5. Select the matching workspace above the sync panel on each device; the active workspace and reporting currency are local choices. Keep both apps open. Saved edits trigger an event-driven sync after a short debounce. Resume reconnects automatically while the app is open. Unsaved forms, appearance preferences, reporting currency, credentials, and ordinary backup files are not transferred.

## Merge and recovery

All named workspace JSON files sync, within the existing 10 MB per-workspace limit and a 50 MB total sync limit. A common saved baseline enables three-way merging by record ID. Independent additions/edits and deletions combine. Related category/account references are validated before applying. Differing workspaces with different record IDs combine on first pairing; this can retain similarly named records from both copies. Ledger does not guess duplicates by name. Newly entered payments with different IDs are retained as distinct records even when their names match; review possible duplicate entries made independently on both devices.

If both devices change one record differently, the desktop pauses for review and lists the affected workspaces. Choose desktop or phone for conflicting records, or pause and decide later. If the combination would invalidate a related record, the chosen device's complete workspace is used. This is explicitly shown in the review text. Whole workspace removal is not propagated; missing containers are copied back rather than silently deleted.

Incoming saves recheck that local files still match the snapshot. Ledger briefly blocks model writes while applying, creates a full pre-sync recovery set under `.device-sync/recovery/<timestamp>-<uuid>/`, then atomically saves each changed workspace with QSaveFile. Undo history is cleared only when the active workspace changes. Each file is atomic; the multi-workspace operation is not a filesystem transaction. I/O failures can leave some workspaces updated, and the full recovery set remains available. No success is reported until both devices acknowledge the same result. Recovery sets are retained; they are not pruned automatically in this preview.

A form opened before an incoming record change cannot silently overwrite it: reopen it to review the latest value. Device settings and unsaved forms remain local.

## Transport and device access

Qt TLS 1.2 or later with OpenSSL protects the connection. The desktop generates an EC key and self-signed certificate using OpenSSL. The QR code pins the certificate's SHA-256 fingerprint before the phone sends a one-use random pairing ticket. The desktop requires approval, then issues a persistent random device secret inside the TLS channel. Reconnection uses that secret and the pinned desktop certificate. Invalid pins, expired certificates, public IPv4 endpoints, malformed frames, invalid schemas, and oversized transfers are rejected. Pairing credentials are stored only in each app's private `.device-sync` directory with owner-only permissions where supported. Local workspace, baseline, and recovery files are unencrypted, like ordinary Ledger backups.

**Pause sync** closes the listener/connection. **Unpair device** revokes this device's stored pairing secret without deleting financial data or recovery copies. Unpair both sides before changing pairings or a desktop network address. The current preview supports one pair and foreground apps; it has no background Android sync service, Internet relay, IPv6 discovery, or automatic address discovery.

## Dependencies and checks

QR drawing: [Nayuki QR Code generator v1.8.0](https://github.com/nayuki/QR-Code-generator/tree/v1.8.0), MIT, vendored C++ source. Android camera decoding: [JourneyApps ZXing Android Embedded 4.3.0](https://github.com/journeyapps/zxing-android-embedded/tree/v4.3.0), Apache 2.0, entirely on device and requiring no Google Play services. Android TLS libraries: pinned [KDAB Android OpenSSL](https://github.com/KDAB/android_openssl/tree/b71f1470962019bd89534a2919f5925f93bc5779), archive hash checked at configure time. No third-party source is downloaded at app runtime.

All 32 desktop test cases pass locally and in a clean Arch GitHub job. They cover real loopback TLS pairing/approval, certificate mismatch rejection, two-way records and deletion, multiple workspaces, conflicting edits, recovery copies, invalid input, stale forms, responsive QR layout, and safe renderer startup.

The Android 15 x86_64 emulator check also passes: offline navigation and calendar, native QR camera startup/cancellation, TLS pairing with a desktop peer over the emulator network, an LKR account arriving on Android, an Android-created category arriving on the desktop, and relaunch. ARM64 signing, package, permissions, and 16 KB ZIP alignment checks pass. Physical camera decoding and actual phone Wi-Fi/hotspot behavior still require physical-device verification.
