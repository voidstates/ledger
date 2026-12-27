#include "syncstore.h"
#include "backend.h"
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QLockFile>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QUuid>
#include <memory>
#include <vector>

namespace SyncStore {
bool validName(const QString &name) {
    return QRegularExpression("^[\\p{L}\\p{N} _-]{1,40}$").match(name).hasMatch();
}
bool validate(const QJsonObject &bundle, QString *error) {
    if(bundle.isEmpty() || bundle.size()>100) { *error=QObject::tr("Sync requires 1–100 valid workspaces."); return false; }
    QSet<QString> names;
    for(auto it=bundle.begin();it!=bundle.end();++it) {
        const auto folded=it.key().normalized(QString::NormalizationForm_C).toCaseFolded();
        if(names.contains(folded)) {*error=QObject::tr("Workspace names must be unique ignoring letter case for device sync.");return false;}
        names.insert(folded);
        if(!validName(it.key()) || !it->isObject() ||
           QJsonDocument(it->toObject()).toJson().size()>10000000 || !Backend::validate(it->toObject(),error)) {
            if(error->isEmpty()) *error=QObject::tr("Invalid sync data. Your files were preserved.");
            return false;
        }
    }
    if(QJsonDocument(bundle).toJson(QJsonDocument::Compact).size()>maxBundle) {
        *error=QObject::tr("Sync data exceeds the 50 MB limit."); return false;
    }
    return true;
}
QJsonObject read(const QString &root, QString *error) {
    QJsonObject bundle;
    const auto files=QDir(root).entryInfoList({"*.json"},QDir::Files);
    qint64 size=0;
    for(const auto &info:files) {
        size+=info.size();
        QFile f(info.filePath());
        if(info.isSymLink() || info.size()>10000000 || size>maxBundle || !f.open(QIODevice::ReadOnly)) {
            *error=QObject::tr("Could not read sync data. Check workspace files and permissions."); return {};
        }
        QJsonParseError parse;
        const auto doc=QJsonDocument::fromJson(f.readAll(),&parse);
        if(parse.error!=QJsonParseError::NoError || !doc.isObject()) {
            *error=QObject::tr("Invalid sync data. Your files were preserved."); return {};
        }
        bundle[info.completeBaseName()]=doc.object();
    }
    if(!validate(bundle,error)) return {};
    return bundle;
}
QJsonObject merge(const QJsonObject &base,const QJsonObject &local,const QJsonObject &remote,QStringList *conflicts,bool preferRemote) {
    QJsonObject result=local;
    for(auto ws=remote.begin();ws!=remote.end();++ws) {
        const QString name=ws.key();
        if(!local.contains(name)) { result[name]=ws.value(); continue; }
        const auto l=local[name].toObject(),r=ws->toObject(),b=base[name].toObject();
        if(l==r || r==b) continue;
        if(l==b) { result[name]=r; continue; }
        QJsonObject merged=l;
        bool conflict=false;
        for(const auto &table:Backend::tables()) {
            QMap<QString,QJsonValue> bm,lm,rm;
            QStringList order;
            auto collect=[&](const QJsonArray &a,QMap<QString,QJsonValue> &map) {
                for(const auto &v:a) {const QString id=v.toObject()["id"].toString();map[id]=v;if(!order.contains(id)) order<<id;}
            };
            collect(b[table].toArray(),bm);collect(l[table].toArray(),lm);collect(r[table].toArray(),rm);
            QJsonArray rows;
            for(const auto &id:order) {
                const auto bv=bm.value(id,QJsonValue::Undefined),lv=lm.value(id,QJsonValue::Undefined),rv=rm.value(id,QJsonValue::Undefined);
                QJsonValue chosen;
                if(lv==rv || rv==bv) chosen=lv;
                else if(lv==bv) chosen=rv;
                else {conflict=true;chosen=preferRemote?rv:lv;}
                if(!chosen.isUndefined()) rows.append(chosen);
            }
            merged[table]=rows;
        }
        QString error;
        // A deletion on one device can invalidate a newly added dependent record.
        // Keep a complete, valid workspace available for explicit conflict review.
        if(!Backend::validate(merged,&error)) {conflict=true;merged=preferRemote?r:l;}
        if(conflict) conflicts->append(name);
        result[name]=merged;
    }
    return result;
}
bool writePrivate(const QString &path,const QByteArray &bytes) {
    QSaveFile f(path);f.setDirectWriteFallback(false);
    if(!f.open(QIODevice::WriteOnly) || !f.setPermissions(QFile::ReadOwner|QFile::WriteOwner) || f.write(bytes)!=bytes.size()) return false;
    return f.commit();
}
bool apply(const QString &root,const QString &active,const QJsonObject &expected,const QJsonObject &incoming,QString *error) {
    if(!validate(incoming,error)) return false;
    // Lock every inactive workspace before checking the optimistic snapshot.
    // The Backend already owns the active workspace lock and pauses its writes.
    std::vector<std::unique_ptr<QLockFile>> locks;
    QStringList names=expected.keys();for(const auto &name:incoming.keys()) if(!names.contains(name)) names<<name;
    names.sort();
    for(const auto &name:names) if(name!=active) {
        auto lock=std::make_unique<QLockFile>(root+"/"+name+".lock");
        if(!lock->tryLock(0)) {*error=QObject::tr("Close other Ledger windows before syncing their workspaces.");return false;}
        locks.push_back(std::move(lock));
    }
    const auto current=read(root,error);
    if(!error->isEmpty()) return false;
    if(current!=expected) {*error=QObject::tr("Data changed during sync. Retry to include your latest edits.");return false;}
    const QString recovery=root+"/.device-sync/recovery/"+QDateTime::currentDateTimeUtc().toString("yyyyMMdd-HHmmss-zzz")+"-"+QUuid::createUuid().toString(QUuid::WithoutBraces);
    if(current!=incoming) {
        if(!QDir().mkpath(recovery)) {*error=QObject::tr("Could not create the sync recovery backup.");return false;}
        QFile::setPermissions(root+"/.device-sync",QFile::ReadOwner|QFile::WriteOwner|QFile::ExeOwner);
        QFile::setPermissions(root+"/.device-sync/recovery",QFile::ReadOwner|QFile::WriteOwner|QFile::ExeOwner);
        QFile::setPermissions(recovery,QFile::ReadOwner|QFile::WriteOwner|QFile::ExeOwner);
        // Back up every original before the first replacement. A later I/O error
        // leaves individually atomic files and the full pre-sync recovery set.
        for(auto it=current.begin();it!=current.end();++it)
            if(!writePrivate(recovery+"/"+it.key()+".json",QJsonDocument(it->toObject()).toJson())) {
                *error=QObject::tr("Could not create the sync recovery backup.");return false;
            }
    }
    for(auto it=incoming.begin();it!=incoming.end();++it) {
        if(current[it.key()]==it.value()) continue;
        QSaveFile f(root+"/"+it.key()+".json");f.setDirectWriteFallback(false);
        const auto bytes=QJsonDocument(it->toObject()).toJson();
        if(!f.open(QIODevice::WriteOnly) || f.write(bytes)!=bytes.size() || !f.commit()) {
            *error=QObject::tr("Sync could not finish writing. Recovery copies are in .device-sync/recovery.");return false;
        }
    }
    return true;
}
}
