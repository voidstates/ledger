#pragma once
#include <QObject>
#include <QVariantList>
#include <QJsonObject>
#include <QLockFile>
#include <memory>

class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap data READ data NOTIFY changed)
    Q_PROPERTY(QVariantMap summary READ summary NOTIFY changed)
    Q_PROPERTY(QStringList workspaces READ workspaces NOTIFY changed)
    Q_PROPERTY(QString workspace READ workspace NOTIFY changed)
    Q_PROPERTY(QString month READ month WRITE setMonth NOTIFY changed)
    Q_PROPERTY(QString currency READ currency WRITE setCurrency NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(QString location READ location CONSTANT)
    Q_PROPERTY(bool reducedMotion READ reducedMotion WRITE setReducedMotion NOTIFY changed)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY changed)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY changed)
public:
    explicit Backend(QObject *parent=nullptr, const QString &root=QString());
    QVariantMap data() const { return m_doc.toVariantMap(); }
    QVariantMap summary() const;
    QStringList workspaces() const;
    QString workspace() const { return m_workspace; }
    QString month() const { return m_month; }
    QString currency() const { return m_currency; }
    QString error() const { return m_error; }
    QString location() const { return m_root; }
    bool reducedMotion() const { return m_reducedMotion; }
    void setReducedMotion(bool value);
    bool canUndo() const { return !m_undo.isEmpty(); }
    bool canRedo() const { return !m_redo.isEmpty(); }
    void setMonth(const QString &v);
    void setCurrency(const QString &v);
    Q_INVOKABLE bool selectWorkspace(const QString &name);
    Q_INVOKABLE bool createWorkspace(const QString &name, bool demo=false);
    Q_INVOKABLE bool saveRecord(const QString &table, const QVariantMap &record);
    Q_INVOKABLE bool removeRecord(const QString &table, const QString &id);
    Q_INVOKABLE bool completePlan(const QString &planId, const QVariantMap &transaction);
    Q_INVOKABLE bool addCategorySet(const QString &kind);
    Q_INVOKABLE bool payBill(const QString &billId, const QString &accountId);
    Q_INVOKABLE void undo();
    Q_INVOKABLE void redo();
    Q_INVOKABLE bool backup(const QString &path);
    Q_INVOKABLE bool restore(const QString &path);
    Q_INVOKABLE bool exportCsv(const QString &path);
    Q_INVOKABLE bool importCsv(const QString &path);
    Q_INVOKABLE void clearError() { m_error.clear(); emit changed(); }
    static QStringList tables();
signals:
    void changed();
private:
    QString m_root, m_workspace, m_month, m_currency="USD", m_error;
    QJsonObject m_doc;
    bool m_reducedMotion=false;
    QList<QJsonObject> m_undo, m_redo;
    std::unique_ptr<QLockFile> m_lock;
    bool fail(const QString &text);
    bool commit(const QJsonObject &doc, bool history=true);
    bool validate(const QJsonObject &doc, QString *reason) const;
    QString filePath() const;
    static QJsonObject emptyDocument();
};
