#pragma once
#include <QObject>
#include <QVariantMap>
#include <QThread>
class Backend;
class SyncWorker;

class LocalSync : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap state READ state NOTIFY changed)
    Q_PROPERTY(QStringList addresses READ addresses NOTIFY changed)
    Q_PROPERTY(bool canScan READ canScan CONSTANT)
public:
    explicit LocalSync(Backend *backend,QObject *parent=nullptr,bool allowLoopback=false);
    ~LocalSync() override;
    QVariantMap state() const {return m_state;}
    QStringList addresses() const;
    bool canScan() const;
    Q_INVOKABLE void host(const QString &address);
    Q_INVOKABLE void pair(const QString &code);
    Q_INVOKABLE void resume();
    Q_INVOKABLE void pause();
    Q_INVOKABLE void forget();
    Q_INVOKABLE void approve(bool accept);
    Q_INVOKABLE void resolve(bool remote);
    Q_INVOKABLE void syncNow();
    Q_INVOKABLE void scan();
    Q_INVOKABLE void copyCode();
    static QJsonObject parsePairing(const QString &code,bool allowLoopback=false);
signals:
    void changed();
private:
    Backend *m_backend;
    QThread m_thread;
    SyncWorker *m_worker;
    QVariantMap m_state;
    bool m_allowLoopback=false,m_applying=false;
};
