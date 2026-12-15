#pragma once

#include "portalfiles.h"
#include <QDir>
#include <QJSEngine>
#include <QObject>
#include <QString>
#include <QVariant>

class Workspace : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap view READ view NOTIFY changed)
    Q_PROPERTY(QString month READ month NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(bool ready READ ready NOTIFY changed)
    Q_PROPERTY(QString workplace READ workplace NOTIFY changed)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY changed)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY changed)
public:
    explicit Workspace(QString path, QString legacyPath, QObject *parent = nullptr);
    static QString defaultPath();
    QString workplace() const { return m_workplace; }
    Q_INVOKABLE QVariantList workplaces() const;
    Q_INVOKABLE bool selectWorkplace(const QString &workplace);
    Q_INVOKABLE bool createWorkplace(const QString &name);
    void restoreWorkplace();
    QString month() const { return m_month; }
    QString error() const { return m_error; }
    bool ready() const { return m_ready; }
    bool canUndo() const { return !m_undo.isEmpty(); }
    bool canRedo() const { return !m_redo.isEmpty(); }
    Q_INVOKABLE bool undo();
    Q_INVOKABLE bool redo();
    QVariantMap view() const { return m_view; }
    Q_INVOKABLE void selectMonth(const QString &month);
    Q_INVOKABLE void shiftMonth(int step);
    Q_INVOKABLE void selectPlan(const QString &planId);
    Q_INVOKABLE bool reload();
    Q_INVOKABLE bool perform(const QString &action, const QVariantMap &values = {});
    Q_INVOKABLE QVariantMap form(const QString &kind, const QString &record = {}, const QString &preset = {});
    Q_INVOKABLE QVariantMap report(const QString &kind, const QString &from, const QString &to,
                                  const QString &category, const QString &account);
    Q_INVOKABLE bool postSchedule();
    Q_INVOKABLE QVariantList previewFunds(const QVariantMap &values);
    Q_INVOKABLE void chooseFile(const QString &task, const QVariantMap &options = {});
    Q_INVOKABLE QString uuid() const;
    Q_INVOKABLE QString today(const QString &timezone) const;
    Q_INVOKABLE QString money(qint64 n, const QString &currency, int units, const QString &locale) const;
    Q_INVOKABLE QString monthLabel(const QString &month, const QString &locale) const;
    Q_INVOKABLE bool validPreferences(const QString &locale, const QString &timezone) const;
    Q_INVOKABLE qint64 convert(qint64 n, qint64 rate, int sourceUnits, int baseUnits) const;
    Q_INVOKABLE QString normalizeNumber(const QString &value) const;
    QVariant snapshot() const;
    QByteArray cloudSnapshot() const;
    bool cloudSnapshotCurrent() const;
    QString cloudStatePath() const { return m_primaryPath + ".google-drive.ini"; }
    bool writeBackup(const QString &path);
    bool readBackup(const QString &path);
    QVariant legacySummary() const;
    QVariant legacyBudget(const QString &month) const;
    bool legacyAction(const QString &action, const QStringList &args);
signals:
    void workplaceChanging();
    void changed();
    void attachmentChosen(const QVariantMap &attachment);
    void fileCompleted(const QString &message);

private:
    QJSValue call(const QString &method, const QJSValueList &args = {}) const;
    QJSValue js(const QVariant &value) const { return m_engine.toScriptValue(value); }
    bool save(const QJSValue &next, bool track = true, const QString &selectedPlan = {});
    bool fail(const QString &message);
    void refresh();
    QString pack(const QVariantMap &values) const;
    void fileSelected(const QString &task, const QString &path, const QVariantMap &options);
    QDir workplaceDirectory() const;
    const QString m_primaryPath;
    const QString m_primaryLegacy;
    QString m_path;
    QString m_legacy;
    QString m_workplace;
    PortalFiles m_files;
    mutable QJSEngine m_engine;
    QJSValue m_state;
    QByteArray m_saved;
    QByteArray m_legacySaved;
    QList<QByteArray> m_undo, m_redo;
    QString m_month;
    QString m_planId;
    QString m_error;
    QVariantMap m_view;
    bool m_ready = false;
};
