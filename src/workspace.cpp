#include "workspace.h"
#include "backend.h"

#include <QDate>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QLocale>
#include <QLockFile>
#include <QtNumeric>
#include <QSaveFile>
#include <QSettings>
#include <QTimeZone>
#include <QUuid>
#include <limits>

namespace {
constexpr qsizetype MaxSize = 8 * 1024 * 1024;
bool read(const QString &path, QByteArray *bytes) {
    QFileInfo info(path);
#ifdef Q_OS_ANDROID
    const bool document = path.startsWith("content://");
#else
    constexpr bool document = false;
#endif
    if (!document && !info.exists())
        return !info.isSymLink();
    QFile file(path);
    if ((!document && !info.isFile()) || info.size() > MaxSize || !file.open(QIODevice::ReadOnly))
        return false;
    *bytes = file.read(MaxSize + 1);
    return !bytes->isEmpty() && bytes->size() <= MaxSize && file.error() == QFileDevice::NoError;
}
bool samePath(const QString &first, const QString &second) {
    auto normalize = [](const QString &path) {
        const QFileInfo info(path);
        const auto canonical = info.canonicalFilePath();
        return canonical.isEmpty() ? info.absoluteFilePath() : canonical;
    };
#ifdef Q_OS_WIN
    constexpr auto caseSensitivity = Qt::CaseInsensitive;
#else
    constexpr auto caseSensitivity = Qt::CaseSensitive;
#endif
    return normalize(first).compare(normalize(second), caseSensitivity) == 0;
}
bool atomicWrite(const QString &path, const QByteArray &bytes) {
#ifdef Q_OS_ANDROID
    // The document picker grants access to the selected URI. Atomic rename is
    // reserved for Ledger's internal files and ordinary filesystem paths.
    if (path.startsWith("content://")) {
        QFile document(path);
        if (!document.open(QIODevice::WriteOnly | QIODevice::Truncate))
            return false;
        const bool written = document.write(bytes) == bytes.size() && document.flush();
        document.close();
        return written && document.error() == QFileDevice::NoError;
    }
#endif
    QSaveFile file(path);
    file.setDirectWriteFallback(false);
    return file.open(QIODevice::WriteOnly) && file.write(bytes) == bytes.size() && file.commit();
}
}

Workspace::Workspace(QString path, QString legacyPath, QObject *parent)
    : QObject(parent), m_primaryPath(std::move(path)), m_primaryLegacy(std::move(legacyPath)),
      m_path(m_primaryPath), m_legacy(m_primaryLegacy) {
    connect(&m_files, &PortalFiles::selected, this, &Workspace::fileSelected);
    connect(&m_files, &PortalFiles::failed, this, [this](const QString &message) { fail(message); });
    QJSEngine::setObjectOwnership(this, QJSEngine::CppOwnership);
    m_engine.globalObject().setProperty("native", m_engine.newQObject(this));
    QByteArray source, ui;
    if (!read(":/finance.js", &source) || source.isEmpty() || !read(":/finance-view.js", &ui) || ui.isEmpty()) {
        fail(tr("Ledger's financial rules could not be loaded."));
        return;
    }
    const auto script = m_engine.evaluate(QString::fromUtf8(source + '\n' + ui), "finance.js");
    if (script.isError()) {
        fail(script.toString() + " (" + script.property("lineNumber").toString() + ")");
        return;
    }
    reload();
}

QString Workspace::defaultPath() {
    return QFileInfo(Backend::defaultPath()).absolutePath() + "/workspace.json";
}

QDir Workspace::workplaceDirectory() const
{
    return QDir(QFileInfo(m_primaryPath).absolutePath() + "/workplaces");
}

QVariantList Workspace::workplaces() const
{
    const auto nameFrom = [](const QString &path) {
        QByteArray bytes;
        if (!read(path, &bytes))
            return QString();
        return QJsonDocument::fromJson(bytes).object().value("settings").toObject().value("name").toString();
    };
    QVariantList choices{QVariantMap{{"id", QString()}, {"name", nameFrom(m_primaryPath)}}};
    const auto directory = workplaceDirectory();
    for (const auto &entry : directory.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::NoSymLinks)) {
        if (const auto id = QUuid::fromString(entry); id.isNull() || id.toString(QUuid::WithoutBraces) != entry)
            continue;
        const auto file = directory.filePath(entry + "/workspace.json");
        if (QFileInfo(file).isFile() && !QFileInfo(file).isSymLink())
            choices.append(QVariantMap{{"id", entry}, {"name", nameFrom(file)}});
    }
    return choices;
}

bool Workspace::selectWorkplace(const QString &workplace)
{
    if (workplace == m_workplace)
        return true;
    if (!workplace.isEmpty()) {
        const auto id = QUuid::fromString(workplace);
        const QFileInfo directory(workplaceDirectory().filePath(workplace));
        const QFileInfo file(directory.filePath() + "/workspace.json");
        if (id.isNull() || id.toString(QUuid::WithoutBraces) != workplace || directory.isSymLink()
            || !file.isFile() || file.isSymLink())
            return fail(tr("The workplace could not be opened."));
    }
    const auto oldWorkplace = m_workplace;
    const auto oldPath = m_path;
    const auto oldLegacy = m_legacy;
    const auto oldMonth = m_month;
    const auto oldPlan = m_planId;
    emit workplaceChanging();
    m_workplace = workplace;
    m_path = workplace.isEmpty() ? m_primaryPath : workplaceDirectory().filePath(workplace + "/workspace.json");
    m_legacy = workplace.isEmpty() ? m_primaryLegacy : QString();
    m_month.clear();
    m_planId.clear();
    if (!reload()) {
        m_workplace = oldWorkplace;
        m_path = oldPath;
        m_legacy = oldLegacy;
        m_month = oldMonth;
        m_planId = oldPlan;
        emit changed();
        return false;
    }
    QSettings(m_primaryPath + ".workplaces.ini", QSettings::IniFormat).setValue("current", workplace);
    return true;
}

bool Workspace::createWorkplace(const QString &name)
{
    const auto label = name.trimmed();
    if (!m_ready || label.isEmpty() || label.size() > 80)
        return false;
    auto state = call("empty");
    auto settings = state.property("settings");
    settings.setProperty("name", label);
    const auto workplace = uuid();
    const auto directory = workplaceDirectory().filePath(workplace);
    if (!Backend::ensureDataDirectory(directory)
        || !atomicWrite(directory + "/workspace.json", QJsonDocument::fromVariant(state.toVariant()).toJson(QJsonDocument::Compact)))
        return fail(tr("The workplace could not be saved."));
    return selectWorkplace(workplace);
}

void Workspace::restoreWorkplace()
{
    const auto saved = QSettings(m_primaryPath + ".workplaces.ini", QSettings::IniFormat).value("current").toString();
    if (!saved.isEmpty())
        selectWorkplace(saved);
}

QJSValue Workspace::call(const QString &method, const QJSValueList &args) const {
    auto function = m_engine.globalObject().property(method);
    return function.call(args);
}

bool Workspace::fail(const QString &message) {
    m_error = message;
    emit changed();
    return false;
}

bool Workspace::reload() {
    if (!m_engine.globalObject().property("empty").isCallable())
        return false;
    QByteArray bytes;
    if (!read(m_path, &bytes))
        return fail(tr("Ledger's local workspace could not be read."));
    QJSValue next;
    QByteArray legacy;
    if (bytes.isEmpty()) {
        if (!read(m_legacy, &legacy))
            return fail(tr("The original Ledger data could not be read."));
        if (legacy.isEmpty())
            next = call("empty");
        else
            next = call("loadWorkspaceJson", {js(QString::fromUtf8(legacy)), js(true)});
    } else {
        next = call("loadWorkspaceJson", {js(QString::fromUtf8(bytes)), js(false)});
    }
    if (next.isError())
        return fail(next.property("message").toString());
    if (!next.isObject())
        return fail(tr("Ledger's local workspace has an invalid format."));
    m_saved = bytes;
    m_legacySaved = legacy;
    m_undo.clear();
    m_redo.clear();
    m_state = next;
    m_ready = true;
    m_error.clear();
    if (m_month.isEmpty())
        m_month = call("currentMonth", {m_state}).toString();
    refresh();
    return true;
}

void Workspace::refresh() {
    const auto result = call("workspaceView", {m_state, js(m_month), js(m_planId)});
    if (result.isError()) {
        fail(result.toString() + " (" + result.property("lineNumber").toString() + ")");
        return;
    }
    m_planId = result.property("activePlanId").toString();
    m_view = result.toVariant().toMap();
    emit changed();
}

void Workspace::selectMonth(const QString &month) {
    if (call("validMonth", {js(month)}).toBool() && month != m_month) {
        m_month = month;
        refresh();
    }
}

void Workspace::shiftMonth(int step) {
    selectMonth(call("shiftMonth", {js(m_month), js(step)}).toString());
}

void Workspace::selectPlan(const QString &planId) {
    if (m_planId == planId)
        return;
    const auto plan = call("planFor", {m_state, js(m_month), js(planId)});
    if (plan.isObject() && !planId.isEmpty()) {
        m_planId = planId;
        refresh();
    }
}

bool Workspace::save(const QJSValue &next, bool track, const QString &selectedPlan) {
    const auto checked = call("validateWorkspace", {next});
    if (checked.isError())
        return fail(checked.property("message").toString());
    const QByteArray bytes = QJsonDocument::fromVariant(next.toVariant()).toJson(QJsonDocument::Compact);
    if (bytes.isEmpty() || bytes.size() > MaxSize)
        return fail(tr("The local workspace has reached its storage limit."));
    const auto dir = QFileInfo(m_path).absolutePath();
    if (!Backend::ensureDataDirectory(dir))
        return fail(tr("The local data directory could not be created."));
    QLockFile lock(m_path + ".lock");
    if (!lock.tryLock())
        return fail(tr("Another Ledger process is saving. Try again."));
    QByteArray stored;
    if (!read(m_path, &stored))
        return fail(tr("Ledger's local workspace could not be read."));
    if (stored != m_saved)
        return fail(tr("The workspace changed in another window. Reload before saving."));
    if (stored.isEmpty()) {
        QByteArray currentLegacy;
        if (!read(m_legacy, &currentLegacy) || currentLegacy != m_legacySaved)
            return fail(tr("The previous Ledger data changed. Close any older Ledger window and reload before saving."));
    }
    if (!atomicWrite(m_path, bytes))
        return fail(tr("The local workspace could not be saved."));
    if (track) {
        m_undo.append(m_saved.isEmpty()
            ? QJsonDocument::fromVariant(m_state.toVariant()).toJson(QJsonDocument::Compact) : m_saved);
        qsizetype total = 0;
        for (const auto &entry : std::as_const(m_undo))
            total += entry.size();
        while (m_undo.size() > 12 || total > 24 * 1024 * 1024)
            total -= m_undo.takeFirst().size();
        m_redo.clear();
    }
    m_saved = bytes;
    m_state = next;
    if (!selectedPlan.isEmpty())
        m_planId = selectedPlan;
    m_error.clear();
    refresh();
    return true;
}

bool Workspace::undo() {
    if (!canUndo())
        return false;
    const auto next = call("loadWorkspaceJson", {js(QString::fromUtf8(m_undo.last())), js(false)});
    if (next.isError())
        return fail(next.property("message").toString());
    const auto current = m_saved;
    if (!save(next, false))
        return false;
    m_undo.removeLast();
    m_redo.append(current);
    emit changed();
    return true;
}

bool Workspace::redo() {
    if (!canRedo())
        return false;
    const auto next = call("loadWorkspaceJson", {js(QString::fromUtf8(m_redo.last())), js(false)});
    if (next.isError())
        return fail(next.property("message").toString());
    const auto current = m_saved;
    if (!save(next, false))
        return false;
    m_redo.removeLast();
    m_undo.append(current);
    emit changed();
    return true;
}

bool Workspace::perform(const QString &action, const QVariantMap &values) {
    if (!m_ready)
        return false;
    auto next = call("mutateFromJson", {m_state, js(action), js(pack(values))});
    if (next.isError())
        return fail(next.property("message").toString());
    if (next.isNull()) {
        m_error.clear();
        emit changed();
        return true;
    }
    QString selectedPlan;
    if (action == "planCreate" && values.value("month").toString() == m_month) {
        const auto plans = next.property("plans");
        selectedPlan = plans.property(plans.property("length").toUInt() - 1).property("id").toString();
    }
    return save(next, true, selectedPlan);
}

QVariantMap Workspace::form(const QString &kind, const QString &record, const QString &preset) {
    return call("editor", {m_state, js(m_month), js(kind), js(record), js(preset), js(m_planId)}).toVariant().toMap();
}

QVariantMap Workspace::report(const QString &kind, const QString &from, const QString &to,
                              const QString &category, const QString &account) {
    const auto result = call("reportView", {m_state, js(m_month), js(kind), js(from), js(to), js(category), js(account)});
    if (result.isError())
        return {{"error", result.property("message").toString()}};
    return result.toVariant().toMap();
}

bool Workspace::postSchedule() { return perform("postScheduled"); }
QString Workspace::uuid() const { return QUuid::createUuid().toString(QUuid::WithoutBraces); }

QString Workspace::today(const QString &timezone) const {
    const QTimeZone zone(timezone.toUtf8());
    return (zone.isValid() ? QDateTime::currentDateTime(zone).date() : QDate::currentDate()).toString(Qt::ISODate);
}

QString Workspace::money(qint64 n, const QString &currency, int units, const QString &locale) const {
    const auto l = locale.isEmpty() ? QLocale() : QLocale(locale);
    const qint64 scale = units == 3 ? 1000 : units == 2 ? 100 : 1;
    const auto value = n < 0 ? 0ULL - static_cast<qulonglong>(n) : static_cast<qulonglong>(n);
    QString result = l.toString(value / scale);
    if (units)
        result += l.decimalPoint() + l.toString(value % scale).rightJustified(units, l.zeroDigit().at(0));
    return currency + ' ' + (n < 0 ? QStringLiteral("−") : QString()) + result;
}

QString Workspace::monthLabel(const QString &month, const QString &locale) const {
    const auto date = QDate::fromString(month + "-01", Qt::ISODate);
    return (locale.isEmpty() ? QLocale() : QLocale(locale)).toString(date, "MMMM yyyy");
}

bool Workspace::validPreferences(const QString &locale, const QString &timezone) const {
    return !locale.isEmpty() && QLocale(locale).language() != QLocale::C && QTimeZone(timezone.toUtf8()).isValid();
}

qint64 Workspace::convert(qint64 n, qint64 rate, int sourceUnits, int baseUnits) const {
    const auto scale = [](int precision) -> quint64 { return precision == 3 ? 1000 : precision == 2 ? 100 : 1; };
    const quint64 denominator = 1000000 * scale(sourceUnits) / scale(baseUnits);
    const quint64 magnitude = n < 0 ? 0ULL - static_cast<quint64>(n) : static_cast<quint64>(n);
    if (rate <= 0)
        return 0;
    const auto factor = static_cast<quint64>(rate);
    const auto remainder = magnitude % denominator;
    // Split both factors at the denominator so only their bounded remainders are multiplied directly.
    const auto fraction = (remainder * (factor % denominator) + denominator / 2) / denominator;
    quint64 whole = 0, extra = 0, rounded = 0;
    constexpr auto max = static_cast<quint64>(std::numeric_limits<qint64>::max());
    if (qMulOverflow(magnitude / denominator, factor, &whole)
        || qMulOverflow(remainder, factor / denominator, &extra)
        || qAddOverflow(whole, extra, &whole)
        || qAddOverflow(whole, fraction, &rounded)
        || rounded > max)
        rounded = max;
    return n < 0 ? -static_cast<qint64>(rounded) : static_cast<qint64>(rounded);
}

QString Workspace::pack(const QVariantMap &values) const {
    return QString::fromUtf8(QJsonDocument::fromVariant(values).toJson(QJsonDocument::Compact));
}
QVariant Workspace::snapshot() const { return m_state.toVariant(); }

QByteArray Workspace::cloudSnapshot() const {
    return QJsonDocument::fromVariant(snapshot()).toJson(QJsonDocument::Compact);
}

bool Workspace::cloudSnapshotCurrent() const {
    QByteArray stored;
    if (!m_ready || !read(m_path, &stored) || stored != m_saved)
        return false;
    if (!stored.isEmpty())
        return true;
    QByteArray legacy;
    return read(m_legacy, &legacy) && legacy == m_legacySaved;
}

bool Workspace::writeBackup(const QString &path) {
    if (!m_ready)
        return false;
    if (samePath(path, m_path) || samePath(path, m_legacy))
        return fail(tr("Choose a path outside the active Ledger data files."));
    return atomicWrite(path, QJsonDocument::fromVariant(snapshot()).toJson(QJsonDocument::Indented))
        || fail(tr("The backup could not be written."));
}

bool Workspace::readBackup(const QString &path) {
    QByteArray bytes;
    if (!read(path, &bytes) || bytes.isEmpty())
        return fail(tr("The selected backup could not be read."));
    return perform("pasteBackup", {{"text", QString::fromUtf8(bytes)}});
}

QString Workspace::normalizeNumber(const QString &value) const {
    const QString separator = QLocale().decimalPoint();
    QString normalized = value.trimmed();
    if (separator != "." && !normalized.contains('.'))
        normalized.replace(separator, ".");
    for (QChar &character : normalized)
        if (character.isDigit())
            character = QChar(u'0' + character.digitValue());
    return normalized;
}

QVariant Workspace::legacySummary() const { return call("legacySummary", {m_state}).toVariant(); }
QVariant Workspace::legacyBudget(const QString &month) const { return call("legacyBudget", {m_state, js(month)}).toVariant(); }

bool Workspace::legacyAction(const QString &action, const QStringList &args) {
    const auto next = call("legacyMutation", {m_state, js(action), js(args)});
    if (next.isError())
        return fail(next.property("message").toString());
    return save(next);
}


void Workspace::chooseFile(const QString &task, const QVariantMap &options) {
    if (task == "backup")
        m_files.choose(task, tr("Export Ledger backup"), "ledger-backup.json", options);
    else if (task == "restore")
        m_files.choose(task, tr("Restore Ledger backup"), {}, options);
    else if (task == "csvImport")
        m_files.choose(task, tr("Import Ledger transactions"), {}, options);
    else if (task == "csvExport")
        m_files.choose(task, tr("Export Ledger transactions"), "ledger-transactions.csv", options);
    else if (task == "report")
        m_files.choose(task, tr("Export Ledger report"), "ledger-report.csv", options);
    else if (task == "attachment")
        m_files.choose(task, tr("Attach a file to this transaction"), {}, options);
    else if (task == "saveAttachment")
        m_files.choose(task, tr("Save transaction attachment"), QFileInfo(options.value("name").toString()).fileName(), options);
}

void Workspace::fileSelected(const QString &task, const QString &path, const QVariantMap &options) {
    if (task == "restore") {
        if (readBackup(path))
            emit fileCompleted(tr("Backup restored."));
        return;
    }
    if (task == "csvImport") {
        QByteArray contents;
        if (!read(path, &contents) || contents.isEmpty()) {
            fail(tr("The selected CSV could not be read."));
            return;
        }
        if (perform("pasteCsv", {{"text", QString::fromUtf8(contents)}}))
            emit fileCompleted(tr("Transactions imported."));
        return;
    }
    if (task == "attachment") {
        QFileInfo info(path);
        QFile file(path);
#ifdef Q_OS_ANDROID
        const bool document = path.startsWith("content://");
#else
        constexpr bool document = false;
#endif
        if ((!document && (!info.isFile() || !info.size())) || info.size() > 200000 || !file.open(QIODevice::ReadOnly)) {
            fail(tr("Choose a readable attachment no larger than 200 KB."));
            return;
        }
        const auto data = file.read(200001);
        if (data.isEmpty() || data.size() > 200000 || file.error() != QFileDevice::NoError) {
            fail(tr("Choose a readable attachment no larger than 200 KB."));
            return;
        }
        emit attachmentChosen({{"name", info.fileName()}, {"data", QString::fromLatin1(data.toBase64())}});
        return;
    }
    if (task == "backup") {
        if (writeBackup(path))
            emit fileCompleted(tr("Backup exported."));
        return;
    }
    if (samePath(path, m_path) || samePath(path, m_legacy)) {
        fail(tr("Choose a path outside the active Ledger data files."));
        return;
    }
    const auto result = call("exportText", {m_state, js(m_month),
        js(task == "saveAttachment" ? "attachment" : task == "report" ? "report" : "transactions"), js(options)});
    if (result.isError()) {
        fail(result.property("message").toString());
        return;
    }
    const QByteArray body = task == "saveAttachment" ? QByteArray::fromBase64(result.toString().toLatin1()) : result.toString().toUtf8();
    if (atomicWrite(path, body))
        emit fileCompleted(tr("File exported."));
    else
        fail(tr("The selected file could not be saved."));
}

QVariantList Workspace::previewFunds(const QVariantMap &values) {
    const auto preview = call("forecastFunds", {m_state, js(m_month), js(pack(values))});
    return preview.isError() ? QVariantList() : preview.toVariant().toList();
}
