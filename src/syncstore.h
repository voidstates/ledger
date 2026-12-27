#pragma once
#include <QJsonObject>
#include <QStringList>

// File and merge operations run on the sync thread, never the GUI thread.
namespace SyncStore {
constexpr int maxBundle = 50000000;
bool validName(const QString &name);
bool validate(const QJsonObject &bundle, QString *error);
QJsonObject read(const QString &root, QString *error);
QJsonObject merge(const QJsonObject &base, const QJsonObject &local,
                  const QJsonObject &remote, QStringList *conflicts, bool preferRemote=false);
bool apply(const QString &root, const QString &active, const QJsonObject &expected,
           const QJsonObject &incoming, QString *error);
bool writePrivate(const QString &path, const QByteArray &bytes);
}
