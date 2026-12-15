#include "googledrive.h"

#include "cloudbackup.h"
#include "cloudjournal.h"
#include "workspace.h"

#include <QCryptographicHash>
#include <QDesktopServices>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QHostAddress>
#ifdef Q_OS_ANDROID
#include <QJniObject>
#include <QMutex>
#include <QCoreApplication>
#include <QtCore/qcoreapplication_platform.h>
#endif
#include <QJsonDocument>
#include <QNetworkReply>
#include <QRandomGenerator>
#include <QRegularExpression>
#include <QSet>
#include <QTcpSocket>
#include <QUrlQuery>
#include <QUuid>

#include <memory>
#include <openssl/crypto.h>

namespace {
const QUrl tokenUrl("https://oauth2.googleapis.com/token");
const QUrl userUrl("https://openidconnect.googleapis.com/v1/userinfo");
const QByteArray baseUrl = "https://www.googleapis.com/drive/v3/files";
const QByteArray uploadUrl = "https://www.googleapis.com/upload/drive/v3/files";
const QString driveScope = "https://www.googleapis.com/auth/drive.appdata";
constexpr qsizetype metadataLimit = 512 * 1024;
#ifdef Q_OS_ANDROID
QMutex androidServiceLock;
GoogleDrive *androidService = nullptr;
#endif

QByteArray encode(const QUrlQuery &query) {
    QByteArray form;
    for (const auto &[name, value] : query.queryItems(QUrl::FullyDecoded)) {
        if (!form.isEmpty())
            form += '&';
        form += QUrl::toPercentEncoding(name) + '=' + QUrl::toPercentEncoding(value);
    }
    return form;
}

QByteArray randomParameter() {
    QByteArray value;
    for (int i = 0; i != 8; ++i)
        value += QByteArray::number(QRandomGenerator::system()->generate(), 16).rightJustified(8, '0');
    return value;
}

QByteArray fingerprint(QByteArrayView bytes) {
    return QCryptographicHash::hash(bytes, QCryptographicHash::Sha256).toHex();
}

QUrl endpoint(const QByteArray &path, const QUrlQuery &query) {
    QUrl url(QString::fromLatin1(path));
    url.setQuery(query);
    return url;
}

bool validId(const QString &id) {
    static const QRegularExpression pattern("^[A-Za-z0-9_-]{1,120}$");
    return pattern.match(id).hasMatch();
}

QString metadata(const QJsonObject &file, const QString &property) {
    return file.value("appProperties").toObject().value(property).toString();
}

void wipe(QByteArray &value) {
    if (!value.isEmpty())
        OPENSSL_cleanse(value.data(), value.size());
    value.clear();
}
}

GoogleDrive::GoogleDrive(Workspace &workspace, QObject *parent)
    : QObject(parent), m_workspace(workspace),
      m_state(workspace.cloudStatePath(), QSettings::IniFormat) {
    connect(&workspace, &Workspace::workplaceChanging, this, &GoogleDrive::disconnectAccount);
#ifdef Q_OS_ANDROID
    QMutexLocker guard(&androidServiceLock);
    androidService = this;
#endif
    connect(&m_files, &PortalFiles::selected, this,
            [this](const QString &, const QString &path, const QVariantMap &) { readClient(path); });
    connect(&m_files, &PortalFiles::failed, this, [this](const QString &message) { update(message); });
    m_deadline.setSingleShot(true);
    connect(&m_listener, &QTcpServer::newConnection, this, &GoogleDrive::acceptRedirect);
    connect(&m_deadline, &QTimer::timeout, this, [this] {
        m_listener.close();
        update(tr("Google sign-in timed out. Try again."));
    });

    m_syncTimer.setInterval(60000);
    connect(&m_syncTimer, &QTimer::timeout, this, [this] {
        if (!m_busy && !m_conflict && QGuiApplication::applicationState() == Qt::ApplicationActive)
            syncNow();
    });
    connect(qGuiApp, &QGuiApplication::applicationStateChanged, this, [this](Qt::ApplicationState state) {
        if (state != Qt::ApplicationActive)
            m_syncTimer.stop();
        else if (m_automatic) {
            m_syncTimer.start();
            if (!m_busy && !m_conflict)
                syncNow();
        }
    });
}

GoogleDrive::~GoogleDrive() {
#ifdef Q_OS_ANDROID
    QMutexLocker guard(&androidServiceLock);
    androidService = nullptr;
#endif
    wipe(m_passphrase);
}

void GoogleDrive::update(const QString &status, bool busy) {
    m_status = status;
    m_busy = busy;
    emit changed();
}

void GoogleDrive::chooseClient() {
    if (!m_workspace.workplace().isEmpty())
        return;
#ifndef Q_OS_ANDROID
    if (!m_busy && m_account.isEmpty())
        m_files.choose("googleClient", tr("Choose Google Desktop OAuth credentials"), {}, {});
#endif
}

void GoogleDrive::connectAccount() {
    if (!m_workspace.workplace().isEmpty())
        return;
    if (m_busy || !m_account.isEmpty())
        return;
#ifdef Q_OS_ANDROID
    authorizeAndroid(true);
#else
    const auto path = m_state.value("oauthClientFile").toString();
    if (path.isEmpty() || !QFileInfo(path).isFile())
        chooseClient();
    else
        readClient(path);
#endif
}

#ifdef Q_OS_ANDROID
extern "C" JNIEXPORT void JNICALL Java_com_voidstates_ledger_LedgerActivity_googleAuthorizationFinished(
    JNIEnv *, jclass, jint request, jstring accessToken) {
    const QString token = QJniObject(accessToken).toString();
    QMutexLocker guard(&androidServiceLock);
    if (auto *service = androidService)
        QMetaObject::invokeMethod(service, [service, request, token] {
            service->completeAndroidAuthorization(request, token);
        }, Qt::QueuedConnection);
}

void GoogleDrive::authorizeAndroid(bool interactive, std::function<void()> ready) {
    const auto activity = QNativeInterface::QAndroidApplication::context();
    if (!activity.isValid()) {
        update(tr("Google authorization is unavailable on this Android device."));
        return;
    }
    m_afterAuthorization = std::move(ready);
    const int request = ++m_authorization;
    update(tr("Waiting for Google authorization…"), true);
    activity.callMethod<void>("authorizeLedgerDrive", jint(request), jboolean(interactive));
    QTimer::singleShot(180000, this, [this, request] {
        if (request == m_authorization && m_busy) {
            ++m_authorization;
            m_afterAuthorization = {};
            update(tr("Google sign-in timed out. Try again."));
        }
    });
}

void GoogleDrive::completeAndroidAuthorization(int request, const QString &token) {
    if (request != m_authorization)
        return;
    ++m_authorization;
    auto ready = std::move(m_afterAuthorization);
    if (token.isEmpty()) {
        update(tr("Google authorization was cancelled or is unavailable. Check Google Play services and Ledger’s OAuth registration."));
        return;
    }
    m_access = token.toUtf8();
    m_expiry = QDateTime::currentDateTimeUtc().addSecs(45 * 60);
    identify(std::move(ready));
}
#endif

void GoogleDrive::readClient(const QString &path) {
    if (!m_workspace.workplace().isEmpty())
        return;
    if (m_busy || !m_account.isEmpty())
        return;
    QFile file(path);
    if (!QFileInfo(path).isFile() || file.size() > 16384 || !file.open(QIODevice::ReadOnly)) {
        update(tr("Ledger could not open the Google credentials JSON."));
        return;
    }
    auto contents = file.read(16385);
    const auto config = QJsonDocument::fromJson(contents).object().value("installed").toObject();
    wipe(contents);
    const auto id = config.value("client_id").toString();
    const auto secret = config.value("client_secret").toString();
    if (!id.endsWith(".apps.googleusercontent.com") || id.size() > 240 || secret.size() > 240) {
        update(tr("Choose the credentials JSON for a Google Desktop app client."));
        return;
    }
    if (!m_listener.listen(QHostAddress::LocalHost)) {
        update(tr("Ledger could not open its local sign-in callback."));
        return;
    }
    m_state.setValue("oauthClientFile", path);
    m_state.sync();
    m_clientId = id.toUtf8();
    m_clientSecret = secret.toUtf8();
    m_nonce = randomParameter();
    m_verifier = randomParameter();
    const auto challenge = QCryptographicHash::hash(m_verifier, QCryptographicHash::Sha256)
            .toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals);
    const auto redirect = QString("http://127.0.0.1:%1/oauth/callback").arg(m_listener.serverPort());
    const auto auth = endpoint("https://accounts.google.com/o/oauth2/v2/auth",
        QUrlQuery{{"client_id", id}, {"redirect_uri", redirect}, {"response_type", "code"},
                   {"code_challenge", QString::fromLatin1(challenge)}, {"code_challenge_method", "S256"},
                   {"state", QString::fromLatin1(m_nonce)}, {"access_type", "offline"},
                   {"prompt", "select_account consent"}, {"scope", "openid email " + driveScope}});
    update(tr("Complete Google sign-in in your browser."), true);
    m_deadline.start(180000);
    if (!QDesktopServices::openUrl(auth)) {
        m_deadline.stop();
        m_listener.close();
        update(tr("Ledger could not open your browser."));
    }
}

void GoogleDrive::acceptRedirect() {
    while (m_listener.hasPendingConnections()) {
        auto *socket = m_listener.nextPendingConnection();
        socket->setParent(this);
        socket->setReadBufferSize(8192);
        connect(socket, &QTcpSocket::disconnected, socket, &QObject::deleteLater);
        QTimer::singleShot(5000, socket, [socket] { socket->abort(); });
        connect(socket, &QTcpSocket::readyRead, this, [this, socket] {
            if (!socket->canReadLine()) {
                if (socket->bytesAvailable() >= 8192)
                    socket->abort();
                return;
            }
            const auto line = socket->readLine(8192).trimmed().split(' ');
            const auto target = line.size() == 3 ? QUrl::fromEncoded(line.at(1), QUrl::StrictMode) : QUrl{};
            const QUrlQuery query(target);
            const bool valid = m_listener.isListening() && line.value(0) == "GET"
                && target.isRelative() && target.path() == "/oauth/callback"
                && query.queryItemValue("state", QUrl::FullyDecoded).toLatin1() == m_nonce;
            socket->write(valid
                ? "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nCache-Control: no-store\r\nConnection: close\r\n\r\nReturn to Ledger to continue."
                : "HTTP/1.1 400 Bad Request\r\nConnection: close\r\n\r\n");
            socket->disconnectFromHost();
            if (!valid)
                return;

            const auto redirect = QString("http://127.0.0.1:%1/oauth/callback").arg(m_listener.serverPort());
            m_listener.close();
            m_deadline.stop();
            const auto code = query.queryItemValue("code", QUrl::FullyDecoded);
            if (code.isEmpty()) {
                wipe(m_verifier);
                update(tr("Google sign-in was cancelled or denied."));
                return;
            }
            const auto grant = encode(QUrlQuery{{"grant_type", "authorization_code"}, {"code", code},
                {"redirect_uri", redirect}, {"code_verifier", QString::fromLatin1(m_verifier)}});
            wipe(m_verifier);
            acquire(grant, [this] { identify(); });
        });
    }
}

void GoogleDrive::disconnectAccount() {
#ifdef Q_OS_ANDROID
    ++m_authorization;
    m_afterAuthorization = {};
#endif
    m_syncTimer.stop();
    m_deadline.stop();
    m_listener.close();
    if (m_active) {
        disconnect(m_active, nullptr, this, nullptr);
        m_active->abort();
        m_active->deleteLater();
        m_active.clear();
    }
    wipe(m_access);
    wipe(m_refresh);
    wipe(m_clientSecret);
    wipe(m_passphrase);
    m_account.clear();
    m_subject.clear();
    m_backups.clear();
    m_conflict = false;
    m_automatic = false;
    update(tr("Google Drive is disconnected."));
}

void GoogleDrive::unlock(const QString &passphrase) {
    const auto value = passphrase.toUtf8();
    if (m_busy || m_account.isEmpty())
        return;
    if (passphrase.size() < 12 || value.size() > 1024) {
        update(tr("Use a backup passphrase of at least 12 characters."));
        return;
    }
    wipe(m_passphrase);
    m_passphrase = value;
    update(tr("Google Drive is ready. Use the same passphrase on each device."));
    refreshBackups();
}

void GoogleDrive::request(const QUrl &url, const QByteArray &verb, const QByteArray &form,
                          const QByteArray &type, bool authorized, qsizetype limit, Response done) {
    QNetworkRequest request(url);
    request.setTransferTimeout(30000);
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    if (authorized)
        request.setRawHeader("Authorization", "Bearer " + m_access);
    if (!type.isEmpty())
        request.setRawHeader("Content-Type", type);
    QNetworkReply *reply = verb == "GET" ? m_network.get(request) : m_network.post(request, form);
    m_active = reply;
    auto received = std::make_shared<QByteArray>();
    auto consume = [reply, received, limit] {
        if (received->size() > limit)
            return;
        const auto remaining = limit - received->size();
        received->append(reply->read(remaining + 1));
        if (received->size() > limit && reply->isRunning())
            reply->abort();
    };
    connect(reply, &QNetworkReply::readyRead, this, consume);
    connect(reply, &QNetworkReply::finished, this, [this, reply, received, consume, limit, done = std::move(done)] {
        if (received->size() <= limit)
            consume();
        const auto code = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        const bool ok = reply->error() == QNetworkReply::NoError && code >= 200 && code < 300
                     && received->size() <= limit;
        m_active.clear();
        reply->deleteLater();
        if (ok)
            done(*received);
        else if (code == 401)
            update(tr("Google authorization expired. Disconnect and sign in again."));
        else
            update(tr("Google Drive is unavailable. Your local workspace was kept."));
    });
}

void GoogleDrive::acquire(const QByteArray &grant, std::function<void()> ready) {
    auto form = grant + "&client_id=" + QUrl::toPercentEncoding(QString::fromLatin1(m_clientId));
    if (!m_clientSecret.isEmpty())
        form += "&client_secret=" + QUrl::toPercentEncoding(QString::fromUtf8(m_clientSecret));
    request(tokenUrl, "POST", form, "application/x-www-form-urlencoded", false, metadataLimit,
        [this, ready = std::move(ready)](const QByteArray &bytes) {
            const auto payload = QJsonDocument::fromJson(bytes).object();
            const auto access = payload.value("access_token").toString();
            if (access.isEmpty()) {
                update(tr("Google did not return an access token."));
                return;
            }
            const auto refresh = payload.value("refresh_token").toString();
            m_access = access.toUtf8();
            if (!refresh.isEmpty())
                m_refresh = refresh.toUtf8();
            m_expiry = QDateTime::currentDateTimeUtc().addSecs(qMax(0, payload.value("expires_in").toInt() - 45));
            ready();
        });
}

void GoogleDrive::identify(std::function<void()> ready) {
    request(userUrl, "GET", {}, {}, true, metadataLimit, [this, ready = std::move(ready)](const QByteArray &bytes) {
        const auto profile = QJsonDocument::fromJson(bytes).object();
        const auto subject = profile.value("sub").toString();
        const auto account = profile.value("email").toString();
        if (subject.isEmpty() || account.isEmpty()) {
            disconnectAccount();
            update(tr("Ledger could not identify the selected Google account."));
            return;
        }
        if (!m_subject.isEmpty() && m_subject != subject) {
            disconnectAccount();
            update(tr("The Google account changed. Reconnect before syncing."));
            return;
        }
        m_subject = subject;
        m_account = account;
        if (ready)
            ready();
        else
            update(tr("Enter your backup passphrase to unlock Google Drive."));
    });
}

void GoogleDrive::withToken(std::function<void()> work) {
    if (!m_access.isEmpty() && QDateTime::currentDateTimeUtc() < m_expiry) {
        work();
    } else if (!m_refresh.isEmpty()) {
        acquire(encode(QUrlQuery{{"grant_type", "refresh_token"},
                                  {"refresh_token", QString::fromLatin1(m_refresh)}}), std::move(work));
    } else {
#ifdef Q_OS_ANDROID
        authorizeAndroid(false, std::move(work));
#else
        update(tr("Google authorization expired. Disconnect and sign in again."));
#endif
    }
}

bool GoogleDrive::start() {
    if (!m_workspace.workplace().isEmpty())
        return false;
    if (m_busy || m_account.isEmpty() || !unlocked() || !m_workspace.ready() || m_editorOpen)
        return false;
    if (!m_workspace.cloudSnapshotCurrent()) {
        update(tr("The workspace changed in another window. Reload before saving."));
        return false;
    }
    update(tr("Contacting Google Drive…"), true);
    return true;
}

void GoogleDrive::list(Files done, const QString &page, QJsonArray files, int pages) {
    QUrlQuery query{{"spaces", "appDataFolder"}, {"pageSize", "100"},
        {"q", "trashed = false and appProperties has { key='ledger' and value='1' }"},
        {"fields", "nextPageToken,incompleteSearch,files(id,createdTime,appProperties)"}, {"orderBy", "createdTime desc"}};
    if (!page.isEmpty())
        query.addQueryItem("pageToken", page);
    request(endpoint(baseUrl, query), "GET", {}, {}, true, metadataLimit,
        [this, done = std::move(done), files = std::move(files), pages](const QByteArray &body) mutable {
            const auto response = QJsonDocument::fromJson(body);
            const auto object = response.object();
            if (!response.isObject() || (object.contains("files") && !object.value("files").isArray())
                || object.value("incompleteSearch").toBool()) {
                update(tr("Ledger could not read a complete list of cloud snapshots."));
                return;
            }
            for (const auto &file : object.value("files").toArray())
                if (validId(file.toObject().value("id").toString()))
                    files.append(file);
            const auto next = object.value("nextPageToken").toString();
            if (next.isEmpty())
                done(files);
            else if (files.size() >= 10000 || pages >= 100)
                update(tr("Ledger could not read a complete list of cloud snapshots."));
            else
                list(std::move(done), next, files, pages + 1);
        });
}

void GoogleDrive::upload(const QByteArray &workspace, const QString &kind,
                         const QStringList &parents, Response done) {
    const auto encrypted = CloudBackup::seal(workspace, m_passphrase);
    if (encrypted.isEmpty() || parents.size() > 24) {
        update(tr("Ledger could not encrypt or prepare the cloud snapshot."));
        return;
    }
    QJsonObject properties{{"ledger", "1"}, {"kind", kind}};
    for (qsizetype i = 0; i < parents.size(); ++i)
        properties.insert("parent" + QString::number(i), parents.at(i));
    const QJsonObject metadata{{"name", "Ledger-" + QUuid::createUuid().toString(QUuid::WithoutBraces) + ".ledger"},
        {"parents", QJsonArray{"appDataFolder"}}, {"appProperties", properties}};
    const auto boundary = randomParameter();
    const QByteArray body = "--" + boundary + "\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n"
        + QJsonDocument(metadata).toJson(QJsonDocument::Compact)
        + "\r\n--" + boundary + "\r\nContent-Type: application/octet-stream\r\n\r\n"
        + encrypted + "\r\n--" + boundary + "--\r\n";
    request(endpoint(uploadUrl, QUrlQuery{{"uploadType", "multipart"}, {"fields", "id"}}), "POST",
            body, "multipart/related; boundary=" + boundary, true, metadataLimit, std::move(done));
}

void GoogleDrive::download(const QString &id, Response done) {
    if (!validId(id)) {
        update(tr("Choose a valid cloud snapshot."));
        return;
    }
    request(endpoint(baseUrl + '/' + id.toLatin1(), QUrlQuery{{"alt", "media"}}), "GET",
        {}, {}, true, CloudBackup::maxEnvelopeBytes,
        [this, done = std::move(done)](const QByteArray &encrypted) {
            const auto workspace = CloudBackup::open(encrypted, m_passphrase);
            if (workspace.isEmpty())
                update(tr("The passphrase is incorrect or the cloud snapshot is damaged."));
            else
                done(workspace);
        });
}

void GoogleDrive::showBackups(const QJsonArray &files) {
    m_backups.clear();
    const auto active = CloudJournal::heads(files);
    QSet<QString> current;
    for (const auto &head : active)
        current.insert(head.toObject().value("id").toString());
    for (const auto &entry : files) {
        const auto file = entry.toObject();
        const auto id = file.value("id").toString();
        const auto kind = metadata(file, "kind");
        if (kind == "backup" || kind == "sync")
            m_backups.append(QVariantMap{{"id", id}, {"kind", kind}, {"head", current.contains(id)},
                {"date", QDateTime::fromString(file.value("createdTime").toString(), Qt::ISODateWithMs).toLocalTime()}});
    }
}

void GoogleDrive::refreshBackups() {
    if (start())
        withToken([this] {
            list([this](const QJsonArray &files) {
                showBackups(files);
                update(tr("Cloud snapshots refreshed."));
            });
        });
}

void GoogleDrive::backupNow() {
    if (start())
        withToken([this] {
            upload(m_workspace.cloudSnapshot(), "backup", {}, [this](const QByteArray &) {
                list([this](const QJsonArray &files) {
                    showBackups(files);
                    update(tr("Encrypted backup saved to Google Drive."));
                });
            });
        });
}

void GoogleDrive::restore(const QString &file) {
    if (!start())
        return;
    const auto local = m_workspace.cloudSnapshot();
    withToken([this, file, local] {
        download(file, [this, local](const QByteArray &cloud) {
            if (!stillCurrent(local))
                return;
            if (!m_workspace.perform("pasteBackup", {{"text", QString::fromUtf8(cloud)}})) {
                update(tr("The cloud backup could not be restored."));
                return;
            }
            update(tr("Cloud backup restored. Run sync to review the restored changes."));
        });
    });
}

void GoogleDrive::setAutomatic(bool enabled) {
    if (m_account.isEmpty() || !unlocked())
        return;
    m_automatic = enabled;
    if (enabled && QGuiApplication::applicationState() == Qt::ApplicationActive)
        m_syncTimer.start();
    else
        m_syncTimer.stop();
    emit changed();
}

void GoogleDrive::syncNow() { sync({}, {}); }
void GoogleDrive::keepLocal() { sync("local", {}); }
void GoogleDrive::useCloud(const QString &file) { sync("cloud", file); }

QString GoogleDrive::localKey() const { return QString::fromLatin1(fingerprint(m_clientId + "\n" + m_subject.toUtf8())); }

void GoogleDrive::remember(const QString &id, const QByteArray &workspace) {
    m_state.setValue(localKey() + "/id", id);
    m_state.setValue(localKey() + "/hash", fingerprint(workspace));
    m_state.sync();
}

bool GoogleDrive::stillCurrent(const QByteArray &workspace) {
    if (!m_editorOpen && m_workspace.cloudSnapshot() == workspace && m_workspace.cloudSnapshotCurrent())
        return true;
    update(tr("Ledger changed while syncing. Try again."));
    return false;
}

void GoogleDrive::sync(const QString &resolution, const QString &file) {
    if (!start())
        return;
    const auto local = m_workspace.cloudSnapshot();
    withToken([this, resolution, file, local] {
        list([this, resolution, file, local](const QJsonArray &files) {
            showBackups(files);
            const auto active = CloudJournal::heads(files);
            QStringList parents;
            for (const auto &head : active)
                parents.append(head.toObject().value("id").toString());

            auto publish = [this, parents](const QByteArray &workspace) {
                upload(workspace, "sync", parents, [this, workspace](const QByteArray &body) {
                    const auto id = QJsonDocument::fromJson(body).object().value("id").toString();
                    if (!validId(id)) {
                        update(tr("Google Drive did not confirm the upload. Refresh and try again."));
                        return;
                    }
                    remember(id, workspace);
                    m_conflict = false;
                    update(tr("Workspace uploaded to Google Drive."));
                });
            };
            if (!stillCurrent(local))
                return;
            const auto base = m_state.value(localKey() + "/id").toString();
            if (resolution.isEmpty() && !base.isEmpty() && (parents.isEmpty()
                || (parents.size() == 1 && !CloudJournal::descendsFrom(files, parents.first(), base)))) {
                m_conflict = true;
                update(tr("A previous sync revision is missing. Your local workspace was kept."));
                return;
            }
            if (parents.isEmpty()) {
                publish(local);
                return;
            }
            if (resolution == "local") {
                download(parents.first(), [this, local, publish = std::move(publish)](const QByteArray &) {
                    if (stillCurrent(local))
                        publish(local);
                });
                return;
            }
            if (resolution == "cloud" && !parents.contains(file)) {
                update(tr("The cloud revision changed. Refresh and choose again."));
                return;
            }
            if (resolution.isEmpty() && parents.size() != 1) {
                m_conflict = true;
                update(tr("Several devices changed this workspace. Choose which version to keep."));
                return;
            }

            const auto head = resolution == "cloud" ? file : parents.first();
            const auto baseHash = m_state.value(localKey() + "/hash").toByteArray();
            const bool localChanged = !base.isEmpty() && fingerprint(local) != baseHash;
            if (resolution.isEmpty() && head == base && !localChanged) {
                m_conflict = false;
                update(tr("This workspace is up to date."));
                return;
            }

            download(head, [this, resolution, local, head, base, localChanged, publish = std::move(publish)](const QByteArray &cloud) {
                if (!stillCurrent(local))
                    return;
                if (resolution.isEmpty() && head == base) {
                    publish(local);
                    return;
                }
                if (resolution.isEmpty() && cloud != local && (localChanged || (base.isEmpty() && m_workspace.view().value("hasRecords").toBool()))) {
                    m_conflict = true;
                    update(tr("This device and Google Drive have different records. Choose which version to keep."));
                    return;
                }
                if (cloud != local && !m_workspace.perform("pasteBackup", {{"text", QString::fromUtf8(cloud)}})) {
                    update(tr("The cloud workspace is invalid or could not be saved."));
                    return;
                }
                if (resolution == "cloud") {
                    publish(m_workspace.cloudSnapshot());
                } else {
                    remember(head, m_workspace.cloudSnapshot());
                    m_conflict = false;
                    update(tr("Workspace synced from Google Drive."));
                }
            });
        });
    });
}
