#pragma once

#include <QJsonArray>
#include <QString>

namespace CloudJournal {
QJsonArray heads(const QJsonArray &files);
bool descendsFrom(const QJsonArray &files, const QString &head, const QString &ancestor);
}
