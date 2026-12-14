#pragma once

#include <QByteArray>
#include <QByteArrayView>

namespace CloudBackup {
constexpr qsizetype maxWorkspaceBytes = 8 * 1024 * 1024;
constexpr qsizetype maxEnvelopeBytes = maxWorkspaceBytes + 56;

// AES-256-GCM with a fresh PBKDF2 salt and GCM nonce for each snapshot.
QByteArray seal(QByteArrayView workspace, QByteArrayView passphrase);
QByteArray open(QByteArrayView envelope, QByteArrayView passphrase);
}
