#pragma once

#include <QObject>
#include <QVariantMap>

class PortalFiles : public QObject {
    Q_OBJECT
public:
    explicit PortalFiles(QObject *parent = nullptr) : QObject(parent) {}
    ~PortalFiles() override;
    void choose(const QString &task, const QString &title, const QString &suggested, const QVariantMap &options);

signals:
    void selected(const QString &task, const QString &path, const QVariantMap &options);
    void failed(const QString &message);

#if !defined(Q_OS_WIN) && !defined(Q_OS_ANDROID)
private slots:
    void response(uint code, const QVariantMap &result);

private:
    bool subscribe(const QString &path);
    void clear(bool close);
    QString m_path;
    QString m_task;
    QVariantMap m_options;
    int m_generation = 0;
#endif
};
