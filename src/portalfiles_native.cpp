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
    QFileDialog dialog(nullptr, title);
    if (suggested.isEmpty()) {
        dialog.setFileMode(QFileDialog::ExistingFile);
    } else {
        dialog.setAcceptMode(QFileDialog::AcceptSave);
        dialog.selectFile(suggested);
    }
    if (dialog.exec() != QDialog::Accepted)
        return;
    const auto url = dialog.selectedUrls().value(0);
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
