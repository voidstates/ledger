#include "portalfiles.h"

#include <QDir>
#include <QFileDialog>
#include <QStandardPaths>
#include <QUrl>

PortalFiles::~PortalFiles() = default;

void PortalFiles::choose(const QString &task, const QString &title,
                         const QString &suggested, const QVariantMap &options)
{
#ifdef Q_OS_ANDROID
    const auto url = suggested.isEmpty()
        ? QFileDialog::getOpenFileUrl(nullptr, title)
        : QFileDialog::getSaveFileUrl(nullptr, title, QUrl(suggested));
    const auto path = url.isLocalFile() ? url.toLocalFile() : url.toString(QUrl::FullyEncoded);
#else
    const QDir documents(QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation));
    const auto path = suggested.isEmpty()
        ? QFileDialog::getOpenFileName(nullptr, title, documents.absolutePath())
        : QFileDialog::getSaveFileName(nullptr, title, documents.filePath(suggested));
#endif
    if (!path.isEmpty())
        emit selected(task, path, options);
}
