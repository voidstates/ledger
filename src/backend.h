#pragma once

#include <QDate>
#include <QJsonObject>
#include <QLocale>
#include <QObject>
#include <QVariantList>

class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList entries READ entries NOTIFY changed)
    Q_PROPERTY(qint64 income READ income NOTIFY changed)
    Q_PROPERTY(qint64 expenses READ expenses NOTIFY changed)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY changed)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY changed)
    Q_PROPERTY(bool ready READ ready NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(bool needsReload READ needsReload NOTIFY errorChanged)

public:
    explicit Backend(const QString &path, QObject *parent = nullptr);

    static QString defaultPath();
    QVariantList entries() const;
    QJsonObject summary() const;
    qint64 income() const { return m_income; }
    qint64 expenses() const { return m_expenses; }
    bool canUndo() const { return !m_undo.isEmpty(); }
    bool canRedo() const { return !m_redo.isEmpty(); }
    bool ready() const { return m_ready; }
    QString error() const;
    bool needsReload() const { return m_error == Error::Read || m_error == Error::Conflict; }

    Q_INVOKABLE bool saveEntry(const QString &id, const QString &description, const QString &date,
                               const QString &amount, bool income);
    Q_INVOKABLE bool removeEntry(const QString &id);
    Q_INVOKABLE bool undo();
    Q_INVOKABLE bool redo();
    Q_INVOKABLE bool reload();
    Q_INVOKABLE void clearValidation();

signals:
    void changed();
    void errorChanged();

private:
    struct Entry {
        QString id;
        QString description;
        QDate date;
        qint64 cents;
        QJsonObject json() const;
    };
    using Entries = QList<Entry>;

    enum class Error { None, Description, Date, Amount, Missing, Read, Write, Busy, Conflict, Limit };

    bool readFile(QByteArray &bytes);
    bool store(Entries next);
    bool change(Entries next);
    void updateTotals();
    bool fail(Error error);
    void clearError();

    const QString m_path;
    Entries m_entries;
    QList<Entries> m_undo;
    QList<Entries> m_redo;
    QByteArray m_saved;
    qint64 m_income = 0;
    qint64 m_expenses = 0;
    bool m_ready = false;
    Error m_error = Error::None;
};
