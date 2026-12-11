#include "portalfiles.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QTimer>
#include <QUrl>
#include <QUuid>

// Adapted from Omacut's portal picker. Subscribe before dispatch using handle_token,
// and rebind when older portal implementations return a different request path.
// https://github.com/omacom/omacut/blob/master/src/portalfilepicker.cpp
namespace {
const auto Service = QStringLiteral("org.freedesktop.portal.Desktop");
const auto Request = QStringLiteral("org.freedesktop.portal.Request");
const auto Signal = QStringLiteral("Response");
}

PortalFiles::~PortalFiles() { clear(true); }

bool PortalFiles::subscribe(const QString &path) {
    m_path = path;
    return QDBusConnection::sessionBus().connect(Service, path, Request, Signal, this, SLOT(response(uint,QVariantMap)));
}

void PortalFiles::clear(bool close) {
    if (!m_path.isEmpty()) {
        auto bus = QDBusConnection::sessionBus();
        bus.disconnect(Service, m_path, Request, Signal, this, SLOT(response(uint,QVariantMap)));
        if (close)
            bus.send(QDBusMessage::createMethodCall(Service, m_path, Request, QStringLiteral("Close")));
    }
    ++m_generation;
    m_task.clear();
    m_path.clear();
    m_options.clear();
}

void PortalFiles::choose(const QString &task, const QString &title,
                         const QString &suggested, const QVariantMap &options) {
    clear(true);
    auto bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        emit failed(tr("The desktop file chooser is unavailable."));
        return;
    }
    auto sender = bus.baseService().mid(1);
    sender.replace('.', '_');
    auto token = QStringLiteral("ledger_") + QUuid::createUuid().toString(QUuid::Id128);
    const auto expected = QStringLiteral("/org/freedesktop/portal/desktop/request/%1/%2").arg(sender, token);
    if (!subscribe(expected)) {
        clear(false);
        emit failed(tr("The desktop file chooser could not be opened."));
        return;
    }
    m_task = task;
    m_options = options;
    QVariantMap parameters{{"handle_token", token}, {"modal", true}};
    if (!suggested.isEmpty())
        parameters.insert("current_name", suggested);
    else
        parameters.insert("multiple", false);
    const auto action = suggested.isEmpty() ? QStringLiteral("OpenFile") : QStringLiteral("SaveFile");
    auto rpc = QDBusMessage::createMethodCall(Service, QStringLiteral("/org/freedesktop/portal/desktop"),
                                              QStringLiteral("org.freedesktop.portal.FileChooser"), action);
    rpc << QString() << title << parameters;
    const int request = m_generation;
    auto *watcher = new QDBusPendingCallWatcher(bus.asyncCall(rpc, 12000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, request, watcher] {
        const QDBusPendingReply<QDBusObjectPath> reply = *watcher;
        watcher->deleteLater();
        if (request != m_generation || m_task.isEmpty())
            return;
        if (reply.isError()) {
            clear(false);
            emit failed(tr("The desktop file chooser failed: %1").arg(reply.error().message()));
            return;
        }
        if (reply.value().path() != m_path) {
            QDBusConnection::sessionBus().disconnect(Service, m_path, Request, Signal, this, SLOT(response(uint,QVariantMap)));
            if (!subscribe(reply.value().path())) {
                clear(true);
                emit failed(tr("The desktop file chooser could not be opened."));
            }
        }
    });
}

void PortalFiles::response(uint code, const QVariantMap &result) {
    const auto task = m_task;
    const auto options = m_options;
    clear(false);
    if (code == 1)
        return;
    const auto files = result.value("uris").toStringList();
    const auto url = files.isEmpty() ? QUrl() : QUrl(files.first());
    if (code != 0 || !url.isLocalFile()) {
        emit failed(tr("The desktop file chooser did not return a local file."));
        return;
    }
    emit selected(task, url.toLocalFile(), options);
}
