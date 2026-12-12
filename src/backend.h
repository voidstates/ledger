#pragma once

#include <QDate>
#include <QJsonObject>
#include <QLocale>
#include <QObject>
#include <QMap>
#include <QVariantList>

class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList entries READ entries NOTIFY changed)
    Q_PROPERTY(QStringList categories READ categories NOTIFY changed)
    Q_PROPERTY(QString budgetMonth READ budgetMonth NOTIFY budgetMonthChanged)
    Q_PROPERTY(QVariantMap monthlyBudget READ monthlyBudget NOTIFY budgetChanged)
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
    static bool ensureDataDirectory(const QString &directory);
    QVariantList entries() const;
    QJsonObject summary() const;
    QStringList categories() const;
    QString budgetMonth() const { return m_month.toString("yyyy-MM"); }
    QJsonObject budgetSummary(const QString &month) const;
    QVariantMap monthlyBudget() const { return budgetSummary(budgetMonth()).toVariantMap(); }
    qint64 income() const { return m_income; }
    qint64 expenses() const { return m_expenses; }
    bool canUndo() const { return !m_undo.isEmpty(); }
    bool canRedo() const { return !m_redo.isEmpty(); }
    bool ready() const { return m_ready; }
    QString error() const;
    bool needsReload() const { return m_error == Error::Read || m_error == Error::Conflict; }

    Q_INVOKABLE bool saveEntry(const QString &id, const QString &description, const QString &date,
                               const QString &amount, bool income, const QString &category = {}, bool keepCategory = false);
    Q_INVOKABLE bool setBudget(const QString &month, const QString &category, const QString &amount);
    Q_INVOKABLE void shiftBudgetMonth(int offset);
    Q_INVOKABLE bool removeEntry(const QString &id);
    Q_INVOKABLE bool undo();
    Q_INVOKABLE bool redo();
    Q_INVOKABLE bool reload();
    Q_INVOKABLE void clearValidation();

signals:
    void changed();
    void budgetChanged();
    void budgetMonthChanged();
    void errorChanged();

private:
    struct Entry {
        QString id;
        QString description;
        QDate date;
        qint64 cents;
        QString category;
        QJsonObject json() const;
    };
    using Entries = QList<Entry>;
    using Limits = QMap<QString, qint64>;
    struct State {
        Entries entries;
        QMap<QString, Limits> budgets;
    };

    enum class Error { None, Description, Date, Amount, Category, Month, BudgetAmount,
                       Missing, Read, Write, Busy, Conflict, Limit };

    bool readFile(QByteArray &bytes);
    bool store(State next);
    bool change(State next);
    void updateTotals();
    bool fail(Error error);
    void clearError();

    const QString m_path;
    State m_state;
    QList<State> m_undo;
    QList<State> m_redo;
    QDate m_month;
    QByteArray m_saved;
    qint64 m_income = 0;
    qint64 m_expenses = 0;
    bool m_ready = false;
    Error m_error = Error::None;
};
