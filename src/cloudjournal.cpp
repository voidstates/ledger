#include "cloudjournal.h"

#include <QHash>
#include <QJsonObject>
#include <QSet>
#include <QStringList>

namespace {
QHash<QString, QStringList> revisions(const QJsonArray &files) {
    QHash<QString, QStringList> graph;
    for (const auto &entry : files) {
        const auto file = entry.toObject();
        const auto properties = file.value("appProperties").toObject();
        if (properties.value("kind").toString() != "sync")
            continue;
        QStringList parents;
        for (auto it = properties.begin(); it != properties.end(); ++it) {
            if (it.key().startsWith("parent") && !it.value().toString().isEmpty())
                parents.append(it.value().toString());
        }
        graph.insert(file.value("id").toString(), parents);
    }
    return graph;
}
}

QJsonArray CloudJournal::heads(const QJsonArray &files) {
    const auto graph = revisions(files);
    QSet<QString> referenced;
    for (const auto &parents : graph)
        for (const auto &parent : parents)
            referenced.insert(parent);
    QJsonArray result;
    for (const auto &entry : files) {
        const auto id = entry.toObject().value("id").toString();
        if (graph.contains(id) && !referenced.contains(id))
            result.append(entry);
    }
    return result;
}

bool CloudJournal::descendsFrom(const QJsonArray &files, const QString &head, const QString &ancestor) {
    if (head.isEmpty() || ancestor.isEmpty())
        return false;
    const auto graph = revisions(files);
    QStringList pending{head};
    QSet<QString> visited;
    while (!pending.isEmpty()) {
        const auto current = pending.takeLast();
        if (current == ancestor)
            return true;
        if (visited.contains(current))
            continue;
        visited.insert(current);
        pending.append(graph.value(current));
    }
    return false;
}
