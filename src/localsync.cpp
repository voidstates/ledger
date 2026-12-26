#include "localsync.h"
#include "backend.h"
#include "syncstore.h"
#include "qrcodegen.hpp"
#include <QClipboard>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileSystemWatcher>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QNetworkInterface>
#include <QPointer>
#include <QRegularExpression>
#include <QSslCertificate>
#include <QSslConfiguration>
#include <QSslKey>
#include <QSslServer>
#include <QSslSocket>
#include <QTimer>
#include <QUuid>
#include <QtEndian>
#include <openssl/crypto.h>
#include <openssl/evp.h>
#include <openssl/pem.h>
#include <openssl/rand.h>
#include <openssl/x509.h>
#ifdef Q_OS_ANDROID
#include <QJniEnvironment>
#include <QJniObject>
#include <QCoreApplication>
#endif

namespace {
constexpr int maxFrame=64000000;
bool localAddress(const QHostAddress &a,bool loopback) {
    if(a.protocol()!=QAbstractSocket::IPv4Protocol) return false;
    const quint32 ip=a.toIPv4Address();
    return (loopback && a.isLoopback()) || (ip>>24)==10 || (ip>>20)==0xac1 || (ip>>16)==0xc0a8 || (ip>>16)==0xa9fe;
}
QString randomToken() {
    QByteArray bytes(32,Qt::Uninitialized);
    if(RAND_bytes(reinterpret_cast<unsigned char *>(bytes.data()),bytes.size())!=1) return {};
    return QString::fromLatin1(bytes.toBase64(QByteArray::Base64UrlEncoding|QByteArray::OmitTrailingEquals));
}
bool equalSecret(const QString &a,const QString &b) {
    const auto x=a.toLatin1(),y=b.toLatin1();
    return x.size()==43 && y.size()==43 && CRYPTO_memcmp(x.constData(),y.constData(),43)==0;
}
QByteArray digest(const QJsonObject &o) {
    return QCryptographicHash::hash(QJsonDocument(o).toJson(QJsonDocument::Compact),QCryptographicHash::Sha256).toHex();
}
QString fingerprint(const QSslCertificate &c) {return QString::fromLatin1(c.digest(QCryptographicHash::Sha256).toHex());}
bool pinned(QSslSocket *s,const QString &pin) {
    const auto c=s->peerCertificate();const auto now=QDateTime::currentDateTimeUtc();
    return !c.isNull() && fingerprint(c)==pin && c.effectiveDate()<=now && c.expiryDate()>now;
}
QString qrSvg(const QString &code) {
    if(code.isEmpty()) return {};
    try {
        const auto qr=qrcodegen::QrCode::encodeText(code.toUtf8().constData(),qrcodegen::QrCode::Ecc::MEDIUM);
        QString path;path.reserve(qr.getSize()*qr.getSize()*9);
        for(int y=0;y<qr.getSize();++y) for(int x=0;x<qr.getSize();++x)
            if(qr.getModule(x,y)) path+=QString("M%1,%2h1v1h-1z").arg(x+4).arg(y+4);
        const QString svg=QString("<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 %1 %1'><path fill='white' d='M0 0h%1v%1H0z'/><path fill='#16161a' d='%2'/></svg>").arg(qr.getSize()+8).arg(path);
        return "data:image/svg+xml;base64,"+QString::fromLatin1(svg.toUtf8().toBase64());
    } catch(const std::exception &) {return {};}
}
bool identity(const QString &dir,QSslCertificate *cert,QSslKey *key) {
    QFile cf(dir+"/certificate.pem"),kf(dir+"/private-key.pem");
    if(cf.exists() || kf.exists()) {
        if(!cf.open(QIODevice::ReadOnly) || cf.size()>65536 || !kf.open(QIODevice::ReadOnly) || kf.size()>65536) return false;
        *cert=QSslCertificate(cf.readAll());*key=QSslKey(kf.readAll(),QSsl::Ec);
        return !cert->isNull() && !key->isNull() && cert->expiryDate()>QDateTime::currentDateTimeUtc();
    }
    // Use OpenSSL's established key generation and X.509 implementation.
    EVP_PKEY_CTX *ctx=EVP_PKEY_CTX_new_id(EVP_PKEY_EC,nullptr);
    EVP_PKEY *pkey=nullptr;X509 *x=nullptr;BIO *cb=nullptr,*kb=nullptr;
    bool ok=ctx && EVP_PKEY_keygen_init(ctx)>0 && EVP_PKEY_CTX_set_ec_paramgen_curve_nid(ctx,NID_X9_62_prime256v1)>0 && EVP_PKEY_keygen(ctx,&pkey)>0;
    if(ok) {x=X509_new();ok=x;}
    if(ok) {
        unsigned char serial[16];ok=RAND_bytes(serial,sizeof serial)==1;
        if(ok) {BIGNUM *bn=BN_bin2bn(serial,sizeof serial,nullptr);ASN1_INTEGER *n=bn?BN_to_ASN1_INTEGER(bn,nullptr):nullptr;
            ok=n && X509_set_serialNumber(x,n)==1;ASN1_INTEGER_free(n);BN_free(bn);}
    }
    if(ok) {
        auto *name=X509_NAME_new();
        ok=name && X509_set_version(x,2)==1 && X509_gmtime_adj(X509_getm_notBefore(x),-300) &&
           X509_gmtime_adj(X509_getm_notAfter(x),60L*60*24*365*5) && X509_set_pubkey(x,pkey)==1 &&
           X509_NAME_add_entry_by_txt(name,"CN",MBSTRING_ASC,reinterpret_cast<const unsigned char *>("ledger.local"),-1,-1,0)==1 &&
           X509_set_subject_name(x,name)==1 && X509_set_issuer_name(x,name)==1 && X509_sign(x,pkey,EVP_sha256())>0;
        X509_NAME_free(name);
    }
    if(ok) {cb=BIO_new(BIO_s_mem());kb=BIO_new(BIO_s_mem());ok=cb&&kb&&PEM_write_bio_X509(cb,x)==1&&PEM_write_bio_PrivateKey(kb,pkey,nullptr,nullptr,0,nullptr,nullptr)==1;}
    if(ok) {
        char *c=nullptr,*k=nullptr;const long cn=BIO_get_mem_data(cb,&c),kn=BIO_get_mem_data(kb,&k);
        const QByteArray cbytes(c,cn),kbytes(k,kn);
        *cert=QSslCertificate(cbytes);*key=QSslKey(kbytes,QSsl::Ec);
        ok=!cert->isNull()&&!key->isNull()&&SyncStore::writePrivate(dir+"/private-key.pem",kbytes)&&SyncStore::writePrivate(dir+"/certificate.pem",cbytes);
    }
    BIO_free(cb);BIO_free(kb);X509_free(x);EVP_PKEY_free(pkey);EVP_PKEY_CTX_free(ctx);
    return ok;
}
}

QJsonObject LocalSync::parsePairing(const QString &code,bool loopback) {
    const QString prefix="ledger-sync://pair/";
    if(!code.startsWith(prefix) || code.size()>4096) return {};
    const auto encoded=code.mid(prefix.size()).toLatin1();
    const auto bytes=QByteArray::fromBase64(encoded,QByteArray::Base64UrlEncoding|QByteArray::AbortOnBase64DecodingErrors);
    const auto doc=QJsonDocument::fromJson(bytes);
    if(!doc.isObject()) return {};
    const auto o=doc.object();const int port=o["port"].toInt();
    static const QRegularExpression token("^[A-Za-z0-9_-]{43}$"),fp("^[a-f0-9]{64}$");
    if(o["v"].toInt()!=1 || !localAddress(QHostAddress(o["host"].toString()),loopback) || port<1 || port>65535 ||
       QUuid(o["id"].toString()).isNull() || !token.match(o["ticket"].toString()).hasMatch() || !fp.match(o["pin"].toString()).hasMatch()) return {};
    return o;
}

class SyncWorker : public QObject {
    Q_OBJECT
public:
    explicit SyncWorker(QString root,bool loopback):m_root(std::move(root)),m_dir(m_root+"/.device-sync"),m_loopback(loopback) {}
    void init() {
        m_debounce=new QTimer(this);m_debounce->setSingleShot(true);m_debounce->setInterval(700);
        connect(m_debounce,&QTimer::timeout,this,&SyncWorker::syncNow);
        m_retry=new QTimer(this);m_retry->setSingleShot(true);m_retry->setInterval(5000);
        connect(m_retry,&QTimer::timeout,this,[this]{if(m_enabled&&!m_host&&!m_socket) connectClient();});
        m_expire=new QTimer(this);m_expire->setSingleShot(true);m_expire->setInterval(10*60*1000);
        connect(m_expire,&QTimer::timeout,this,[this]{m_ticket.clear();publish();});
        m_timeout=new QTimer(this);m_timeout->setSingleShot(true);m_timeout->setInterval(90000);
        connect(m_timeout,&QTimer::timeout,this,[this]{fail(tr("The device did not finish connecting. Try again."));drop();});
        m_watch=new QFileSystemWatcher(this);m_watch->addPath(m_root);m_fileStamp=fileStamp();
        connect(m_watch,&QFileSystemWatcher::directoryChanged,this,[this]{
            const auto stamp=fileStamp();
            if(stamp!=m_fileStamp) {m_fileStamp=stamp;changed();}
        });
        QFile file(m_dir+"/device.json");
        if(file.open(QIODevice::ReadOnly) && file.size()<65536) m_config=QJsonDocument::fromJson(file.readAll()).object();
        if(QUuid(m_config["id"].toString()).isNull()) m_config["id"]=QUuid::createUuid().toString(QUuid::WithoutBraces);
        m_host=m_config["role"]=="host";
        publish();
        // Explicit opt-in is persisted. No listener exists before pairing is enabled.
        if(m_config["enabled"].toBool()) resume();
    }
    void changed() {if(m_enabled&&m_authenticated) m_debounce->start();}
    void host(const QString &address) {
        if(!localAddress(QHostAddress(address),m_loopback)) {fail(tr("Choose a local IPv4 address on your Wi-Fi or hotspot."));return;}
        if(!m_config["peer"].toString().isEmpty() && !m_host) {fail(tr("Unpair this device before changing its role."));return;}
        pauseTransport();m_host=true;m_config["role"]="host";m_config["address"]=address;
        if(!prepare()) return;
        if(!identity(m_dir,&m_cert,&m_key)) {fail(tr("Could not create the local TLS identity. Check folder permissions and certificate dates."));return;}
        m_server=new QSslServer(this);
        auto tls=QSslConfiguration::defaultConfiguration();tls.setProtocol(QSsl::TlsV1_2OrLater);
        tls.setLocalCertificate(m_cert);tls.setPrivateKey(m_key);tls.setPeerVerifyMode(QSslSocket::VerifyNone);
        connect(m_server,&QSslServer::errorOccurred,this,[this](QSslSocket *,QAbstractSocket::SocketError){fail(tr("The local TLS handshake failed. Check device clocks and TLS support."));});
        m_server->setSslConfiguration(tls);m_server->setHandshakeTimeout(10000);m_server->setMaxPendingConnections(2);
        // Reject extra connections before spending time on another TLS handshake.
        connect(m_server,&QSslServer::startedEncryptionHandshake,this,[this](QSslSocket *s){if(qEnvironmentVariableIsSet("LEDGER_SYNC_DEBUG")) qInfo()<<"TLS server handshake"<<s->state();if(m_socket || !localAddress(s->peerAddress(),m_loopback)) s->abort();});
        connect(m_server,&QSslServer::pendingConnectionAvailable,this,[this]{
            if(qEnvironmentVariableIsSet("LEDGER_SYNC_DEBUG")) qInfo()<<"TLS server new connection";
            while(m_server&&m_server->hasPendingConnections()) {
                auto *s=qobject_cast<QSslSocket *>(m_server->nextPendingConnection());
                if(!s) continue;
                if(m_socket || !localAddress(s->peerAddress(),m_loopback)) {s->abort();s->deleteLater();continue;}
                attach(s);m_timeout->start();
            }
        });
        const int savedPort=m_config["port"].toInt();
        if(!m_server->listen(QHostAddress(address),savedPort>0?savedPort:0)) {
            m_server->deleteLater();m_server=nullptr;fail(tr("Could not listen on the local network. Check the address, port, and firewall."));return;
        }
        m_config["port"]=m_server->serverPort();m_config["enabled"]=true;m_enabled=true;
        if(m_config["peer"].toString().isEmpty()) {m_ticket=randomToken();m_expire->start();}
        if(m_ticket.isEmpty() && m_config["peer"].toString().isEmpty()) {fail(tr("Could not create a pairing secret."));pause();return;}
        if(!saveConfig()) {pauseTransport();return;}
        m_error.clear();m_status=tr("Ready on the local network");publish();
    }
    void pair(const QString &code) {
        const auto offer=LocalSync::parsePairing(code,m_loopback);
        if(offer.isEmpty()) {fail(tr("This is not a valid Ledger local pairing code."));return;}
        if(!m_config["peer"].toString().isEmpty()) {fail(tr("Unpair the current device before pairing another."));return;}
        if(offer["id"]==m_config["id"]) {fail(tr("Scan this code with your other device."));return;}
        pauseTransport();if(!prepare()) return;
        m_host=false;m_offer=offer;m_config["role"]="client";m_enabled=true;
        connectClient();
    }
    void resume() {
        if(m_enabled && (m_socket||m_server)) return;
        if(m_config["role"]=="host") host(m_config["address"].toString());
        else if(!m_config["peer"].toString().isEmpty()) {
            m_host=false;m_enabled=true;m_config["enabled"]=true;
            if(saveConfig()) connectClient();
        } else publish();
    }
    void pause() {pauseTransport();m_config["enabled"]=false;saveConfig();m_status=tr("Local sync is paused");publish();}
    void forget() {
        pauseTransport();
        const auto id=m_config["id"];m_config=QJsonObject{{"id",id}};m_offer={};m_base={};
        if(!prepare() || !saveBase({}) || !saveConfig()) {publish();return;}
        for(const auto &name:QStringList{"certificate.pem","private-key.pem"}) {
            QFile f(m_dir+"/"+name);
            if(f.exists() && !f.remove()) {fail(tr("Could not remove the old TLS identity. Check private folder permissions."));return;}
        }
        m_cert=QSslCertificate();m_key=QSslKey();
        m_error.clear();m_status=tr("Device unpaired. Your financial data is unchanged.");publish();
    }
    void approve(bool accept) {
        if(m_approval.isEmpty() || !m_socket) return;
        if(!accept) {m_approval.clear();drop();m_status=tr("Pairing declined. Generate a new QR code to try again.");publish();return;}
        const auto secret=randomToken();
        if(secret.isEmpty()) {fail(tr("Could not create a pairing secret."));drop();return;}
        m_config["peer"]=m_approval;m_config["secret"]=secret;m_approval.clear();
        if(!saveConfig()) {drop();return;}
        m_authenticated=true;m_timeout->stop();
        send({{"type","welcome"},{"secret",secret},{"id",m_config["id"]}});
        m_status=tr("Paired securely. Preparing sync…");publish();
    }
    void resolve(bool remote) {
        if(m_conflicts.isEmpty() || !m_socket || !m_authenticated) return;
        QStringList ignored;
        const auto merged=SyncStore::merge(m_base,m_local,m_remote,&ignored,remote);
        m_conflicts.clear();beginApply(m_local,merged);publish();
    }
    void syncNow() {
        if(!m_enabled) return;
        if(!m_socket || !m_authenticated) {if(!m_host&&!m_socket) connectClient();return;}
        if(m_syncing) {m_dirty=true;return;}
        m_error.clear();
        if(m_host) {m_syncing=true;m_status=tr("Syncing saved workspaces…");m_timeout->start();send({{"type","request"}});}
        else send({{"type","dirty"}});
        publish();
    }
    void applyNow(bool allowed,const QString &active) {
        if(!m_applyPending) return;
        m_applyPending=false;
        QString error;
        const bool ok=allowed && m_enabled && m_authenticated && m_socket && SyncStore::apply(m_root,active,m_expected,m_incoming,&error);
        emit applied(readActive(active));
        if(!ok) {
            fail(error.isEmpty()?tr("Ledger is busy. Please retry sync."):error);
            if(m_socket) send({{"type","failed"}});
            resetSync();return;
        }
        const auto completed=m_incoming;
        if(!m_socket) {resetSync();return;}
        if(m_host) {
            m_candidate=completed;
            send({{"type","apply"},{"expected",QString::fromLatin1(digest(m_remote))},{"data",completed}});
            m_timeout->start();
        } else {
            if(!saveBase(completed)) {drop();return;}
            send({{"type","ack"},{"digest",QString::fromLatin1(digest(completed))}});
            finish();
        }
    }
    QJsonObject readActive(const QString &active) {
        QFile f(m_root+"/"+active+".json");
        if(!f.open(QIODevice::ReadOnly) || f.size()>10000000) return {};
        const auto doc=QJsonDocument::fromJson(f.readAll());QString error;
        return doc.isObject() && Backend::validate(doc.object(),&error)?doc.object():QJsonObject();
    }
    void shutdown() {pauseTransport();}
signals:
    void state(const QVariantMap &value);
    void applyRequested();
    void applied(const QJsonObject &document);
private:
    QString m_root,m_dir,m_ticket,m_error,m_status,m_approval;
    bool m_loopback=false,m_host=false,m_enabled=false,m_authenticated=false,m_syncing=false,m_dirty=false,m_applyPending=false;
    QJsonObject m_config,m_offer,m_base,m_local,m_remote,m_expected,m_incoming,m_candidate;
    QStringList m_conflicts;
    QSslCertificate m_cert;QSslKey m_key;
    QSslServer *m_server=nullptr;QPointer<QSslSocket> m_socket;
    QTimer *m_debounce=nullptr,*m_retry=nullptr,*m_expire=nullptr,*m_timeout=nullptr;
    QFileSystemWatcher *m_watch=nullptr;
    QByteArray m_buffer,m_fileStamp;
    QByteArray fileStamp() const {
        QByteArray stamp;
        for(const auto &f:QDir(m_root).entryInfoList({"*.json"},QDir::Files))
            stamp+=f.fileName().toUtf8()+QByteArray::number(f.size())+QByteArray::number(f.lastModified().toMSecsSinceEpoch());
        return stamp;
    }
    quint32 m_frameSize=0;
    bool prepare() {
        if(!QSslSocket::supportsSsl()) {fail(tr("TLS is unavailable. Reinstall Ledger with its OpenSSL libraries."));return false;}
        if(!QDir().mkpath(m_dir) || !QFile::setPermissions(m_dir,QFile::ReadOwner|QFile::WriteOwner|QFile::ExeOwner)) {
            fail(tr("Could not create private device pairing storage."));return false;
        }
        QFile base(m_dir+"/baseline.json");
        if(base.exists()) {
            if(!base.open(QIODevice::ReadOnly) || base.size()>SyncStore::maxBundle*2) {fail(tr("Could not read the sync baseline. Unpair and pair again to review your data."));return false;}
            const auto d=QJsonDocument::fromJson(base.readAll());
            if(!d.isObject()) {fail(tr("Could not read the sync baseline. Unpair and pair again to review your data."));return false;}
            m_base=d.object();
        }
        return true;
    }
    bool saveConfig() {
        if(!QDir(m_dir).exists() && m_config["role"].isUndefined()) return true;
        if(!SyncStore::writePrivate(m_dir+"/device.json",QJsonDocument(m_config).toJson())) {fail(tr("Could not save private pairing settings."));return false;}
        return true;
    }
    bool saveBase(const QJsonObject &base) {
        if(!SyncStore::writePrivate(m_dir+"/baseline.json",QJsonDocument(base).toJson(QJsonDocument::Compact))) {
            fail(tr("Could not save the sync baseline. Recovery copies are available."));return false;
        }
        m_base=base;return true;
    }
    void publish() {
        QString code;
        if(m_enabled&&m_host&&!m_ticket.isEmpty()&&m_server) {
            QJsonObject o{{"v",1},{"host",m_config["address"]},{"port",m_server->serverPort()},
                          {"id",m_config["id"]},{"pin",fingerprint(m_cert)},{"ticket",m_ticket}};
            code="ledger-sync://pair/"+QString::fromLatin1(QJsonDocument(o).toJson(QJsonDocument::Compact).toBase64(QByteArray::Base64UrlEncoding|QByteArray::OmitTrailingEquals));
        }
        emit state({{"enabled",m_enabled},{"paired",!m_config["peer"].toString().isEmpty()},
                    {"connected",m_authenticated&&bool(m_socket)},{"busy",m_syncing},{"host",m_host},
                    {"status",m_status.isEmpty()?tr("Local sync is off"):m_status},{"error",m_error},
                    {"code",code},{"qr",qrSvg(code.isEmpty()?QString():code)},
                    {"approval",m_approval},{"conflicts",m_conflicts},{"lastSync",m_config["lastSync"] .toString()},
                    {"address",m_config["address"].toString()},{"port",m_config["port"].toInt()},{"peer",m_config["peer"].toString()}});
    }
    void fail(const QString &error) {m_error=error;publish();}
    void resetSync() {m_syncing=false;m_conflicts.clear();m_timeout->stop();m_candidate={};publish();}
    void drop() {if(m_socket) m_socket->abort();}
    void pauseTransport() {
        m_enabled=false;m_ticket.clear();m_expire->stop();m_retry->stop();m_debounce->stop();m_timeout->stop();
        if(m_server) {m_server->close();m_server->deleteLater();m_server=nullptr;}
        if(m_socket) {auto *s=m_socket.data();m_socket=nullptr;s->disconnect(this);s->abort();s->deleteLater();}
        m_authenticated=false;m_syncing=false;m_candidate={};m_dirty=false;m_approval.clear();m_conflicts.clear();m_buffer.clear();m_frameSize=0;
    }
    void attach(QSslSocket *socket) {
        m_socket=socket;m_buffer.clear();m_frameSize=0;m_authenticated=false;
        connect(socket,&QSslSocket::stateChanged,this,[](QAbstractSocket::SocketState state){if(qEnvironmentVariableIsSet("LEDGER_SYNC_DEBUG")) qInfo()<<"TLS socket state"<<state;});
        socket->setReadBufferSize(maxFrame+4);
        if(socket->bytesAvailable()) QTimer::singleShot(0,this,[this,socket]{if(m_socket==socket) receive();});
        connect(socket,&QSslSocket::readyRead,this,[this,socket]{if(m_socket==socket) receive();});
        connect(socket,&QSslSocket::errorOccurred,this,[this,socket](QAbstractSocket::SocketError){if(m_socket==socket) fail(tr("Local connection failed. Check Wi-Fi, hotspot, and firewall settings."));});
        connect(socket,&QSslSocket::disconnected,this,[this,socket]{
            if(m_socket==socket) {
                m_socket=nullptr;m_authenticated=false;m_approval.clear();m_candidate={};m_syncing=false;m_conflicts.clear();m_timeout->stop();
                m_buffer.clear();m_frameSize=0;m_status=tr("Waiting for the other device on your local network");publish();
                if(m_enabled&&!m_host&&!m_config["peer"].toString().isEmpty()) m_retry->start();
            }
            socket->deleteLater();
        });
    }
    void connectClient() {
        if(!m_enabled || m_socket) return;
        if(!prepare()) return;
        const bool paired=!m_config["peer"].toString().isEmpty();
        const auto host=paired?m_config["address"].toString():m_offer["host"].toString();
        const int port=paired?m_config["port"].toInt():m_offer["port"].toInt();
        const auto pin=paired?m_config["pin"].toString():m_offer["pin"].toString();
        if(!localAddress(QHostAddress(host),m_loopback)||port<1||port>65535||pin.size()!=64) {fail(tr("The saved local address is invalid. Unpair and scan a new QR code."));return;}
        auto *socket=new QSslSocket(this);attach(socket);
        socket->setProtocol(QSsl::TlsV1_2OrLater);socket->setPeerVerifyMode(QSslSocket::VerifyPeer);socket->setPeerVerifyName("ledger.local");
        connect(socket,&QSslSocket::sslErrors,this,[socket,pin](const QList<QSslError> &errors){
            if(qEnvironmentVariableIsSet("LEDGER_SYNC_DEBUG")) qInfo()<<"TLS verification"<<errors;
            if(!pinned(socket,pin)) {socket->abort();return;}
            for(const auto &e:errors) if(e.error()!=QSslError::SelfSignedCertificate && e.error()!=QSslError::HostNameMismatch) {socket->abort();return;}
            socket->ignoreSslErrors(errors);
        });
        connect(socket,&QSslSocket::encrypted,this,[this,socket,pin,paired]{
            if(qEnvironmentVariableIsSet("LEDGER_SYNC_DEBUG")) qInfo()<<"TLS client encrypted";
            if(m_socket!=socket) return;
            if(!pinned(socket,pin)) {fail(tr("The desktop identity changed. Unpair and scan its new QR code."));drop();return;}
            send({{"type","hello"},{"v",1},{"id",m_config["id"]},{"secret",paired?m_config["secret"]:QJsonValue()},
                  {"ticket",paired?QJsonValue():m_offer["ticket"]}});
        });
        m_status=tr("Connecting securely to your local device…");m_timeout->start();publish();
        socket->connectToHostEncrypted(host,quint16(port));
    }
    void send(const QJsonObject &o) {
        if(!m_socket || !m_socket->isEncrypted()) return;
        const auto bytes=QJsonDocument(o).toJson(QJsonDocument::Compact);
        if(bytes.size()>maxFrame) {fail(tr("Sync data exceeds the transfer limit."));drop();return;}
        QByteArray frame(4,Qt::Uninitialized);qToBigEndian<quint32>(bytes.size(),frame.data());frame+=bytes;
        if(m_socket->bytesToWrite()>maxFrame*2 || m_socket->write(frame)!=frame.size()) {fail(tr("Could not send sync data."));drop();}
    }
    void receive() {
        if(!m_socket) return;
        const int limit=m_authenticated?maxFrame:16384;
        if(m_buffer.size()+m_socket->bytesAvailable()>limit+4) {fail(tr("The peer sent an oversized sync message."));drop();return;}
        m_buffer+=m_socket->readAll();
        while(m_socket) {
            if(!m_frameSize) {
                if(m_buffer.size()<4) return;
                m_frameSize=qFromBigEndian<quint32>(m_buffer.constData());m_buffer.remove(0,4);
                if(!m_frameSize || m_frameSize>quint32(m_authenticated?maxFrame:16384)) {fail(tr("The peer sent an oversized sync message."));drop();return;}
            }
            if(m_buffer.size()<m_frameSize) return;
            const auto bytes=m_buffer.left(m_frameSize);m_buffer.remove(0,m_frameSize);m_frameSize=0;
            QJsonParseError e;const auto doc=QJsonDocument::fromJson(bytes,&e);
            if(e.error!=QJsonParseError::NoError || !doc.isObject()) {fail(tr("The peer sent an invalid sync message."));drop();return;}
            message(doc.object());
        }
    }
    QJsonObject snapshot() {
        QString error;const auto data=SyncStore::read(m_root,&error);
        if(!error.isEmpty()) {fail(error);drop();return {};}
        return data;
    }
    void beginApply(const QJsonObject &expected,const QJsonObject &incoming) {
        QString error;
        if(!SyncStore::validate(incoming,&error)) {fail(error);resetSync();return;}
        m_expected=expected;m_incoming=incoming;m_applyPending=true;m_syncing=true;
        m_status=tr("Saving with recovery backups…");publish();emit applyRequested();
    }
    void finish() {
        m_config["lastSync"]=QDateTime::currentDateTimeUtc().toString(Qt::ISODate);saveConfig();
        m_status=tr("All saved workspaces are synced");m_error.clear();m_syncing=false;m_conflicts.clear();m_timeout->stop();publish();
        if(m_dirty) {m_dirty=false;m_debounce->start();}
    }
    void message(const QJsonObject &o) {
        const QString type=o["type"].toString();
        if(qEnvironmentVariableIsSet("LEDGER_SYNC_DEBUG")) qInfo()<<"Sync message"<<type;
        if(!m_authenticated) {
            if(m_host && type=="hello" && o["v"].toInt()==1 && !QUuid(o["id"].toString()).isNull() && m_approval.isEmpty()) {
                const auto peer=o["id"].toString();
                if(peer==m_config["id"].toString()) {drop();return;}
                if(!m_config["peer"].toString().isEmpty()) {
                    if(peer!=m_config["peer"].toString() || !equalSecret(o["secret"].toString(),m_config["secret"].toString())) {drop();return;}
                    m_authenticated=true;m_timeout->stop();send({{"type","ready"}});publish();return;
                }
                if(m_expire->isActive()&&!m_ticket.isEmpty()&&equalSecret(o["ticket"].toString(),m_ticket)) {
                    m_ticket.clear();m_expire->stop();m_approval=peer;m_status=tr("Approve pairing on this desktop");publish();return;
                }
            } else if(!m_host && (type=="welcome"||type=="ready")) {
                if(type=="welcome") {
                    const auto secret=o["secret"].toString();
                    if(secret.size()!=43 || o["id"]!=m_offer["id"]) {drop();return;}
                    m_config["peer"]=o["id"];m_config["secret"]=secret;m_config["address"]=m_offer["host"];
                    m_config["port"]=m_offer["port"];m_config["pin"]=m_offer["pin"];m_config["enabled"]=true;
                    if(!saveConfig()) {drop();return;}m_offer={};
                } else if(m_config["peer"].toString().isEmpty()) {drop();return;}
                m_authenticated=true;m_timeout->stop();m_error.clear();m_status=tr("Paired securely. Preparing sync…");publish();
                send({{"type","dirty"}});return;
            }
            drop();return;
        }
        if(m_host && type=="dirty") {changed();return;}
        if(!m_host && type=="request" && !m_applyPending) {
            const auto data=snapshot();if(data.isEmpty()) return;
            send({{"type","snapshot"},{"data",data}});return;
        }
        if(m_host && type=="snapshot" && m_syncing && m_conflicts.isEmpty() && !m_applyPending && m_candidate.isEmpty()) {
            QString error;const auto remote=o["data"].toObject();
            if(!SyncStore::validate(remote,&error)) {fail(error);drop();return;}
            m_remote=remote;m_local=snapshot();if(m_local.isEmpty()) return;
            const auto merged=SyncStore::merge(m_base,m_local,m_remote,&m_conflicts);
            m_timeout->stop();
            if(!m_conflicts.isEmpty()) {m_status=tr("Review conflicting changes on the desktop");publish();send({{"type","review"}});}
            else beginApply(m_local,merged);
            return;
        }
        if(!m_host && type=="review") {m_status=tr("Review conflicting changes on the desktop");m_timeout->stop();publish();return;}
        if(!m_host && type=="apply" && !m_applyPending) {
            QString error;const auto incoming=o["data"].toObject();
            if(!SyncStore::validate(incoming,&error)) {fail(error);drop();return;}
            const auto local=snapshot();if(local.isEmpty()) return;
            if(QString::fromLatin1(digest(local))!=o["expected"].toString()) {send({{"type","retry"}});m_status=tr("New edits detected. Retrying sync…");publish();return;}
            beginApply(local,incoming);return;
        }
        if(m_host && type=="ack" && !m_candidate.isEmpty()) {
            if(o["digest"].toString()!=QString::fromLatin1(digest(m_candidate))) {drop();return;}
            if(!saveBase(m_candidate)) {drop();return;}
            m_candidate={};finish();send({{"type","done"}});return;
        }
        if(!m_host && type=="done") {finish();return;}
        if(type=="failed") {resetSync();fail(tr("Sync stopped on the other device. Check its error and retry."));return;}
        if(type=="retry") {resetSync();m_dirty=false;m_debounce->start();return;}
        fail(tr("The peer sent an unexpected sync message."));drop();
    }
};

LocalSync::LocalSync(Backend *backend,QObject *parent,bool loopback):QObject(parent),m_backend(backend),m_worker(new SyncWorker(backend->location(),loopback)),m_allowLoopback(loopback) {
    m_state={{"enabled",false},{"paired",false},{"connected",false},{"busy",false},{"host",false},
             {"status",tr("Local sync is off")},{"error",QString()},{"code",QString()},{"qr",QString()},
             {"approval",QString()},{"conflicts",QStringList()},{"lastSync",QString()},{"address",QString()},{"port",0},{"peer",QString()}};
    m_worker->moveToThread(&m_thread);
    connect(&m_thread,&QThread::started,m_worker,&SyncWorker::init);
    connect(&m_thread,&QThread::finished,m_worker,&QObject::deleteLater);
    connect(m_worker,&SyncWorker::state,this,[this](const QVariantMap &s){m_state=s;emit changed();});
    connect(backend,&Backend::workspaceCommitted,m_worker,&SyncWorker::changed,Qt::QueuedConnection);
    connect(m_worker,&SyncWorker::applyRequested,this,[this]{
        m_applying=m_backend->beginSync();const bool allowed=m_applying;const auto active=m_backend->workspace();
        QMetaObject::invokeMethod(m_worker,[this,allowed,active]{m_worker->applyNow(allowed,active);},Qt::QueuedConnection);
    });
    connect(m_worker,&SyncWorker::applied,this,[this](const QJsonObject &doc){if(m_applying) {m_backend->finishSync(doc);m_applying=false;}});
    m_thread.setObjectName("Ledger local sync");m_thread.start();
}
LocalSync::~LocalSync() {
    QJsonObject document;
    const auto active=m_backend->workspace();
    QMetaObject::invokeMethod(m_worker,[this,&document,active]{
        m_worker->shutdown();
        if(m_applying) document=m_worker->readActive(active);
    },Qt::BlockingQueuedConnection);
    m_thread.quit();m_thread.wait();
    if(m_applying) m_backend->finishSync(document);
}
QStringList LocalSync::addresses() const {
    QStringList list;
    for(const auto &interface:QNetworkInterface::allInterfaces()) {
        if(!interface.flags().testFlag(QNetworkInterface::IsUp) || !interface.flags().testFlag(QNetworkInterface::IsRunning)) continue;
        for(const auto &entry:interface.addressEntries()) if(localAddress(entry.ip(),m_allowLoopback)) list<<entry.ip().toString();
    }
    list.removeDuplicates();return list;
}
bool LocalSync::canScan() const {
#ifdef Q_OS_ANDROID
    return true;
#else
    return false;
#endif
}
void LocalSync::host(const QString &address) {QMetaObject::invokeMethod(m_worker,[this,address]{m_worker->host(address);},Qt::QueuedConnection);}
void LocalSync::pair(const QString &code) {QMetaObject::invokeMethod(m_worker,[this,code]{m_worker->pair(code.trimmed());},Qt::QueuedConnection);}
void LocalSync::resume() {QMetaObject::invokeMethod(m_worker,&SyncWorker::resume,Qt::QueuedConnection);}
void LocalSync::pause() {QMetaObject::invokeMethod(m_worker,&SyncWorker::pause,Qt::QueuedConnection);}
void LocalSync::forget() {QMetaObject::invokeMethod(m_worker,&SyncWorker::forget,Qt::QueuedConnection);}
void LocalSync::approve(bool accept) {QMetaObject::invokeMethod(m_worker,[this,accept]{m_worker->approve(accept);},Qt::QueuedConnection);}
void LocalSync::resolve(bool remote) {QMetaObject::invokeMethod(m_worker,[this,remote]{m_worker->resolve(remote);},Qt::QueuedConnection);}
void LocalSync::syncNow() {QMetaObject::invokeMethod(m_worker,&SyncWorker::syncNow,Qt::QueuedConnection);}
void LocalSync::copyCode() {QGuiApplication::clipboard()->setText(m_state["code"].toString());}
#ifdef Q_OS_ANDROID
namespace {
QPointer<LocalSync> scanning;
void scanned(JNIEnv *env,jclass,jstring text) {
    const QString result=text?QJniObject(text).toString():QString();Q_UNUSED(env);
    QMetaObject::invokeMethod(qApp,[result]{if(scanning && !result.isEmpty()) scanning->pair(result);scanning=nullptr;},Qt::QueuedConnection);
}
}
#endif
void LocalSync::scan() {
#ifdef Q_OS_ANDROID
    scanning=this;
    QJniEnvironment env;
    const JNINativeMethod methods[]={{const_cast<char *>("onPairingScan"),const_cast<char *>("(Ljava/lang/String;)V"),reinterpret_cast<void *>(scanned)}};
    if(!env.registerNativeMethods("com/voidstates/ledger/bento/LedgerActivity",methods,1)) {
        m_state["error"]=tr("Could not open the camera scanner. Paste the pairing code instead.");emit changed();return;
    }
    const auto activity=QNativeInterface::QAndroidApplication::context();
    activity.callMethod<void>("startPairingScan","(Ljava/lang/String;)V",QJniObject::fromString(tr("Scan the QR code shown by Ledger on your desktop")).object<jstring>());
#endif
}
#include "localsync.moc"
