#include "backend.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QLockFile>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>
#include <QUuid>
#include <algorithm>

namespace {

constexpr qint64 MaxAmount = 99999999999;
constexpr qint64 MaxTotal = 99999999999999;
constexpr qsizetype MaxFileSize = 4 * 1024 * 1024;
constexpr qsizetype MaxHistory = 30;

QDate isoDate(const QString &text) {
    const QDate date = QDate::fromString(text, Qt::ISODate);
    return date.toString(Qt::ISODate) == text ? date : QDate();
}

QDate monthDate(const QString &text) {
    return isoDate(text + "-01");
}

QString categoryName(const QString &text) {
    return text.simplified().normalized(QString::NormalizationForm_C);
}

// Read decimal digits directly so every amount reaches storage as whole cents.
qint64 parseAmount(const QString &text) {
    const QString input = text.trimmed();
    const QString separator = QLocale().decimalPoint();
    const auto parts = input.split(input.contains(separator) ? separator : QString("."));
    if (parts.size() > 2 || parts.front().isEmpty() || parts.front().size() > 9
        || (parts.size() == 2 && (parts.back().isEmpty() || parts.back().size() > 2)))
        return -1;

    qint64 whole = 0;
    for (QChar digit : parts.front()) {
        if (!digit.isDigit())
            return -1;
        whole = whole * 10 + digit.digitValue();
    }
    qint64 fractional = 0;
    if (parts.size() == 2) {
        for (QChar digit : parts.back()) {
            if (!digit.isDigit())
                return -1;
            fractional = fractional * 10 + digit.digitValue();
        }
        if (parts.back().size() == 1)
            fractional *= 10;
    }
    return whole * 100 + fractional;
}

} // namespace

Backend::Backend(const QString &path, QObject *parent) : QObject(parent), m_path(path) {
    const QDate today = QDate::currentDate();
    m_month = QDate(today.year(), today.month(), 1);
    connect(this, &Backend::changed, this, &Backend::budgetChanged);
    reload();
}

QString Backend::defaultPath() {
    const auto overrideDirectory = qEnvironmentVariable("LEDGER_DATA_DIR");
    const auto directory = overrideDirectory.isEmpty()
        ? QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation) : overrideDirectory;
    return QDir(directory).absoluteFilePath("ledger.json");
}

bool Backend::ensureDataDirectory(const QString &directory) {
#ifdef Q_OS_WIN
    return QDir().mkpath(directory);
#else
    return QDir().mkpath(directory, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
#endif
}

QJsonObject Backend::Entry::json() const {
    return {{"id", id}, {"description", description}, {"date", date.toString(Qt::ISODate)},
            {"cents", cents}, {"category", category}};
}

QVariantList Backend::entries() const {
    QVariantList result;
    result.reserve(m_state.entries.size());
    for (const auto &entry : m_state.entries)
        result.append(entry.json().toVariantMap());
    return result;
}

QJsonObject Backend::summary() const {
    QJsonArray rows;
    for (const auto &entry : m_state.entries)
        rows.append(entry.json());
    return {{"currency", "LKR"}, {"incomeCents", m_income}, {"expenseCents", m_expenses},
            {"balanceCents", m_income - m_expenses}, {"entries", rows}};
}

QStringList Backend::categories() const {
    QSet<QString> names;
    for (const auto &entry : m_state.entries) {
        if (!entry.category.isEmpty())
            names.insert(entry.category);
    }
    for (const auto &limits : m_state.budgets) {
        for (const auto &category : limits.keys())
            names.insert(category);
    }
    auto result = names.values();
    result.sort(Qt::CaseInsensitive);
    return result;
}

QJsonObject Backend::budgetSummary(const QString &month) const {
    const QDate start = monthDate(month);
    if (!start.isValid())
        return {};

    const auto limits = m_state.budgets.value(month);
    Limits spent;
    qint64 spending = 0, actualIncome = 0, planned = 0;
    for (const auto &entry : m_state.entries) {
        if (entry.date.year() != start.year() || entry.date.month() != start.month())
            continue;
        if (entry.cents > 0) {
            actualIncome += entry.cents;
        } else {
            spending -= entry.cents;
            spent[entry.category] -= entry.cents;
        }
    }
    auto categories = limits.keys();
    for (const auto &category : spent.keys()) {
        if (!limits.contains(category))
            categories.append(category);
    }
    categories.sort(Qt::CaseInsensitive);
    QJsonArray rows;
    for (const auto &category : categories) {
        const auto limit = limits.value(category);
        const auto used = spent.value(category);
        planned += limit;
        rows.append(QJsonObject{{"category", category}, {"plannedCents", limit},
                               {"spentCents", used}, {"remainingCents", limit - used}});
    }
    return {{"month", month}, {"incomeCents", actualIncome}, {"plannedCents", planned},
            {"spentCents", spending}, {"remainingCents", planned - spending}, {"categories", rows}};
}

void Backend::shiftBudgetMonth(int offset) {
    const QDate next = m_month.addMonths(offset);
    if (next.year() < 1 || next.year() > 9999 || next == m_month)
        return;
    m_month = next;
    emit budgetMonthChanged();
    emit budgetChanged();
}

bool Backend::readFile(QByteArray &bytes) {
    const QFileInfo info(m_path);
    if (!info.exists())
        return !info.isSymLink() || fail(Error::Read);
    QFile file(m_path);
    if (!info.isFile() || !file.open(QIODevice::ReadOnly) || file.size() > MaxFileSize)
        return fail(Error::Read);
    bytes = file.read(MaxFileSize + 1);
    return (file.error() == QFileDevice::NoError && bytes.size() <= MaxFileSize && !bytes.isEmpty())
        || fail(Error::Read);
}

bool Backend::reload() {
    QByteArray bytes;
    State loaded;
    const auto disable = [this] {
        m_ready = false;
        emit changed();
        return fail(Error::Read);
    };
    if (!readFile(bytes))
        return disable();

    if (!bytes.isEmpty()) {
        const auto root = QJsonDocument::fromJson(bytes).object();
        const int version = root.value("version").toInt();
        if ((version != 1 && version != 2) || !root.value("entries").isArray()
            || (version == 2 && !root.value("budgets").isObject()))
            return disable();
        QSet<QString> ids;
        qint64 income = 0, expenses = 0;
        for (const auto &value : root.value("entries").toArray()) {
            const auto row = value.toObject();
            Entry entry{row.value("id").toString(), row.value("description").toString(),
                        isoDate(row.value("date").toString()), row.value("cents").toInteger(),
                        row.value("category").toString()};
            if (QUuid(entry.id).isNull() || ids.contains(entry.id) || entry.description.trimmed().isEmpty()
                || entry.description.size() > 100 || !entry.date.isValid() || entry.cents == 0
                || entry.cents > MaxAmount || entry.cents < -MaxAmount
                || (version == 2 && !row.value("category").isString()) || entry.category.size() > 40
                || entry.category != categoryName(entry.category))
                return disable();
            ids.insert(entry.id);
            income += std::max(qint64(0), entry.cents);
            expenses += std::max(qint64(0), -entry.cents);
            if (income > MaxTotal || expenses > MaxTotal)
                return disable();
            loaded.entries.append(entry);
        }

        const auto budgets = root.value("budgets").toObject();
        for (auto month = budgets.begin(); month != budgets.end(); ++month) {
            if (!monthDate(month.key()).isValid() || !month.value().isObject())
                return disable();
            const auto limits = month.value().toObject();
            qint64 total = 0;
            for (auto limit = limits.begin(); limit != limits.end(); ++limit) {
                const auto cents = limit.value().toInteger();
                if (limit.key().isEmpty() || limit.key().size() > 40 || limit.key() != categoryName(limit.key())
                    || cents <= 0 || cents > MaxAmount || (total += cents) > MaxTotal)
                    return disable();
                loaded.budgets[month.key()].insert(limit.key(), cents);
            }
        }
    }

    std::stable_sort(loaded.entries.begin(), loaded.entries.end(), [](const Entry &a, const Entry &b) {
        return a.date > b.date;
    });
    m_state = std::move(loaded);
    m_saved = bytes;
    m_undo.clear();
    m_redo.clear();
    m_ready = true;
    updateTotals();
    clearError();
    emit changed();
    return true;
}

bool Backend::saveEntry(const QString &id, const QString &description, const QString &date,
                        const QString &amount, bool income, const QString &category, bool keepCategory) {
    const QString title = description.trimmed();
    if (title.isEmpty() || title.size() > 100)
        return fail(Error::Description);
    const QDate day = isoDate(date);
    if (!day.isValid())
        return fail(Error::Date);
    const qint64 cents = parseAmount(amount);
    if (cents <= 0)
        return fail(Error::Amount);

    const QString name = categoryName(category);
    if (name.size() > 40)
        return fail(Error::Category);

    State next = m_state;
    Entry entry{id.isEmpty() ? QUuid::createUuid().toString(QUuid::WithoutBraces) : id,
                      title, day, income ? cents : -cents, name};
    if (id.isEmpty()) {
        next.entries.prepend(entry);
    } else {
        const auto previous = std::find_if(next.entries.begin(), next.entries.end(), [&id](const Entry &row) {
            return row.id == id;
        });
        if (previous == next.entries.end())
            return fail(Error::Missing);
        if (keepCategory)
            entry.category = previous->category;
        *previous = entry;
    }
    std::stable_sort(next.entries.begin(), next.entries.end(), [](const Entry &a, const Entry &b) {
        return a.date > b.date;
    });
    return change(std::move(next));
}

bool Backend::setBudget(const QString &month, const QString &category, const QString &amount) {
    if (!monthDate(month).isValid())
        return fail(Error::Month);
    const QString name = categoryName(category);
    if (name.isEmpty() || name.size() > 40)
        return fail(Error::Category);
    const qint64 cents = parseAmount(amount);
    if (cents < 0)
        return fail(Error::BudgetAmount);

    State next = m_state;
    auto &limits = next.budgets[month];
    if (cents > 0)
        limits.insert(name, cents);
    else
        limits.remove(name);
    if (limits.isEmpty())
        next.budgets.remove(month);
    return change(std::move(next));
}

bool Backend::removeEntry(const QString &id) {
    State next = m_state;
    if (!next.entries.removeIf([&id](const Entry &row) { return row.id == id; }))
        return fail(Error::Missing);
    return change(std::move(next));
}

bool Backend::change(State next) {
    const State previous = m_state;
    if (!store(std::move(next)))
        return false;
    m_undo.append(previous);
    if (m_undo.size() > MaxHistory)
        m_undo.removeFirst();
    m_redo.clear();
    emit changed();
    return true;
}

bool Backend::undo() {
    if (!canUndo())
        return false;
    const State previous = m_state;
    if (!store(m_undo.last()))
        return false;
    m_undo.removeLast();
    m_redo.append(previous);
    emit changed();
    return true;
}

bool Backend::redo() {
    if (!canRedo())
        return false;
    const State previous = m_state;
    if (!store(m_redo.last()))
        return false;
    m_redo.removeLast();
    m_undo.append(previous);
    emit changed();
    return true;
}

bool Backend::store(State next) {
    if (!m_ready)
        return fail(Error::Read);
    QJsonArray rows;
    qint64 income = 0, expenses = 0;
    for (const auto &entry : next.entries) {
        rows.append(entry.json());
        income += std::max(qint64(0), entry.cents);
        expenses += std::max(qint64(0), -entry.cents);
    }
    QJsonObject budgets;
    for (auto month = next.budgets.cbegin(); month != next.budgets.cend(); ++month) {
        QJsonObject limits;
        qint64 total = 0;
        for (auto limit = month.value().cbegin(); limit != month.value().cend(); ++limit) {
            if ((total += limit.value()) > MaxTotal)
                return fail(Error::Limit);
            limits.insert(limit.key(), limit.value());
        }
        budgets.insert(month.key(), limits);
    }
    const auto bytes = QJsonDocument(QJsonObject{{"version", 2}, {"entries", rows}, {"budgets", budgets}})
                           .toJson(QJsonDocument::Compact);
    if (income > MaxTotal || expenses > MaxTotal || bytes.size() > MaxFileSize)
        return fail(Error::Limit);

    const auto folder = QFileInfo(m_path).absolutePath();
    if (!ensureDataDirectory(folder))
        return fail(Error::Write);
    QLockFile lock(m_path + ".lock");
    if (!lock.tryLock())
        return fail(lock.error() == QLockFile::LockFailedError ? Error::Busy : Error::Write);

    // A second window or CLI process may have committed since this view loaded.
    QByteArray current;
    if (!readFile(current))
        return false;
    if (current != m_saved)
        return fail(Error::Conflict);
    QSaveFile file(m_path);
    file.setDirectWriteFallback(false);
    if (!file.open(QIODevice::WriteOnly) || file.write(bytes) != bytes.size() || !file.commit())
        return fail(Error::Write);

    m_saved = bytes;
    m_state = std::move(next);
    m_income = income;
    m_expenses = expenses;
    clearError();
    return true;
}

void Backend::updateTotals() {
    m_income = m_expenses = 0;
    for (const auto &entry : m_state.entries) {
        m_income += std::max(qint64(0), entry.cents);
        m_expenses += std::max(qint64(0), -entry.cents);
    }
}

bool Backend::fail(Error error) {
    m_error = error;
    emit errorChanged();
    return false;
}

void Backend::clearValidation() {
    if (m_error == Error::Description || m_error == Error::Date
        || m_error == Error::Amount || m_error == Error::Missing || m_error == Error::Category
        || m_error == Error::BudgetAmount || m_error == Error::Month)
        clearError();
}

void Backend::clearError() {
    if (m_error != Error::None)
        fail(Error::None);
}

QString Backend::error() const {
    switch (m_error) {
    case Error::None: return {};
    case Error::Description: return tr("Enter a description of up to 100 characters.");
    case Error::Date: return tr("Enter a valid date in YYYY-MM-DD format.");
    case Error::Amount: return tr("Enter a positive amount with up to nine whole digits and two decimal places.");
    case Error::Category: return tr("Enter a category of up to 40 characters.");
    case Error::Month: return tr("Enter a valid month in YYYY-MM format.");
    case Error::BudgetAmount: return tr("Enter a budget amount with up to nine whole digits and two decimal places.");
    case Error::Missing: return tr("This transaction is no longer in the ledger.");
    case Error::Read: return tr("The ledger could not be read. Check the data file and reopen Ledger.");
    case Error::Write: return tr("The ledger could not be saved. Check the data directory permissions and free space.");
    case Error::Busy: return tr("The ledger is being saved in another process. Try again.");
    case Error::Conflict: return tr("The ledger changed in another window. Reload before saving.");
    case Error::Limit: return tr("The ledger has reached its storage limit.");
    }
    return {};
}
