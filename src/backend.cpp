#include "backend.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QLockFile>
#include <QSaveFile>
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

// Read decimal digits directly so every amount reaches storage as whole cents.
qint64 parseAmount(const QString &text) {
    const QString input = text.trimmed();
    const QString separator = QLocale().decimalPoint();
    const auto parts = input.split(input.contains(separator) ? separator : QString("."));
    if (parts.size() > 2 || parts.front().isEmpty() || parts.front().size() > 9
        || (parts.size() == 2 && (parts.back().isEmpty() || parts.back().size() > 2)))
        return 0;

    qint64 whole = 0;
    for (QChar digit : parts.front()) {
        if (!digit.isDigit())
            return 0;
        whole = whole * 10 + digit.digitValue();
    }
    qint64 fractional = 0;
    if (parts.size() == 2) {
        for (QChar digit : parts.back()) {
            if (!digit.isDigit())
                return 0;
            fractional = fractional * 10 + digit.digitValue();
        }
        if (parts.back().size() == 1)
            fractional *= 10;
    }
    return whole * 100 + fractional;
}

} // namespace

Backend::Backend(const QString &path, QObject *parent) : QObject(parent), m_path(path) {
    reload();
}

QString Backend::defaultPath() {
    return QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation) + "/ledger.json";
}

QJsonObject Backend::Entry::json() const {
    return {{"id", id}, {"description", description}, {"date", date.toString(Qt::ISODate)},
            {"cents", cents}};
}

QVariantList Backend::entries() const {
    QVariantList result;
    result.reserve(m_entries.size());
    for (const auto &entry : m_entries)
        result.append(entry.json().toVariantMap());
    return result;
}

QJsonObject Backend::summary() const {
    QJsonArray rows;
    for (const auto &entry : m_entries)
        rows.append(entry.json());
    return {{"currency", "LKR"}, {"incomeCents", m_income}, {"expenseCents", m_expenses},
            {"balanceCents", m_income - m_expenses}, {"entries", rows}};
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
    Entries loaded;
    const auto disable = [this] {
        m_ready = false;
        emit changed();
        return fail(Error::Read);
    };
    if (!readFile(bytes))
        return disable();

    if (!bytes.isEmpty()) {
        const auto root = QJsonDocument::fromJson(bytes).object();
        if (root.value("version").toInt() != 1 || !root.value("entries").isArray())
            return disable();
        QSet<QString> ids;
        qint64 income = 0, expenses = 0;
        for (const auto &value : root.value("entries").toArray()) {
            const auto row = value.toObject();
            Entry entry{row.value("id").toString(), row.value("description").toString(),
                        isoDate(row.value("date").toString()), row.value("cents").toInteger()};
            if (QUuid(entry.id).isNull() || ids.contains(entry.id) || entry.description.trimmed().isEmpty()
                || entry.description.size() > 100 || !entry.date.isValid() || entry.cents == 0
                || entry.cents > MaxAmount || entry.cents < -MaxAmount)
                return disable();
            ids.insert(entry.id);
            income += std::max(qint64(0), entry.cents);
            expenses += std::max(qint64(0), -entry.cents);
            if (income > MaxTotal || expenses > MaxTotal)
                return disable();
            loaded.append(entry);
        }
    }

    std::stable_sort(loaded.begin(), loaded.end(), [](const Entry &a, const Entry &b) {
        return a.date > b.date;
    });
    m_entries = std::move(loaded);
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
                        const QString &amount, bool income) {
    const QString title = description.trimmed();
    if (title.isEmpty() || title.size() > 100)
        return fail(Error::Description);
    const QDate day = isoDate(date);
    if (!day.isValid())
        return fail(Error::Date);
    const qint64 cents = parseAmount(amount);
    if (cents <= 0)
        return fail(Error::Amount);

    Entries next = m_entries;
    const Entry entry{id.isEmpty() ? QUuid::createUuid().toString(QUuid::WithoutBraces) : id,
                      title, day, income ? cents : -cents};
    if (id.isEmpty()) {
        next.prepend(entry);
    } else {
        const auto previous = std::find_if(next.begin(), next.end(), [&id](const Entry &row) {
            return row.id == id;
        });
        if (previous == next.end())
            return fail(Error::Missing);
        *previous = entry;
    }
    std::stable_sort(next.begin(), next.end(), [](const Entry &a, const Entry &b) {
        return a.date > b.date;
    });
    return change(std::move(next));
}

bool Backend::removeEntry(const QString &id) {
    Entries next = m_entries;
    if (!next.removeIf([&id](const Entry &row) { return row.id == id; }))
        return fail(Error::Missing);
    return change(std::move(next));
}

bool Backend::change(Entries next) {
    const Entries previous = m_entries;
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
    const Entries previous = m_entries;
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
    const Entries previous = m_entries;
    if (!store(m_redo.last()))
        return false;
    m_redo.removeLast();
    m_undo.append(previous);
    emit changed();
    return true;
}

bool Backend::store(Entries next) {
    if (!m_ready)
        return fail(Error::Read);
    QJsonArray rows;
    qint64 income = 0, expenses = 0;
    for (const auto &entry : next) {
        rows.append(entry.json());
        income += std::max(qint64(0), entry.cents);
        expenses += std::max(qint64(0), -entry.cents);
    }
    const auto bytes = QJsonDocument(QJsonObject{{"version", 1}, {"entries", rows}}).toJson(QJsonDocument::Compact);
    if (income > MaxTotal || expenses > MaxTotal || bytes.size() > MaxFileSize)
        return fail(Error::Limit);

    const auto folder = QFileInfo(m_path).absolutePath();
    if (!QDir().mkpath(folder, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner))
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
    m_entries = std::move(next);
    m_income = income;
    m_expenses = expenses;
    clearError();
    return true;
}

void Backend::updateTotals() {
    m_income = m_expenses = 0;
    for (const auto &entry : m_entries) {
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
        || m_error == Error::Amount || m_error == Error::Missing)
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
    case Error::Missing: return tr("This transaction is no longer in the ledger.");
    case Error::Read: return tr("The ledger could not be read. Check the data file and reopen Ledger.");
    case Error::Write: return tr("The ledger could not be saved. Check the data directory permissions and free space.");
    case Error::Busy: return tr("The ledger is being saved in another process. Try again.");
    case Error::Conflict: return tr("The ledger changed in another window. Reload before saving.");
    case Error::Limit: return tr("The ledger has reached its storage limit.");
    }
    return {};
}
