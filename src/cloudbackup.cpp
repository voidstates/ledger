#include "cloudbackup.h"

#include <openssl/crypto.h>
#include <openssl/evp.h>
#include <openssl/rand.h>

#include <algorithm>
#include <array>
#include <memory>

namespace {
constexpr QByteArrayView magic("LedgerCloud\x01", 12);
constexpr int saltBytes = 16;
constexpr int nonceBytes = 12;
constexpr int tagBytes = 16;
constexpr int headerBytes = magic.size() + saltBytes + nonceBytes;
constexpr int iterations = 600000;

unsigned char *bytes(QByteArray &array) {
    return reinterpret_cast<unsigned char *>(array.data());
}

const unsigned char *bytes(QByteArrayView view) {
    return reinterpret_cast<const unsigned char *>(view.data());
}

struct Key {
    std::array<unsigned char, 32> value{};
    ~Key() { OPENSSL_cleanse(value.data(), value.size()); }
};

bool derive(QByteArrayView passphrase, QByteArrayView salt, Key &key) {
    return !passphrase.isEmpty() && passphrase.size() <= 1024
        && PKCS5_PBKDF2_HMAC(passphrase.data(), static_cast<int>(passphrase.size()),
                           bytes(salt), saltBytes, iterations, EVP_sha256(),
                           key.value.size(), key.value.data()) == 1;
}

using Context = std::unique_ptr<EVP_CIPHER_CTX, decltype(&EVP_CIPHER_CTX_free)>;
}

QByteArray CloudBackup::seal(QByteArrayView workspace, QByteArrayView passphrase) {
    if (workspace.empty() || workspace.size() > maxWorkspaceBytes)
        return {};
    QByteArray envelope(headerBytes + workspace.size() + tagBytes, Qt::Uninitialized);
    std::copy_n(magic.data(), magic.size(), envelope.data());
    if (RAND_bytes(bytes(envelope) + magic.size(), saltBytes + nonceBytes) != 1)
        return {};

    const QByteArrayView header(envelope.constData(), headerBytes);
    Key key;
    if (!derive(passphrase, header.sliced(magic.size(), saltBytes), key))
        return {};

    Context context(EVP_CIPHER_CTX_new(), EVP_CIPHER_CTX_free);
    int used = 0;
    int written = 0;
    int tail = 0;
    auto *ciphertext = bytes(envelope) + headerBytes;
    if (!context
        || EVP_EncryptInit_ex(context.get(), EVP_aes_256_gcm(), nullptr, key.value.data(),
                             bytes(header.last(nonceBytes))) != 1
        || EVP_EncryptUpdate(context.get(), nullptr, &used, bytes(header), headerBytes) != 1
        || EVP_EncryptUpdate(context.get(), ciphertext, &written, bytes(workspace), workspace.size()) != 1
        || EVP_EncryptFinal_ex(context.get(), ciphertext + written, &tail) != 1
        || written + tail != workspace.size()
        || EVP_CIPHER_CTX_ctrl(context.get(), EVP_CTRL_GCM_GET_TAG, tagBytes,
                               ciphertext + written + tail) != 1)
        return {};
    return envelope;
}

QByteArray CloudBackup::open(QByteArrayView envelope, QByteArrayView passphrase) {
    if (!envelope.startsWith(magic) || envelope.size() <= headerBytes + tagBytes
        || envelope.size() > maxEnvelopeBytes)
        return {};
    const auto header = envelope.first(headerBytes);
    const auto ciphertext = envelope.sliced(headerBytes, envelope.size() - headerBytes - tagBytes);
    QByteArray tag(envelope.last(tagBytes).toByteArray());
    Key key;
    if (!derive(passphrase, header.sliced(magic.size(), saltBytes), key))
        return {};

    Context context(EVP_CIPHER_CTX_new(), EVP_CIPHER_CTX_free);
    QByteArray workspace(ciphertext.size() + EVP_MAX_BLOCK_LENGTH, Qt::Uninitialized);
    int used = 0;
    int written = 0;
    int tail = 0;
    if (!context
        || EVP_DecryptInit_ex(context.get(), EVP_aes_256_gcm(), nullptr, key.value.data(),
                             bytes(header.last(nonceBytes))) != 1
        || EVP_DecryptUpdate(context.get(), nullptr, &used, bytes(header), headerBytes) != 1
        || EVP_DecryptUpdate(context.get(), bytes(workspace), &written, bytes(ciphertext), ciphertext.size()) != 1
        || EVP_CIPHER_CTX_ctrl(context.get(), EVP_CTRL_GCM_SET_TAG, tagBytes, tag.data()) != 1
        || EVP_DecryptFinal_ex(context.get(), bytes(workspace) + written, &tail) != 1
        || written + tail != ciphertext.size()) {
        OPENSSL_cleanse(workspace.data(), workspace.size());
        return {};
    }
    workspace.resize(written + tail);
    return workspace;
}
