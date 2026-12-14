#pragma once

#include "portalfiles.h"

#include <QDateTime>
#include <QJsonArray>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QObject>
#include <QPointer>
#include <QSettings>
#include <QTcpServer>
#include <QTimer>
#include <QVariantList>
#include <functional>

class Workspace;

class GoogleDrive : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString account READ account NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(bool unlocked READ unlocked NOTIFY changed)
    Q_PROPERTY(bool conflict READ conflict NOTIFY changed)
    Q_PROPERTY(bool automatic READ automatic WRITE setAutomatic NOTIFY changed)
    Q_PROPERTY(QVariantList backups READ backups NOTIFY changed)
    Q_PROPERTY(bool editorOpen MEMBER m_editorOpen NOTIFY changed)

public:
    explicit GoogleDrive(Workspace &workspace, QObject *parent = nullptr);
    ~GoogleDrive() override;
#ifdef Q_OS_ANDROID
    void completeAndroidAuthorization(int request, const QString &token);
#endif

    QString account() const { return m_account; }
    QString status() const { return m_status; }
    bool busy() const { return m_busy; }
    bool unlocked() const { return !m_passphrase.isEmpty(); }
    bool conflict() const { return m_conflict; }
    bool automatic() const { return m_automatic; }
    void setAutomatic(bool enabled);
    QVariantList backups() const { return m_backups; }

    Q_INVOKABLE void connectAccount();
    Q_INVOKABLE void chooseClient();
    Q_INVOKABLE void disconnectAccount();
    Q_INVOKABLE void unlock(const QString &passphrase);
    Q_INVOKABLE void refreshBackups();
    Q_INVOKABLE void backupNow();
    Q_INVOKABLE void restore(const QString &file);
    Q_INVOKABLE void syncNow();
    Q_INVOKABLE void keepLocal();
    Q_INVOKABLE void useCloud(const QString &file);

signals:
    void changed();

private:
    using Response = std::function<void(QByteArray)>;
    using Files = std::function<void(QJsonArray)>;
    void update(const QString &status, bool busy = false);
    void readClient(const QString &path);
    void acceptRedirect();
    void acquire(const QByteArray &grant, std::function<void()> ready);
    void identify(std::function<void()> ready = {});
    void withToken(std::function<void()> work);
    bool start();
    void request(const QUrl &url, const QByteArray &verb, const QByteArray &form,
                 const QByteArray &type, bool authorized, qsizetype limit, Response done);
    void list(Files done, const QString &page = {}, QJsonArray files = {}, int pages = 0);
    void upload(const QByteArray &workspace, const QString &kind, const QStringList &parents, Response done);
    void download(const QString &id, Response done);
    void showBackups(const QJsonArray &files);
    void sync(const QString &resolution, const QString &file);
    bool stillCurrent(const QByteArray &workspace);
    void remember(const QString &id, const QByteArray &workspace);
    QString localKey() const;

    Workspace &m_workspace;
    QSettings m_state;
    PortalFiles m_files;
    QNetworkAccessManager m_network;
    QTcpServer m_listener;
    QTimer m_deadline;
    QTimer m_syncTimer;
    QPointer<QNetworkReply> m_active;
    QByteArray m_clientId, m_clientSecret, m_verifier, m_nonce;
    QByteArray m_access, m_refresh, m_passphrase;
    QDateTime m_expiry;
    QString m_account, m_subject, m_status;
    QVariantList m_backups;
    bool m_busy = false;
    bool m_conflict = false;
    bool m_automatic = false;
    bool m_editorOpen = false;
#ifdef Q_OS_ANDROID
    void authorizeAndroid(bool interactive, std::function<void()> ready = {});
    std::function<void()> m_afterAuthorization;
    int m_authorization = 0;
#endif
};
