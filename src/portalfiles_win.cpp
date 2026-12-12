#include "portalfiles.h"

#include <QDir>
#include <QFileDialog>
#include <QStandardPaths>

PortalFiles::~PortalFiles() = default;

void PortalFiles::choose(const QString &task, const QString &title,
                         const QString &suggested, const QVariantMap &options)
{
    const QDir documents(QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation));
    const auto path = suggested.isEmpty()
        ? QFileDialog::getOpenFileName(nullptr, title, documents.absolutePath())
        : QFileDialog::getSaveFileName(nullptr, title, documents.filePath(suggested));
    if (!path.isEmpty())
        emit selected(task, path, options);
}
