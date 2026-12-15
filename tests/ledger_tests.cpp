#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonArray>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QTemporaryDir>
#include <QtQuickTest/quicktest.h>
#include <QtTest>
#include <limits>

#include "backend.h"
#include "cloudbackup.h"
#include "cloudjournal.h"
#include "theme.h"
#include "translator.h"
#include "workspace.h"

namespace {

bool write(const QString &path, const QByteArray &contents) {
    QFile file(path);
    return file.open(QIODevice::WriteOnly) && file.write(contents) == contents.size();
}

// The window's item with this objectName. What a Repeater, ListView or Loader
// makes isn't a QObject child of the window, so findChild never finds it; walk
// the items instead. Popups aren't items: find those with findChild.
QQuickItem *item(QQuickItem *from, const QString &name) {
    for (auto *child : from->childItems()) {
        if (child->objectName() == name)
            return child;
        if (auto *found = item(child, name))
            return found;
    }
    return nullptr;
}

#ifndef Q_OS_WIN
int lines(const QString &path) {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? file.readAll().count('\n') : 0;
}

// A hyprctl that answers with response.json beside it and counts its calls.
QString fakeHyprctl(const QString &directory) {
    const QString command = directory + "/hyprctl";
    write(command, "#!/bin/bash\necho >> '" + directory.toUtf8() + "/calls'\ncat '" + directory.toUtf8()
                       + "/response.json'\n");
    QFile::setPermissions(command, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    return command;
}
#endif

QJsonObject readCatalog(const QString &path) {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(file.readAll()).object() : QJsonObject();
}

// The placeholders in a text, sorted: %1 to %99, and the count (%n, %Ln).
QStringList placeholders(const QString &text) {
    static const QRegularExpression placeholder("%L?(?:[1-9][0-9]?|n)");
    QStringList found;
    for (auto it = placeholder.globalMatch(text); it.hasNext();)
        found << it.next().captured();
    found.sort();
    return found;
}

// Every text the sources hand to qsTr() or tr(), and whether a call passes it
// a count. It walks the code a token at a time, so a string never hides a
// comment or the other way round, C++'s adjacent literals join, and QML's
// single quotes count. A text that isn't a literal can't be in a catalog.
QMap<QString, bool> translatables(const QString &folder, QStringList *problems) {
    QMap<QString, bool> found;
    for (const QFileInfo &info : QDir(folder).entryInfoList({"*.qml", "*.js", "*.cpp", "*.h"}, QDir::Files)) {
        QFile file(info.filePath());
        if (!file.open(QIODevice::ReadOnly))
            continue;
        const QString code = QString::fromUtf8(file.readAll());
        qsizetype i = 0;
        auto literal = [&](QString *text) {
            const QChar quote = code[i++];
            for (; i < code.size() && code[i] != quote; ++i) {
                if (code[i] == '\\' && i + 1 < code.size()) {
                    const QChar escaped = code[++i];
                    const int digits = escaped == 'u' ? 4 : escaped == 'x' ? 2 : 0;
                    bool hex = false;
                    const ushort unit = code.mid(i + 1, digits).toUShort(&hex, 16);
                    if (digits && hex) {
                        *text += QChar(unit);
                        i += digits;
                    } else {
                        *text += escaped == 'n' ? QChar('\n') : escaped == 't' ? QChar('\t') : escaped;
                    }
                } else {
                    *text += code[i];
                }
            }
            ++i;
        };
        auto skipSpace = [&] {
            while (i < code.size() && code[i].isSpace())
                ++i;
        };
        while (i < code.size()) {
            const QChar c = code[i];
            if (code.mid(i, 2) == "//") {
                i = code.indexOf('\n', i);
                if (i < 0)
                    break;
            } else if (code.mid(i, 2) == "/*") {
                i = code.indexOf("*/", i + 2);
                if (i < 0)
                    break;
                i += 2;
            } else if (c == '"' || c == '\'') {
                QString skipped;
                literal(&skipped);
            } else if (c.isLetter() || c == '_') {
                const qsizetype start = i;
                while (i < code.size() && (code[i].isLetterOrNumber() || code[i] == '_'))
                    ++i;
                const QString word = code.mid(start, i - start);
                skipSpace();
                if ((word != "qsTr" && word != "tr") || i >= code.size() || code[i] != '(')
                    continue;
                ++i;
                skipSpace();
                if (i >= code.size() || (code[i] != '"' && code[i] != '\'')) {
                    *problems << info.fileName() + ": not a literal: " + code.mid(start, 40);
                    continue;
                }
                QString text;
                do {
                    literal(&text);
                    skipSpace();
                } while (i < code.size() && code[i] == '"');
                // The arguments after the text, to the call's closing parenthesis.
                int depth = 0, commas = 0;
                while (i < code.size()) {
                    const QChar d = code[i];
                    if (d == '"' || d == '\'') {
                        QString skipped;
                        literal(&skipped);
                        continue;
                    }
                    if (d == '(' || d == '[' || d == '{')
                        ++depth;
                    else if ((d == ')' || d == ']' || d == '}') && depth-- == 0)
                        break;
                    else if (d == ',' && depth == 0)
                        ++commas;
                    ++i;
                }
                found[text] = found.value(text) || commas >= 2;
            } else {
                ++i;
            }
        }
    }
    return found;
}

} // namespace

class LedgerTests : public QObject {
    Q_OBJECT

private slots:
    void initTestCase() { QQuickStyle::setStyle("Material"); }

    void transactionsPersistAndUndo() {
        QTemporaryDir dir;
        const QString path = dir.filePath("data/ledger.json");
        Backend ledger(path);
        QVERIFY(ledger.ready());
        QVERIFY(ledger.saveEntry({}, "Pay", "2026-12-01", "5000.25", true));
        QVERIFY(ledger.saveEntry({}, "Groceries", "2026-12-08", "275.10", false));
        QCOMPARE(ledger.income(), 500025);
        QCOMPARE(ledger.expenses(), 27510);
        QCOMPARE(ledger.summary().value("balanceCents").toInteger(), 472515);
        const auto first = ledger.entries().first().toMap();
        QCOMPARE(first.value("description").toString(), QString("Groceries"));

        const auto id = first.value("id").toString();
        QVERIFY(ledger.saveEntry(id, "Groceries", "2026-12-08", "280", false));
        QCOMPARE(ledger.expenses(), 28000);
        QVERIFY(ledger.removeEntry(id));
        QCOMPARE(ledger.expenses(), 0);
        QVERIFY(ledger.undo());
        QCOMPARE(ledger.expenses(), 28000);
        QVERIFY(ledger.redo());
        QCOMPARE(ledger.expenses(), 0);
        QVERIFY(ledger.undo());

        Backend reopened(path);
        QCOMPARE(reopened.income(), 500025);
        QCOMPARE(reopened.expenses(), 28000);
        QCOMPARE(reopened.entries().size(), 2);
    }

    void rejectsInvalidInputAndProtectsAChangedFile() {
        QTemporaryDir dir;
        const auto path = dir.filePath("ledger.json");
        Backend ledger(path), second(path);
        QVERIFY(!ledger.saveEntry({}, "Rent", "2026-02-30", "0.10", false));
        QVERIFY(!ledger.saveEntry({}, "Rent", "2026-02-28", "0.001", false));
        QVERIFY(!ledger.saveEntry({}, "  ", "2026-02-28", "2", false));
        QVERIFY(!QFile::exists(path));
        QVERIFY(!ledger.saveEntry({}, "Rent", "2026-02-28", "0", false));
        QVERIFY(ledger.saveEntry({}, "Rent", "2026-02-28", "0.10", false));
        QVERIFY(!second.saveEntry({}, "Pay", "2026-02-28", "5", true));
        QVERIFY(second.reload());
        QVERIFY(second.saveEntry({}, "Pay", "2026-02-28", "5", true));
        QVERIFY(!ledger.undo());

        QVERIFY(write(path, "broken data"));
        Backend damaged(path);
        QVERIFY(!damaged.ready());
        QVERIFY(!damaged.saveEntry({}, "Pay", "2026-02-28", "5", true));
        QFile file(path);
        QVERIFY(file.open(QIODevice::ReadOnly));
        QCOMPARE(file.readAll(), QByteArray("broken data"));
    }

    void budgetsUseOnlyExpensesFromTheSelectedMonth() {
        QTemporaryDir dir;
        const QString path = dir.filePath("ledger.json");
        QVERIFY(write(path, R"({"version":1,"entries":[
            {"id":"11111111-2222-3333-4444-555555555555","description":"Old entry","date":"2026-12-01","cents":-200}
        ]})"));
        Backend ledger(path);
        QVERIFY(ledger.ready());
        QCOMPARE(ledger.entries().first().toMap().value("category").toString(), QString());
        QVERIFY(ledger.setBudget("2026-12", "Food", "100.00"));
        QVERIFY(ledger.setBudget("2027-01", "Food", "50.00"));
        QVERIFY(ledger.saveEntry({}, "Lunch", "2026-12-31", "123.45", false, "Food"));
        QVERIFY(ledger.saveEntry({}, "Pay", "2026-12-15", "300", true, "Food"));
        QVERIFY(ledger.saveEntry({}, "Lunch", "2027-01-01", "20", false, "Food"));
        const auto december = ledger.budgetSummary("2026-12");
        QCOMPARE(december.value("plannedCents").toInteger(), 10000);
        QCOMPARE(december.value("spentCents").toInteger(), 12545);
        QCOMPARE(december.value("remainingCents").toInteger(), -2545);
        QCOMPARE(december.value("incomeCents").toInteger(), 30000);
        QCOMPARE(december.value("categories").toArray().size(), 2);
        QCOMPARE(ledger.budgetSummary("2027-01").value("remainingCents").toInteger(), 3000);
        QVERIFY(!ledger.setBudget("2026-13", "Food", "200"));
        QVERIFY(!ledger.setBudget("2026-12", "Food", "-3"));
        QVERIFY(ledger.setBudget("2026-12", "Food", "0"));
        QCOMPARE(ledger.budgetSummary("2026-12").value("plannedCents").toInteger(), 0);
        QVERIFY(ledger.undo());
        QCOMPARE(ledger.budgetSummary("2026-12"), december);
        Backend reopened(path);
        QCOMPARE(reopened.budgetSummary("2026-12"), december);
        QCOMPARE(reopened.categories(), QStringList{"Food"});
    }

    void nativeWorkspaceMigratesTransactionsAndBudgets() {
        QTemporaryDir dir;
        const auto legacy = dir.filePath("ledger.json");
        const auto path = dir.filePath("workspace.json");
        const QByteArray old = R"({"version":2,"entries":[
            {"id":"11111111-2222-3333-4444-555555555555","description":"Old rent","date":"2026-12-02","cents":-50000,"category":"Rent"}
        ],"budgets":{"2026-12":{"Rent":70000}}})";
        QVERIFY(write(legacy, old));
        Workspace ledger(path, legacy);
        QVERIFY2(ledger.ready(), qPrintable(ledger.error()));
        QCOMPARE(ledger.legacySummary().toMap().value("expenseCents").toLongLong(), 50000);
        QCOMPARE(ledger.legacyBudget("2026-12").toMap().value("remainingCents").toLongLong(), 20000);
        QVERIFY(!QFile::exists(path));
        QVERIFY2(ledger.perform("planCreate", {{"month","2026-12"}}), qPrintable(ledger.error()));
        Workspace reopened(path, legacy);
        QVERIFY2(reopened.ready(), qPrintable(reopened.error()));
        QCOMPARE(reopened.snapshot().toMap().value("plans").toList().size(), 1);
        QFile original(legacy);
        QVERIFY(original.open(QIODevice::ReadOnly));
        QCOMPARE(original.readAll(), old);
    }

    void nativePlanningLinksPaymentsAndKeepsTransfersOutOfExpenses() {
        QTemporaryDir dir;
        Workspace ledger(dir.filePath("workspace.json"),dir.filePath("ledger.json"));
        QVERIFY2(ledger.ready(), qPrintable(ledger.error()));
        QVERIFY2(ledger.perform("loadDemo"), qPrintable(ledger.error()));
        ledger.selectMonth(ledger.snapshot().toMap().value("plans").toList().first().toMap().value("month").toString());
        const auto root = ledger.snapshot().toMap();
        const auto accounts = root.value("accounts").toList();
        const auto plan = root.value("plans").toList().first().toMap();
        const QString month = plan.value("month").toString();
        const auto groceries = plan.value("items").toList().at(1).toMap();
        const auto from = accounts.at(0).toMap().value("id");
        const auto to = accounts.at(1).toMap().value("id");
        const auto before = ledger.legacyBudget(month).toMap().value("spentCents").toLongLong();
        QVERIFY2(ledger.perform("transaction", {{"name","Transfer"},{"type","Transfer"},{"account",from},{"to",to},{"amount","100"},{"date",month+"-10"}}),qPrintable(ledger.error()));
        QCOMPARE(ledger.legacyBudget(month).toMap().value("spentCents").toLongLong(), before);
        const auto id=groceries.value("id");
        QVERIFY2(ledger.perform("transaction",{{"name","Groceries payment"},{"type","Expense"},{"account",from},{"amount","100"},{"date",month+"-10"},{"plan",id}}),qPrintable(ledger.error()));
        QCOMPARE(ledger.legacyBudget(month).toMap().value("spentCents").toLongLong(), before+10000);
        QVERIFY(ledger.perform("planStatus",{{"month",month},{"status","Finalized"}}));
        QVERIFY(!ledger.perform("planInline",{{"month",month},{"id",id},{"expected","1"}}));
        QVERIFY(ledger.perform("planStatus",{{"month",month},{"status","Draft"}}));
        QVERIFY(ledger.perform("planInline",{{"month",month},{"id",id},{"expected","1001.25"}}));
        const auto invalidReport = ledger.report("Cash flow", "2026-12-31", "2026-12-01", "", "");
        QVERIFY(!invalidReport.value("error").toString().isEmpty());
        QVERIFY(ledger.error().isEmpty());
        const auto report=ledger.report("Cash flow","","","","");
        QVERIFY(report.value("error").toString().isEmpty());
        QVERIFY(!report.value("group").toMap().value("rows").toList().isEmpty());
        const auto current=ledger.snapshot().toMap();
        Workspace reopened(dir.filePath("workspace.json"),dir.filePath("ledger.json"));
        QVERIFY2(reopened.ready(),qPrintable(reopened.error()));
        QCOMPARE(reopened.snapshot().toMap().value("transactions").toList().size(), current.value("transactions").toList().size());
    }

    void categoryDeletionProtectsLinkedRecords() {
        QTemporaryDir dir;
        Workspace ledger(dir.filePath("workspace.json"), dir.filePath("ledger.json"));
        QVERIFY2(ledger.perform("loadDemo"), qPrintable(ledger.error()));

        const auto snapshot = ledger.snapshot().toMap();
        const auto categories = snapshot.value("categories").toList();
        const auto housing = std::find_if(categories.cbegin(), categories.cend(), [](const QVariant &record) {
            return record.toMap().value("name") == QStringLiteral("Housing");
        });
        QVERIFY(housing != categories.cend());
        const auto id = housing->toMap().value("id");
        QVERIFY(!ledger.perform("delete", {{"table", "categories"}, {"id", id}}));
        QVERIFY2(ledger.perform("categoryArchive", {{"id", id}, {"archived", true}}), qPrintable(ledger.error()));
        QCOMPARE(ledger.snapshot().toMap().value("transactions"), snapshot.value("transactions"));
        QVERIFY(ledger.form("category", id.toString()).value("destructive").isNull());

        const auto filters = ledger.view().value("categoryChoices").toList();
        QVERIFY(std::any_of(filters.cbegin(), filters.cend(), [&id](const QVariant &option) {
            return option.toMap().value("value") == id;
        }));
        const auto fields = ledger.form("transaction", "").value("fields").toList();
        const auto categoryField = std::find_if(fields.cbegin(), fields.cend(), [](const QVariant &field) {
            return field.toMap().value("key") == QStringLiteral("category");
        });
        QVERIFY(categoryField != fields.cend());
        const auto assignmentChoices = categoryField->toMap().value("options").toList();
        QVERIFY(std::none_of(assignmentChoices.cbegin(), assignmentChoices.cend(), [&id](const QVariant &option) {
            return option.toMap().value("value") == id;
        }));
        QVERIFY2(ledger.perform("categoryArchive", {{"id", id}, {"archived", false}}), qPrintable(ledger.error()));
        QCOMPARE(ledger.snapshot().toMap().value("categories"), snapshot.value("categories"));
    }

    void multiplePlansKeepForecastsAndPaymentsSeparate() {
        QTemporaryDir dir;
        const auto path = dir.filePath("workspace.json");
        const auto legacyPath = dir.filePath("ledger.json");
        Workspace ledger(path, legacyPath);
        QVERIFY2(ledger.perform("loadDemo"), qPrintable(ledger.error()));
        auto older = QJsonDocument::fromVariant(ledger.snapshot()).object();
        auto plans = older.value("plans").toArray();
        auto oldPlan = plans.at(0).toObject();
        oldPlan.remove("id");
        oldPlan.remove("name");
        oldPlan.remove("income");
        plans[0] = oldPlan;
        older["plans"] = plans;
        QVERIFY2(ledger.perform("pasteBackup", {{"text", QJsonDocument(older).toJson(QJsonDocument::Compact)}}), qPrintable(ledger.error()));
        const auto month = oldPlan.value("month").toString();
        ledger.selectMonth(month);
        const auto firstId = ledger.view().value("activePlanId").toString();
        QCOMPARE(firstId, "plan-" + month);
        const auto original = ledger.snapshot().toMap();
        QCOMPARE(original.value("transactions"), older.value("transactions").toVariant());
        const auto mainPlan = original.value("plans").toList().first().toMap();
        QVERIFY(!mainPlan.value("items").toList().isEmpty());

        QVERIFY2(ledger.perform("planCreate", {{"month", month}, {"name", "Travel"}}), qPrintable(ledger.error()));
        const auto secondId = ledger.view().value("activePlanId").toString();
        QVERIFY(!secondId.isEmpty() && secondId != firstId);
        QCOMPARE(ledger.view().value("planCards").toList().size(), 2);
        QVERIFY(!ledger.perform("planCreate", {{"month", month}, {"name", "travel"}}));
        QVERIFY(!ledger.perform("planStatus", {{"month", month}, {"status", "Finalized"}}));
        QVERIFY2(ledger.perform("planGenerate", {{"month", month}, {"planId", secondId}}), qPrintable(ledger.error()));
        QVERIFY(ledger.snapshot().toMap().value("plans").toList().last().toMap().value("items").toList().isEmpty());

        QVERIFY2(ledger.perform("planUpdate", {{"month", month}, {"planId", secondId}, {"name", "Weekend trip"},
            {"opening", "1000"}, {"salary", "0"}, {"additional", "0"}}), qPrintable(ledger.error()));
        QVERIFY2(ledger.perform("planItem", {{"month", month}, {"planId", secondId}, {"name", "Rail tickets"},
            {"type", "One-time"}, {"expected", "100"}, {"priority", "Important"}}), qPrintable(ledger.error()));
        const auto planRecords = ledger.snapshot().toMap().value("plans").toList();
        QCOMPARE(planRecords.first().toMap(), mainPlan);
        const auto expense = planRecords.last().toMap().value("items").toList().first().toMap().value("id").toString();
        QVERIFY(!ledger.perform("planInline", {{"month", month}, {"planId", firstId}, {"id", expense}, {"expected", "10"}}));
        const auto account = original.value("accounts").toList().first().toMap().value("id");
        QVERIFY2(ledger.perform("transaction", {{"name", "Deposit for rail tickets"}, {"type", "Expense"}, {"amount", "40"},
            {"date", month + "-10"}, {"account", account}, {"plan", expense}}), qPrintable(ledger.error()));
        QCOMPARE(ledger.view().value("planPresentation").toMap().value("paid").toString(), QStringLiteral("40"));
        QCOMPARE(ledger.view().value("planPresentation").toMap().value("due").toString(), QStringLiteral("60"));
        QCOMPARE(ledger.view().value("planPresentation").toMap().value("projected").toString(), QStringLiteral("900"));
        QVERIFY(!ledger.perform("deletePlan", {{"month", month}, {"planId", secondId}}));
        const auto payment = ledger.form("pay", expense).value("fields").toList();
        const auto amount = std::find_if(payment.cbegin(), payment.cend(), [](const QVariant &field) {
            return field.toMap().value("key").toString() == QStringLiteral("amount");
        });
        QVERIFY(amount != payment.cend());
        QCOMPARE(amount->toMap().value("value").toString(), QStringLiteral("60.00"));

        const auto metric = [&ledger](const QString &title) {
            const auto values = ledger.view().value("dashboard").toList();
            for (const auto &value : values)
                if (value.toMap().value("label") == title)
                    return value.toMap().value("value").toString();
            return QString{};
        };
        const auto combinedExpenses = metric("Anticipated expenses");
        qint64 plannedExpenses = 10000;
        for (const auto &record : mainPlan.value("items").toList()) {
            const auto expense = record.toMap();
            if (expense.value("type").toString() != "Savings" && !expense.value("cancelled").toBool())
                plannedExpenses += expense.value("expected").toLongLong();
        }
        const auto locale = original.value("settings").toMap().value("locale").toString();
        QCOMPARE(combinedExpenses, ledger.money(plannedExpenses, "LKR", 2, locale));
        const auto report = ledger.report("Planned vs. actual", month + "-01", month + "-28", "", "");
        const auto reportRows = report.value("group").toMap().value("rows").toList();
        QCOMPARE(reportRows.size(), 1);
        QCOMPARE(reportRows.first().toMap().value("cells").toList().at(4).toString(), combinedExpenses);
        ledger.selectPlan(firstId);
        QCOMPARE(ledger.view().value("activePlanId").toString(), firstId);
        QCOMPARE(metric("Anticipated expenses"), combinedExpenses);
        QVERIFY(ledger.view().value("planPresentation").toMap().value("paid").toString() != QStringLiteral("40"));

        Workspace reopened(path, legacyPath);
        QCOMPARE(reopened.snapshot(), ledger.snapshot());
        reopened.selectMonth(month);
        reopened.selectPlan(secondId);
        QCOMPARE(reopened.view().value("planCards").toList().last().toMap().value("name").toString(), QStringLiteral("Weekend trip"));
        QCOMPARE(reopened.view().value("activePlanId").toString(), secondId);
    }

    void plannedIncomeAffectsOnlyForecasts() {
        QTemporaryDir dir;
        const auto path = dir.filePath("workspace.json");
        const auto legacyPath = dir.filePath("ledger.json");
        Workspace ledger(path, legacyPath);
        const QString month = "2028-01";
        ledger.selectMonth(month);
        QVERIFY2(ledger.perform("planCreate", {{"month", month}, {"name", "Household"}}), qPrintable(ledger.error()));
        const auto household = ledger.view().value("activePlanId").toString();
        QVERIFY2(ledger.perform("planUpdate", {{"month", month}, {"planId", household},
            {"opening", "1000"}, {"salary", "2000"}, {"additional", "30"}}), qPrintable(ledger.error()));
        const auto forecast = [&ledger](const QString &label) { return ledger.view().value("planPresentation").toMap().value(label).toString(); };
        QCOMPARE(forecast("income"), QStringLiteral("2,030"));

        QVariantMap values{{"month", month}, {"planId", household}, {"name", "Freelance project"},
                           {"amount", "450.55"}, {"due", "2028-02-01"}};
        QVERIFY(!ledger.perform("planIncome", values));
        values.insert("due", "2028-01-31");
        QVERIFY2(ledger.perform("planIncome", values), qPrintable(ledger.error()));
        QCOMPARE(forecast("income"), QStringLiteral("2,480.55"));
        QCOMPARE(forecast("original"), QStringLiteral("3,480.55"));
        QCOMPARE(ledger.view().value("planIncome").toMap().value("rows").toList().size(), 3);
        const auto entry = ledger.snapshot().toMap().value("plans").toList().first().toMap().value("income").toList().first().toMap();
        values.insert("id", entry.value("id"));
        values.insert("amount", "500.50");
        QVERIFY2(ledger.perform("planIncome", values), qPrintable(ledger.error()));
        QCOMPARE(forecast("income"), QStringLiteral("2,530.50"));
        QVERIFY(ledger.snapshot().toMap().value("transactions").toList().isEmpty());

        QVERIFY2(ledger.perform("planCreate", {{"month", month}, {"name", "Trip"}}), qPrintable(ledger.error()));
        const auto trip = ledger.view().value("activePlanId").toString();
        QCOMPARE(forecast("income"), QStringLiteral("0"));
        const auto dashboard = ledger.view().value("dashboard").toList();
        const auto combined = std::find_if(dashboard.cbegin(), dashboard.cend(), [](const QVariant &value) {
            return value.toMap().value("label").toString() == QStringLiteral("Projected balance");
        });
        QVERIFY(combined != dashboard.cend());
        QCOMPARE(combined->toMap().value("value").toString(), QStringLiteral("LKR 3,530.50"));
        QVERIFY(!ledger.perform("deletePlanIncome", {{"month", month}, {"planId", trip}, {"id", entry.value("id")}}));

        QVERIFY2(ledger.perform("account", {{"name", "Checking"}, {"type", "Bank account"}, {"currency", "LKR"},
            {"opening", "0"}, {"icon", "bank"}, {"color", "#536ce8"}}), qPrintable(ledger.error()));
        const auto account = ledger.snapshot().toMap().value("accounts").toList().first().toMap().value("id");
        QVariantMap receipt{{"type", "Expense"}, {"name", "First receipt"}, {"date", "2028-01-21"},
            {"amount", "125.25"}, {"account", account}, {"incomePlan", entry.value("id")}};
        QVERIFY(!ledger.perform("transaction", receipt));
        receipt.insert("type", "Income");
        QVERIFY2(ledger.perform("transaction", receipt), qPrintable(ledger.error()));
        const auto recorded = ledger.snapshot().toMap().value("transactions").toList().last().toMap();
        QCOMPARE(recorded.value("incomePlan"), entry.value("id"));
        ledger.selectPlan(household);
        QCOMPARE(forecast("pendingIncome"), QStringLiteral("2,405.25"));
        QCOMPARE(forecast("projected"), QStringLiteral("3,530.50"));
        const auto entryRows = ledger.view().value("planIncome").toMap().value("rows").toList();
        QCOMPARE(entryRows.last().toMap().value("cells").toList().at(3).toString(), QStringLiteral("LKR 125.25"));
        QCOMPARE(entryRows.last().toMap().value("cells").toList().at(4).toString(), QStringLiteral("LKR 375.25"));
        const auto defaults = ledger.form("incomeDefaults", entry.value("id").toString(), account.toString()).value("defaults").toMap();
        QCOMPARE(defaults.value("amount").toString(), QStringLiteral("375.25"));
        QVERIFY(!ledger.perform("deletePlanIncome", values));
        QVERIFY(!ledger.perform("deletePlan", {{"month", month}, {"planId", household}}));

        QVERIFY2(ledger.perform("planStatus", {{"month", month}, {"planId", household}, {"status", "Finalized"}}), qPrintable(ledger.error()));
        QVERIFY(!ledger.perform("planIncome", values));
        QVERIFY(!ledger.perform("deletePlanIncome", values));
        QVERIFY2(ledger.perform("planCreate", {{"month", "2028-02"}, {"name", "Household"}, {"copyFrom", household}}), qPrintable(ledger.error()));
        Workspace reopened(path, legacyPath);
        const auto plans = reopened.snapshot().toMap().value("plans").toList();
        const auto copied = plans.last().toMap().value("income").toList().first().toMap();
        QCOMPARE(copied.value("due").toString(), QStringLiteral("2028-02-29"));
        QCOMPARE(copied.value("amount").toLongLong(), 50050);
        QVERIFY(copied.value("id") != entry.value("id"));
        QVERIFY2(reopened.perform("planStatus", {{"month", month}, {"planId", household}, {"status", "Draft"}}), qPrintable(reopened.error()));
        QCOMPARE(reopened.snapshot().toMap().value("transactions").toList().last().toMap().value("incomePlan"), entry.value("id"));
        QVERIFY2(reopened.perform("deleteTransactions", {{"ids", QVariantList{recorded.value("id")}}}), qPrintable(reopened.error()));
        QVERIFY2(reopened.perform("deletePlanIncome", values), qPrintable(reopened.error()));
        reopened.selectMonth(month);
        QCOMPARE(reopened.view().value("planPresentation").toMap().value("income").toString(), QStringLiteral("2,030"));
    }

    void tagsAndPlansPreserveFinancialLinks() {
        QTemporaryDir dir;
        const auto path = dir.filePath("workspace.json");
        const auto legacyPath = dir.filePath("ledger.json");
        Workspace ledger(path, legacyPath);
        QVERIFY2(ledger.perform("loadDemo"), qPrintable(ledger.error()));
        const auto sample = ledger.snapshot().toMap();
        const auto account = sample.value("accounts").toList().first().toMap().value("id");
        const auto month = ledger.month();
        QVERIFY(!ledger.perform("delete", {{"table", "accounts"}, {"id", account}}));
        QVERIFY(!ledger.perform("deletePlan", {{"month", month}}));
        QCOMPARE(ledger.snapshot().toMap(), sample);

        QVERIFY2(ledger.perform("tag", {{"name", "Testing"}}), qPrintable(ledger.error()));
        QVERIFY(!ledger.perform("tag", {{"name", "testing"}}));
        QVERIFY2(ledger.perform("transaction", {{"type", "Expense"}, {"name", "Tagged test expense"},
            {"account", account}, {"amount", "15"}, {"date", month + "-10"}, {"tags", "Testing, receipt"}}),
            qPrintable(ledger.error()));
        Workspace reopened(path, legacyPath);
        QVERIFY(reopened.view().value("tagChoices").toList().contains("Testing"));
        QVERIFY2(reopened.perform("tag", {{"previous", "Testing"}, {"name", "Verified"}}), qPrintable(reopened.error()));
        const auto transaction = [&reopened] { return reopened.snapshot().toMap().value("transactions").toList().last().toMap(); };
        QCOMPARE(transaction().value("tags").toList(), (QVariantList{"Verified", "receipt"}));
        QVERIFY2(reopened.perform("deleteTag", {{"name", "Verified"}}), qPrintable(reopened.error()));
        QCOMPARE(transaction().value("tags").toList(), QVariantList{"receipt"});
        QCOMPARE(transaction().value("amount").toLongLong(), 1500);
        QVERIFY(!reopened.view().value("tagChoices").toList().contains("Verified"));
        QVERIFY2(reopened.undo(), qPrintable(reopened.error()));
        QCOMPARE(transaction().value("tags").toList(), (QVariantList{"Verified", "receipt"}));

        QVERIFY2(reopened.perform("planCreate", {{"month", "2099-01"}}), qPrintable(reopened.error()));
        QVERIFY2(reopened.perform("planStatus", {{"month", "2099-01"}, {"status", "Finalized"}}), qPrintable(reopened.error()));
        QVERIFY(!reopened.perform("deletePlan", {{"month", "2099-01"}}));
        QVERIFY2(reopened.perform("planStatus", {{"month", "2099-01"}, {"status", "Draft"}}), qPrintable(reopened.error()));
        QVERIFY2(reopened.perform("deletePlan", {{"month", "2099-01"}}), qPrintable(reopened.error()));
        QCOMPARE(reopened.snapshot().toMap().value("plans"), sample.value("plans"));
    }

    void currencyConversionKeepsIntegerRounding() {
        QTemporaryDir dir;
        Workspace ledger(dir.filePath("workspace.json"), dir.filePath("ledger.json"));
        QCOMPARE(ledger.convert(1, 500000, 2, 2), 1);
        QCOMPARE(ledger.convert(-1, 500000, 2, 2), -1);
        QCOMPARE(ledger.convert(49, 1000000, 2, 0), 0);
        QCOMPARE(ledger.convert(50, 1000000, 2, 0), 1);
        QCOMPARE(ledger.convert(999999999, 999999999, 3, 0), 999999998);
        QCOMPARE(ledger.convert(1234, 3000000, 0, 3), 3702000);
        QCOMPARE(ledger.convert(10000000000000LL, 100000000000LL, 0, 3), std::numeric_limits<qint64>::max());
    }

    void localPreferencesAndTransactionValidation() {
        QTemporaryDir dir;
        const auto path = dir.filePath("workspace.json");
        const auto backup = dir.filePath("backup.json");
        Workspace ledger(path, dir.filePath("ledger.json"));
        const auto fields = ledger.form("settings", "").value("fields").toList();
        QVariantMap values;
        for (const auto &field : fields) {
            const auto data = field.toMap();
            values.insert(data.value("key").toString(), data.value("value"));
        }
        values.insert("theme", "light");
        values.insert("currency", "JPY");
        QVERIFY2(ledger.perform("settings", values), qPrintable(ledger.error()));
        QCOMPARE(ledger.view().value("appearance").toString(), QStringLiteral("light"));
        QVERIFY2(ledger.legacyAction("add", {"income", QStringLiteral("١٢٣"), "2026-12-01", "JPY payment"}), qPrintable(ledger.error()));
        QCOMPARE(ledger.legacySummary().toMap().value("incomeCents").toLongLong(), 123);
        const auto account = ledger.snapshot().toMap().value("accounts").toList().first().toMap().value("id");
        QVariantMap transaction{{"type", "Expense"}, {"name", "Receipt"}, {"account", account},
                                {"amount", "10"}, {"date", "2026-12-12"}, {"time", "26:70"}};
        QVERIFY(!ledger.perform("transaction", transaction));
        transaction.insert("time", "18:30");
        QVERIFY2(ledger.perform("transaction", transaction), qPrintable(ledger.error()));

        QVERIFY2(ledger.writeBackup(backup), qPrintable(ledger.error()));
        Workspace restored(dir.filePath("restored.json"), dir.filePath("missing.json"));
        QVERIFY2(restored.readBackup(backup), qPrintable(restored.error()));
        QCOMPARE(restored.snapshot(), ledger.snapshot());
    }

    void cloudJournalKeepsConcurrentBranchesAndRejectsStaleHeads() {
        const auto file = [](const QString &id, const QStringList &parents) {
            QJsonObject metadata{{"kind", "sync"}};
            for (qsizetype i = 0; i < parents.size(); ++i)
                metadata.insert("parent" + QString::number(i), parents.at(i));
            return QJsonObject{{"id", id}, {"appProperties", metadata}};
        };
        QJsonArray files{file("base", {}), file("laptop", {"base"}), file("desktop", {"base"})};
        QCOMPARE(CloudJournal::heads(files).size(), 2);
        QVERIFY(CloudJournal::descendsFrom(files, "desktop", "base"));
        QVERIFY(!CloudJournal::descendsFrom(files, "base", "desktop"));
        QVERIFY(!CloudJournal::descendsFrom(files, "desktop", "laptop"));
        files.append(file("chosen", {"laptop", "desktop"}));
        const auto heads = CloudJournal::heads(files);
        QCOMPARE(heads.size(), 1);
        QCOMPARE(heads.first().toObject().value("id").toString(), QStringLiteral("chosen"));
        QVERIFY(CloudJournal::descendsFrom(files, "chosen", "laptop"));
        QVERIFY(CloudJournal::descendsFrom(files, "chosen", "desktop"));
    }

    void cloudSnapshotsRequireTheRightPassphraseAndAnIntactEnvelope() {
        const QByteArray records = R"({"version":1,"records":[{"name":"Sample transaction","amount":12345}]})";
        const QByteArray passphrase = QByteArrayLiteral("a long passphrase for the test");
        const auto first = CloudBackup::seal(records, passphrase);
        const auto second = CloudBackup::seal(records, passphrase);
        QVERIFY(!first.isEmpty());
        QVERIFY(!second.isEmpty());
        QVERIFY(first != second);
        QVERIFY(!first.contains("Sample transaction"));
        QCOMPARE(CloudBackup::open(first, passphrase), records);
        QCOMPARE(CloudBackup::open(second, passphrase), records);
        QVERIFY(CloudBackup::open(first, "another passphrase").isEmpty());
        auto modified = first;
        modified[modified.size() - 1] = static_cast<char>(modified.back() ^ 1);
        QVERIFY(CloudBackup::open(modified, passphrase).isEmpty());
        QVERIFY(CloudBackup::open(first.first(30), passphrase).isEmpty());
    }

    void workplacesKeepTheirOwnRecords() {
        QTemporaryDir dir;
        const auto path = dir.filePath("workspace.json");
        Workspace workspace(path, dir.filePath("ledger.json"));
        QVERIFY(workspace.perform("loadDemo"));
        const auto primary = workspace.snapshot();
        QVERIFY(workspace.createWorkplace("Acme Studio"));
        const auto studio = workspace.workplace();
        QVERIFY(!studio.isEmpty());
        QCOMPARE(workspace.view().value("name").toString(), QString("Acme Studio"));
        QVERIFY(!workspace.view().value("hasRecords").toBool());
        QCOMPARE(workspace.workplaces().size(), 2);
        QVERIFY(workspace.selectWorkplace({}));
        QCOMPARE(workspace.snapshot(), primary);
        QVERIFY(workspace.selectWorkplace(studio));
        Workspace reopened(path, dir.filePath("ledger.json"));
        reopened.restoreWorkplace();
        QCOMPARE(reopened.workplace(), studio);
        QVERIFY(!reopened.view().value("hasRecords").toBool());
    }

    void nativeWindowOpensPlanningAndEditors() {
        QTemporaryDir dir;
        QVERIFY(write(dir.filePath("language"),"en"));
        Translator translator(dir.filePath("language"));
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());
        Workspace ledger(dir.filePath("workspace.json"),dir.filePath("ledger.json"));
        QVERIFY2(ledger.perform("loadDemo"),qPrintable(ledger.error()));

        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine,&QQmlEngine::warnings,this,[&](const QList<QQmlError> &errors){
            for(const auto &error : errors)
                warnings << error.toString();
        });
        engine.rootContext()->setContextProperty("translator",&translator);
        engine.rootContext()->setContextProperty("theme",&theme);
        engine.rootContext()->setContextProperty("workspace",&ledger);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY2(!engine.rootObjects().isEmpty(),qPrintable(warnings.join('\n')));
        auto *window=qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));
        const auto click = [window](QQuickItem *control) {
            QVERIFY(QQuickTest::qWaitForPolish(window));
            const auto center = control->mapToScene({control->width() / 2, control->height() / 2});
            QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, center.toPoint());
        };
        const auto clickNamed = [&](const QString &name) {
            auto *button = item(window->contentItem(), name);
            QVERIFY2(button && button->isVisible() && button->isEnabled(), qPrintable(name));
            click(button);
        };
        const auto visibleItem = [window](const QString &name) {
            auto *control = item(window->contentItem(), name);
            return control && control->isVisible();
        };
        auto *heading=item(window->contentItem(),"pageHeading");
        QVERIFY(heading);
        QTest::keyClick(window,Qt::Key_P,Qt::ControlModifier);
        QTRY_COMPARE(heading->property("text").toString(), QString("Monthly Planning"));
        const auto month = ledger.month();
        QVERIFY(!visibleItem("planDetailsHeading"));
        QVERIFY(!visibleItem("addPlanExpense"));
        QVERIFY(!visibleItem("addPlanIncome"));
        QTest::keyClick(window, Qt::Key_BracketRight);
        QTRY_VERIFY(ledger.month() != month);
        QTest::keyClick(window, Qt::Key_BracketLeft);
        QTRY_COMPARE(ledger.month(), month);
        const auto samplePlanCard = "planCard_" + ledger.view().value("activePlanId").toString();
        QVERIFY(visibleItem(samplePlanCard));
        QVERIFY(!visibleItem("planDetailsHeading"));
        clickNamed(samplePlanCard);
        QTRY_VERIFY(visibleItem("planDetailsHeading"));
        QVERIFY(!visibleItem(samplePlanCard));
        auto *expected = item(window->contentItem(), "planExpectedField");
        QVERIFY(expected && expected->isVisible());
        expected->forceActiveFocus();
        QTest::keyClick(window, Qt::Key_A, Qt::ControlModifier);
        for (const auto digit : QByteArray("50123.45"))
            QTest::keyClick(window, digit);
        QTest::keyClick(window, Qt::Key_Return);
        const auto plans = ledger.snapshot().toMap().value("plans").toList();
        QCOMPARE(plans.first().toMap().value("items").toList().first().toMap().value("expected").toLongLong(), 5012345);

        QTest::keyClick(window,Qt::Key_B,Qt::ControlModifier);
        QTRY_COMPARE(heading->property("text").toString(), QString("Budgets"));
        QTest::keyClick(window,Qt::Key_N,Qt::ControlModifier);
        auto *editor=window->findChild<QObject *>("financeEditor");
        QVERIFY(editor);
        QTRY_VERIFY(editor->property("opened").toBool());
        QTest::keyClick(window,Qt::Key_Escape);
        QTRY_VERIFY(!editor->property("visible").toBool());
        const QList<QPair<QString, QString>> pages{
            {"dashboard", "Dashboard"}, {"planning", "Monthly Planning"},
            {"transactions", "Transactions"}, {"accounts", "Accounts & Wallets"},
            {"recurring", "Recurring Expenses"}, {"budgets", "Budgets"},
            {"goals", "Savings Goals"}, {"loans", "Loans & Debts"},
            {"bills", "Bills & Subscriptions"}, {"reports", "Reports & Analytics"},
            {"categories", "Categories & Tags"}, {"settings", "Settings"}
        };
        for (const auto &[key, title] : pages) {
            auto *entry = item(window->contentItem(), "nav_" + key);
            QVERIFY2(entry && entry->isVisible(), qPrintable(key));
            const auto center = entry->mapToScene({entry->width() / 2, entry->height() / 2});
            QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, center.toPoint());
            QTRY_COMPARE(heading->property("text").toString(), title);
        }
        const auto clickMenu = [&](const QString &buttonName, const QString &menuName, const QString &actionName) {
            auto *button = item(window->contentItem(), buttonName);
            QVERIFY2(button && button->isVisible() && button->isEnabled(), qPrintable(buttonName));
            auto *menu = button->findChild<QObject *>(menuName);
            QVERIFY2(menu, qPrintable(menuName));
            auto *scroll = item(window->contentItem(), "financeScroller");
            QVERIFY(scroll);
            auto *flick = scroll->property("contentItem").value<QQuickItem *>();
            QVERIFY(flick);
            const auto centerY = [&] {
                return button->mapToItem(flick, {button->width() / 2, button->height() / 2}).y();
            };
            if (centerY() < 0 || centerY() >= flick->height()) {
                const auto position = flick->property("contentY").toReal();
                const auto start = flick->property("originY").toReal();
                const auto maximum = start + std::max(0.0, flick->property("contentHeight").toReal() - flick->height());
                flick->setProperty("contentY", std::clamp(position + centerY() - flick->height() / 2, start, maximum));
                QTRY_VERIFY(centerY() >= 0 && centerY() < flick->height());
            }
            QVERIFY(!menu->property("opened").toBool());
            click(button);
            QTRY_VERIFY(menu->property("opened").toBool());
            auto *option = item(window->contentItem(), actionName);
            QVERIFY2(option && option->isVisible() && option->isEnabled() && option->width() > 0, qPrintable(actionName));
            click(option);
        };
        const auto clickRowMenu = [&](const QString &record, const QString &action) {
            clickMenu("rowOptions_" + record, "rowMenu_" + record, "menuAction_" + action);
        };
        const auto clickPlanMenu = [&](const QString &action) {
            clickMenu("monthlyPlanOptions", "monthlyPlanMenu", action);
        };
        click(item(window->contentItem(), "nav_categories"));
        auto *addCategory = item(window->contentItem(), "addCategoryButton");
        QVERIFY(addCategory);
        click(addCategory);
        QTRY_VERIFY(editor->property("opened").toBool());
        auto *nameField = item(window->contentItem(), "financeField_name");
        QVERIFY(nameField);
        nameField->forceActiveFocus();
        for (const char c : QByteArray("qa category"))
            QTest::keyClick(window, c);
        QCOMPARE(nameField->property("text").toString(), QStringLiteral("qa category"));
        auto *saveCategory = item(window->contentItem(), "saveFinanceEditor");
        QVERIFY(saveCategory);
        click(saveCategory);
        QVERIFY2(ledger.error().isEmpty(), qPrintable(ledger.error()));
        QTRY_VERIFY(!editor->property("visible").toBool());

        const auto category = [&ledger] {
            const auto records = ledger.snapshot().toMap().value("categories").toList();
            for (const auto &record : records)
                if (record.toMap().value("name").toString().startsWith("qa category"))
                    return record.toMap();
            return QVariantMap{};
        };
        QCOMPARE(category().value("name").toString(), QStringLiteral("qa category"));
        const auto categoryId = category().value("id").toString();
        auto *search = item(window->contentItem(), "categorySearch");
        QVERIFY(search);
        search->forceActiveFocus();
        for (const char c : QByteArray("qa category"))
            QTest::keyClick(window, c);
        clickRowMenu(categoryId, "category");
        QTRY_VERIFY(editor->property("opened").toBool());
        nameField = item(window->contentItem(), "financeField_name");
        QVERIFY(nameField);
        nameField->forceActiveFocus();
        QTest::keyClick(window, Qt::Key_A, Qt::ControlModifier);
        for (const char c : QByteArray("qa category renamed"))
            QTest::keyClick(window, c);
        QCOMPARE(nameField->property("text").toString(), QStringLiteral("qa category renamed"));
        saveCategory = item(window->contentItem(), "saveFinanceEditor");
        QVERIFY(saveCategory);
        click(saveCategory);
        QVERIFY2(ledger.error().isEmpty(), qPrintable(ledger.error()));
        QTRY_VERIFY(!editor->property("visible").toBool());
        QCOMPARE(category().value("name").toString(), QStringLiteral("qa category renamed"));
        clickRowMenu(categoryId, "categoryArchive");
        QVERIFY(category().value("archived").toBool());
        clickRowMenu(categoryId, "categoryArchive");
        QVERIFY(!category().value("archived").toBool());

        clickRowMenu(categoryId, "deleteTableRecord");
        auto *confirmation = window->findChild<QObject *>("financeConfirmation");
        QVERIFY(confirmation);
        QTRY_VERIFY(confirmation->property("opened").toBool());
        auto *confirmButton = item(window->contentItem(), "confirmFinanceAction");
        QVERIFY(confirmButton);
        click(confirmButton);
        QTRY_VERIFY(category().isEmpty());
        QTRY_VERIFY(!confirmation->property("visible").toBool());

        click(item(window->contentItem(), "nav_budgets"));
        QTRY_COMPARE(heading->property("text").toString(), QString("Budgets"));
        auto *addBudget = item(window->contentItem(), "groupAction_budget");
        QVERIFY(addBudget && addBudget->isVisible());
        click(addBudget);
        QTRY_VERIFY(editor->property("opened").toBool());
        auto *limitField = item(window->contentItem(), "financeField_limit");
        QVERIFY(limitField);
        limitField->forceActiveFocus();
        for (const char c : QByteArray("1234.56"))
            QTest::keyClick(window, c);
        auto *quickAdd = item(window->contentItem(), "quickAddCategory");
        QVERIFY(quickAdd && quickAdd->isVisible());
        click(quickAdd);
        auto *quickDialog = window->findChild<QObject *>("quickCategoryDialog");
        QVERIFY(quickDialog);
        QTRY_VERIFY(quickDialog->property("opened").toBool());
        auto *quickName = item(window->contentItem(), "quickCategoryName");
        QVERIFY(quickName);
        quickName->forceActiveFocus();
        for (const char c : QByteArray("qa category in budget"))
            QTest::keyClick(window, c);
        QTest::keyClick(window, Qt::Key_Return);
        QTRY_VERIFY(!quickDialog->property("visible").toBool());
        QVERIFY(!category().isEmpty());
        const auto budgetCategory = category().value("id").toString();
        limitField = item(window->contentItem(), "financeField_limit");
        QVERIFY(limitField);
        QCOMPARE(limitField->property("text").toString(), QStringLiteral("1234.56"));
        auto *budgetChoice = item(window->contentItem(), "financeChoice_category");
        QVERIFY(budgetChoice);
        QCOMPARE(budgetChoice->property("currentValue").toString(), budgetCategory);
        auto *saveBudget = item(window->contentItem(), "saveFinanceEditor");
        QVERIFY(saveBudget);
        click(saveBudget);
        QVERIFY2(ledger.error().isEmpty(), qPrintable(ledger.error()));
        QTRY_VERIFY(!editor->property("visible").toBool());
        const auto budgets = ledger.snapshot().toMap().value("budgets").toList();
        const auto addedBudget = std::find_if(budgets.cbegin(), budgets.cend(), [&](const QVariant &record) {
            return record.toMap().value("category").toString() == budgetCategory;
        });
        QVERIFY(addedBudget != budgets.cend());
        QCOMPARE(addedBudget->toMap().value("limit").toLongLong(), 123456);

        const auto changeName = [&](const QByteArray &name) {
            auto *field = item(window->contentItem(), "financeField_name");
            QVERIFY(field && field->isVisible());
            field->forceActiveFocus();
            QTest::keyClick(window, Qt::Key_A, Qt::ControlModifier);
            for (const char c : name)
                QTest::keyClick(window, c);
            clickNamed("saveFinanceEditor");
            QVERIFY2(ledger.error().isEmpty(), qPrintable(ledger.error()));
            QTRY_VERIFY(!editor->property("visible").toBool());
        };
        const auto confirmRemoval = [&] {
            QTRY_VERIFY(confirmation->property("opened").toBool());
            clickNamed("confirmFinanceAction");
            QVERIFY2(ledger.error().isEmpty(), qPrintable(ledger.error()));
            QTRY_VERIFY(!confirmation->property("visible").toBool());
        };

        clickNamed("nav_categories");
        clickNamed("showTagsButton");
        clickNamed("addTagButton");
        QTRY_VERIFY(editor->property("opened").toBool());
        changeName("qa tag");
        clickRowMenu("qa tag", "tag");
        QTRY_VERIFY(editor->property("opened").toBool());
        changeName("qa edited tag");
        clickRowMenu("qa edited tag", "deleteTableRecord");
        confirmRemoval();
        QVERIFY(!ledger.view().value("tagChoices").toList().contains("qa edited tag"));

        clickNamed("nav_transactions");
        auto *datePicker = window->findChild<QObject *>("ledgerDatePicker");
        QVERIFY(datePicker);
        clickNamed("calendarButton_transactionFrom");
        QTRY_VERIFY(datePicker->property("opened").toBool());
        const auto today = ledger.view().value("today").toString();
        clickNamed("calendarDay_" + today);
        QTRY_VERIFY(!datePicker->property("visible").toBool());
        auto *fromField = item(window->contentItem(), "transactionFrom");
        QVERIFY(fromField);
        QCOMPARE(fromField->property("text").toString(), today);
        clickNamed("calendarButton_transactionFrom");
        QTRY_VERIFY(datePicker->property("opened").toBool());
        clickNamed("calendarClearDate");
        QTRY_VERIFY(!datePicker->property("visible").toBool());
        QVERIFY(fromField->property("text").toString().isEmpty());

        const auto firstTransaction = ledger.view().value("transactions").toMap().value("rows").toList().first().toMap().value("id").toString();
        const auto loanFixtures = ledger.snapshot().toMap();
        const auto sampleLoanId = loanFixtures.value("loans").toList().first().toMap().value("id").toString();
        const auto loanAccounts = loanFixtures.value("accounts").toList();
        const auto cashAccount = loanAccounts.first().toMap().value("id").toString();
        const auto debtAccount = loanAccounts.last().toMap().value("id").toString();
        QVariantMap debt{{"name", "Paid-off test loan"}, {"type", "Personal loan"}, {"direction", "Owed by me"},
                         {"principal", "100"}, {"installment", "50"}, {"frequency", "Monthly"}, {"account", debtAccount}};
        QVERIFY2(ledger.perform("loan", debt), qPrintable(ledger.error()));
        const auto closedLoan = ledger.snapshot().toMap().value("loans").toList().last().toMap().value("id").toString();
        QVERIFY2(ledger.perform("transaction", {{"type", "Repayment"}, {"name", "Test full payoff"}, {"amount", "100"},
            {"account", cashAccount}, {"to", debtAccount}, {"loan", closedLoan}, {"date", ledger.month() + "-02"}}), qPrintable(ledger.error()));
        debt.insert("name", "Outstanding test debt");
        QVERIFY2(ledger.perform("loan", debt), qPrintable(ledger.error()));
        const auto openLoan = ledger.snapshot().toMap().value("loans").toList().last().toMap().value("id").toString();
        const auto monthPlan = ledger.view().value("activePlanId").toString();
        const auto household = ledger.snapshot().toMap().value("plans").toList().first().toMap();
        const auto expenses = household.value("items").toList();
        const auto carService = std::find_if(expenses.cbegin(), expenses.cend(), [](const QVariant &record) {
            return record.toMap().value("name").toString() == QStringLiteral("Car service");
        });
        QVERIFY(carService != expenses.cend());
        const auto commitmentFields = carService->toMap();
        const auto carId = commitmentFields.value("id").toString();
        QVERIFY2(ledger.perform("planCreate", {{"month", ledger.month()}, {"name", "Travel test"}}), qPrintable(ledger.error()));
        const auto travelPlan = ledger.view().value("activePlanId").toString();
        QVERIFY2(ledger.perform("planItem", {{"month", ledger.month()}, {"planId", travelPlan}, {"name", "Hotel test"},
            {"type", "One-time"}, {"priority", "Important"}, {"expected", "300"}}), qPrintable(ledger.error()));
        const auto travelExpense = ledger.snapshot().toMap().value("plans").toList().last().toMap().value("items").toList().last().toMap().value("id").toString();
        QVERIFY2(ledger.perform("planIncome", {{"month", ledger.month()}, {"planId", travelPlan},
            {"name", "Freelance trip income"}, {"amount", "650"}, {"due", ledger.month() + "-06"}}), qPrintable(ledger.error()));
        const auto incomeEntry = ledger.snapshot().toMap().value("plans").toList().last().toMap().value("income").toList().last().toMap().value("id").toString();
        const auto choiceIndex = [&](const QString &name, const QString &value) {
            int index = -1;
            if (auto *choice = item(window->contentItem(), name))
                QMetaObject::invokeMethod(choice, "indexOfValue", Q_RETURN_ARG(int, index), Q_ARG(QVariant, QVariant(value)));
            return index;
        };
        const auto choose = [&](const QString &name, const QString &value) {
            auto *choice = item(window->contentItem(), name);
            QVERIFY2(choice && choice->isVisible(), qPrintable(name));
            const int index = choiceIndex(name, value);
            QVERIFY2(index >= 0, qPrintable(name + " / " + value));
            click(choice);
            auto *popup = choice->property("popup").value<QObject *>();
            QVERIFY(popup);
            QTRY_VERIFY(popup->property("opened").toBool());
            QTest::keyClick(window, Qt::Key_Home);
            for (int i = 0; i < index; ++i)
                QTest::keyClick(window, Qt::Key_Down);
            QTest::keyClick(window, Qt::Key_Return);
            QTRY_COMPARE(choice->property("currentValue").toString(), value);
            QTRY_VERIFY(!popup->property("visible").toBool());
        };

        clickNamed("groupAction_transaction");
        QTRY_VERIFY(editor->property("opened").toBool());
        QVERIFY(visibleItem("financeChoice_planGroup"));
        QVERIFY(!visibleItem("financeChoice_plan"));
        QVERIFY(!visibleItem("financeField_description"));
        choose("financeChoice_planGroup", travelPlan);
        QCOMPARE(choiceIndex("financeChoice_plan", carId), -1);
        QVERIFY(choiceIndex("financeChoice_plan", travelExpense) > 0);
        choose("financeChoice_planGroup", monthPlan);
        QCOMPARE(choiceIndex("financeChoice_plan", travelExpense), -1);
        choose("financeChoice_plan", carId);
        QCOMPARE(item(window->contentItem(), "financeChoice_plan")->property("currentText").toString(),
                 QStringLiteral("Car service · ") + commitmentFields.value("due").toString());
        QCOMPARE(item(window->contentItem(), "financeField_name")->property("text").toString(), QStringLiteral("Car service"));
        QCOMPARE(item(window->contentItem(), "financeField_amount")->property("text").toString(), QStringLiteral("18000.00"));
        QCOMPARE(item(window->contentItem(), "financeField_date")->property("text").toString(), commitmentFields.value("due").toString());
        QCOMPARE(item(window->contentItem(), "financeChoice_account")->property("currentValue"), commitmentFields.value("account"));
        QCOMPARE(item(window->contentItem(), "financeChoice_category")->property("currentValue"), commitmentFields.value("category"));
        clickNamed("transactionDetailsButton");
        auto *description = item(window->contentItem(), "financeField_description");
        QVERIFY(description && description->isVisible());
        description->forceActiveFocus();
        for (const char c : QByteArray("test info"))
            QTest::keyClick(window, c);
        clickNamed("transactionDetailsButton");
        QVERIFY(!visibleItem("financeField_description"));
        clickNamed("saveFinanceEditor");
        QVERIFY2(ledger.error().isEmpty(), qPrintable(ledger.error()));
        QTRY_VERIFY(!editor->property("visible").toBool());
        const auto linked = ledger.snapshot().toMap().value("transactions").toList().last().toMap();
        QCOMPARE(linked.value("plan").toString(), carId);
        QCOMPARE(linked.value("description").toString(), QStringLiteral("test info"));

        clickNamed("groupAction_transaction");
        QTRY_VERIFY(editor->property("opened").toBool());
        choose("financeChoice_type", "Income");
        QVERIFY(!visibleItem("financeChoice_plan"));
        QCOMPARE(choiceIndex("financeChoice_planGroup", monthPlan), -1);
        choose("financeChoice_planGroup", travelPlan);
        QCOMPARE(choiceIndex("financeChoice_plan", travelExpense), -1);
        choose("financeChoice_plan", incomeEntry);
        QCOMPARE(item(window->contentItem(), "financeField_name")->property("text").toString(), QStringLiteral("Freelance trip income"));
        QCOMPARE(item(window->contentItem(), "financeField_amount")->property("text").toString(), QStringLiteral("650.00"));
        QCOMPARE(item(window->contentItem(), "financeField_date")->property("text").toString(), ledger.month() + "-06");
        choose("financeChoice_account", commitmentFields.value("account").toString());
        clickNamed("saveFinanceEditor");
        QVERIFY2(ledger.error().isEmpty(), qPrintable(ledger.error()));
        QTRY_VERIFY(!editor->property("visible").toBool());
        const auto incomeReceipt = ledger.snapshot().toMap().value("transactions").toList().last().toMap();
        QCOMPARE(incomeReceipt.value("incomePlan").toString(), incomeEntry);
        QVERIFY(incomeReceipt.value("plan").toString().isEmpty());

        clickNamed("groupAction_transaction");
        QTRY_VERIFY(editor->property("opened").toBool());
        choose("financeChoice_type", "Repayment");
        QCOMPARE(item(window->contentItem(), "financeChoice_type")->property("currentText").toString(), QStringLiteral("Loan & debt"));
        QVERIFY(visibleItem("financeChoice_loan"));
        QVERIFY(choiceIndex("financeChoice_loan", sampleLoanId) > 0);
        QCOMPARE(choiceIndex("financeChoice_loan", closedLoan), -1);
        choose("financeChoice_loan", openLoan);
        QCOMPARE(item(window->contentItem(), "financeChoice_to")->property("currentValue").toString(), debtAccount);
        QCOMPARE(item(window->contentItem(), "financeField_amount")->property("text").toString(), QStringLiteral("50.00"));
        choose("financeChoice_account", cashAccount);
        clickNamed("saveFinanceEditor");
        QVERIFY2(ledger.error().isEmpty(), qPrintable(ledger.error()));
        QTRY_VERIFY(!editor->property("visible").toBool());
        const auto payment = ledger.snapshot().toMap();
        const auto repayment = payment.value("transactions").toList().last().toMap();
        QCOMPARE(repayment.value("loan").toString(), openLoan);
        QCOMPARE(payment.value("loans").toList().last().toMap().value("payments").toList().first().toMap().value("principal").toLongLong(), 5000);

        clickRowMenu(firstTransaction, "transaction");
        QTRY_VERIFY(editor->property("opened").toBool());
        auto *transactionDate = item(window->contentItem(), "financeField_date");
        QVERIFY(transactionDate);
        transactionDate->forceActiveFocus();
        QTest::keyClick(window, Qt::Key_A, Qt::ControlModifier);
        for (const char c : QByteArray("2028-01-31"))
            QTest::keyClick(window, c);
        QCOMPARE(transactionDate->property("text").toString(), QStringLiteral("2028-01-31"));
        const auto openTransactionCalendar = [&] {
            auto *button = item(window->contentItem(), "calendarButton_financeField_date");
            QVERIFY(button && button->isVisible() && button->isEnabled());
            button->forceActiveFocus();
            QTRY_VERIFY(button->hasActiveFocus());
            QTest::keyClick(window, Qt::Key_Space);
            QTRY_VERIFY(datePicker->property("opened").toBool());
        };
        openTransactionCalendar();
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!datePicker->property("visible").toBool());
        QVERIFY(editor->property("opened").toBool());
        openTransactionCalendar();
        clickNamed("calendarNextMonth");
        clickNamed("calendarDay_2028-02-29");
        QTRY_VERIFY(!datePicker->property("visible").toBool());
        QCOMPARE(transactionDate->property("text").toString(), QStringLiteral("2028-02-29"));
        changeName("qa edited transaction");
        const auto transactions = ledger.snapshot().toMap().value("transactions").toList();
        const auto editedTransaction = std::find_if(transactions.cbegin(), transactions.cend(), [&](const QVariant &record) {
            return record.toMap().value("id").toString() == firstTransaction;
        });
        QVERIFY(editedTransaction != transactions.cend());
        QCOMPARE(editedTransaction->toMap().value("date").toString(), QStringLiteral("2028-02-29"));
        clickRowMenu(firstTransaction, "deleteTableRecord");
        confirmRemoval();
        QVERIFY(!item(window->contentItem(), "rowOptions_" + firstTransaction));
        QVERIFY2(ledger.perform("deleteTransactions", {{"ids", QVariantList{linked.value("id"), incomeReceipt.value("id")}}}), qPrintable(ledger.error()));
        QVERIFY2(ledger.perform("deletePlan", {{"month", ledger.month()}, {"planId", travelPlan}}), qPrintable(ledger.error()));

        clickNamed("nav_accounts");
        clickNamed("groupAction_account");
        QTRY_VERIFY(editor->property("opened").toBool());
        changeName("qa account");
        const auto createdAccount = ledger.snapshot().toMap().value("accounts").toList().last().toMap().value("id").toString();
        clickRowMenu(createdAccount, "account");
        QTRY_VERIFY(editor->property("opened").toBool());
        changeName("qa edited account");
        clickRowMenu(createdAccount, "deleteTableRecord");
        confirmRemoval();
        QVERIFY(!item(window->contentItem(), "rowOptions_" + createdAccount));

        clickNamed("nav_planning");
        QVERIFY(!visibleItem("planDetailsHeading"));
        clickNamed(samplePlanCard);
        QTRY_VERIFY(visibleItem("planDetailsHeading"));
        clickPlanMenu("editMonthlyPlan");
        QTRY_VERIFY(editor->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!editor->property("visible").toBool());
        ledger.selectMonth("2099-01");
        auto *addPlan = item(window->contentItem(), "addMonthlyPlan");
        QVERIFY(addPlan);
        addPlan->parentItem()->ensurePolished();
        clickNamed("addMonthlyPlan");
        QTRY_VERIFY(editor->property("opened").toBool());
        changeName("qa first plan");
        QTRY_VERIFY(ledger.view().value("hasPlan").toBool());
        const auto firstPlan = ledger.view().value("activePlanId").toString();
        QVERIFY(visibleItem("planCard_" + firstPlan));
        QVERIFY(!visibleItem("planDetailsHeading"));
        clickNamed("addMonthlyPlan");
        QTRY_VERIFY(editor->property("opened").toBool());
        changeName("qa second plan");
        const auto secondPlan = ledger.view().value("activePlanId").toString();
        QVERIFY(secondPlan != firstPlan);
        QCOMPARE(ledger.view().value("planCards").toList().size(), 2);
        QVERIFY(!visibleItem("planDetailsHeading"));
        clickNamed("planCard_" + secondPlan);
        QCOMPARE(ledger.view().value("activePlanId").toString(), secondPlan);
        QVERIFY(visibleItem("planDetailsHeading"));
        QVERIFY(!visibleItem("planCard_" + firstPlan));
        clickNamed("backToPlanCards");
        QVERIFY(visibleItem("planCard_" + firstPlan));
        QVERIFY(!visibleItem("planDetailsHeading"));
        clickNamed("planCard_" + firstPlan);
        QCOMPARE(ledger.view().value("activePlanId").toString(), firstPlan);
        auto *planHeading = item(window->contentItem(), "planDetailsHeading");
        QVERIFY(planHeading && planHeading->isVisible());
        QCOMPARE(planHeading->property("text").toString(), QStringLiteral("qa first plan"));
        clickNamed("addPlanIncome");
        QTRY_VERIFY(editor->property("opened").toBool());
        auto *incomeAmount = item(window->contentItem(), "financeField_amount");
        QVERIFY(incomeAmount && incomeAmount->isVisible());
        incomeAmount->forceActiveFocus();
        for (const char digit : QByteArray("125.50"))
            QTest::keyClick(window, digit);
        changeName("qa expected income");
        const auto forecastIncome = [&ledger] { return ledger.view().value("planPresentation").toMap().value("income").toString(); };
        QCOMPARE(forecastIncome(), QStringLiteral("125.50"));
        const auto incomeRows = ledger.view().value("planIncome").toMap().value("rows").toList();
        QCOMPARE(incomeRows.size(), 1);
        const auto incomeId = incomeRows.first().toMap().value("id").toString();
        clickRowMenu(incomeId, "planIncome");
        QTRY_VERIFY(editor->property("opened").toBool());
        changeName("qa revised income");
        clickRowMenu(incomeId, "deletePlanIncome");
        confirmRemoval();
        QCOMPARE(forecastIncome(), QStringLiteral("0"));
        auto *addExpense = item(window->contentItem(), "addPlanExpense");
        QVERIFY(addExpense);
        addExpense->parentItem()->ensurePolished();
        clickNamed("addPlanExpense");
        QTRY_VERIFY(editor->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!editor->property("visible").toBool());
        const auto selectedPlan = [&ledger] {
            const auto plans = ledger.snapshot().toMap().value("plans").toList();
            for (const auto &plan : plans)
                if (plan.toMap().value("id").toString() == ledger.view().value("activePlanId").toString())
                    return plan.toMap();
            return QVariantMap{};
        };
        const auto commitment = selectedPlan().value("items").toList().first().toMap().value("id").toString();
        clickRowMenu(commitment, "item");
        QTRY_VERIFY(editor->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!editor->property("visible").toBool());
        const auto before = selectedPlan().value("items").toList().size();
        clickRowMenu(commitment, "deleteCommitment");
        confirmRemoval();
        QCOMPARE(selectedPlan().value("items").toList().size(), before - 1);
        clickPlanMenu("deleteMonthlyPlan");
        confirmRemoval();
        QCOMPARE(ledger.view().value("activePlanId").toString(), secondPlan);
        QCOMPARE(ledger.view().value("planCards").toList().size(), 1);
        QVERIFY(!visibleItem("planDetailsHeading"));
        QVERIFY(visibleItem("planCard_" + secondPlan));
        QVERIFY(!item(window->contentItem(), "planCard_" + firstPlan));

        window->setMinimumWidth(0);
        window->resize(393, 820);
        QTRY_VERIFY(visibleItem("openPhoneNavigation"));

        clickNamed("mobileNav_home");
        auto *mobileBalance = item(window->contentItem(), "mobileAvailableBalance");
        QVERIFY(mobileBalance && mobileBalance->isVisible());
        QCOMPARE(mobileBalance->property("text").toString(), ledger.view().value("dashboardSummary").toMap().value("available").toString());
        clickNamed("mobileDashboardMonth");
        auto *monthPicker = window->findChild<QObject *>("mobileMonthPicker");
        QVERIFY(monthPicker);
        QTRY_VERIFY(monthPicker->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!monthPicker->property("visible").toBool());
        auto *scrollView = item(window->contentItem(), "financeScroller");
        QVERIFY(scrollView);
        auto *flickable = scrollView->property("contentItem").value<QObject *>();
        QVERIFY(flickable);
        QTRY_VERIFY(flickable->property("contentHeight").toReal() > flickable->property("height").toReal());
        const auto initialY = flickable->property("contentY").toReal();
        auto *touch = QTest::createTouchDevice();
        const auto swipeStart = scrollView->mapToScene(QPointF(scrollView->width() / 2, scrollView->height() * 0.8)).toPoint();
        const auto swipeMiddle = swipeStart - QPoint(0, 45);
        const auto swipeEnd = swipeStart - QPoint(0, 150);
        QTest::touchEvent(window, touch).press(0, swipeStart, window);
        QTest::touchEvent(window, touch).move(0, swipeMiddle, window);
        QTest::touchEvent(window, touch).move(0, swipeEnd, window);
        QTest::touchEvent(window, touch).release(0, swipeEnd, window);
        QTRY_VERIFY(flickable->property("contentY").toReal() > initialY);
        QVERIFY(!visibleItem("mobileAddTransaction"));
        const auto checkSelection = [&](const QString &key) {
            for (const QString &tab : QStringList{"home", "plan", "categories", "reports", "transactions", "menu"}) {
                auto *indicator = item(window->contentItem(), "mobileNavIndicator_" + tab);
                auto *glyph = item(window->contentItem(), "mobileNavGlyph_" + tab);
                QVERIFY(indicator && glyph);
                QVERIFY(indicator->width() >= 36);
                const auto center = [](QQuickItem *control) {
                    return control->mapToScene(QPointF(control->width() / 2, control->height() / 2));
                };
                QVERIFY(QLineF(center(indicator), center(glyph)).length() < 1.0);
                const auto selected = indicator->parentItem()->parentItem()->property("selected");
                QVERIFY(selected.isValid());
                QCOMPARE(selected.toBool(), tab == key);
            }
        };
        const auto writeField = [&](const QString &name, const QByteArray &value) {
            auto *field = item(window->contentItem(), name);
            QVERIFY(field && field->isVisible());
            field->forceActiveFocus();
            QTRY_VERIFY(field->hasActiveFocus());
            QTest::keyClick(window, Qt::Key_A, Qt::ControlModifier);
            for (const char character : value)
                QTest::keyClick(window, character);
        };
        const auto updateEditorField = [&](const QString &key, const QVariant &value) {
            QVERIFY(QMetaObject::invokeMethod(window, "setField", Q_ARG(QVariant, key), Q_ARG(QVariant, value)));
        };
        clickNamed("mobileNav_transactions");
        QTRY_VERIFY(visibleItem("mobileTransactionsHeading"));
        clickNamed("mobileTransactionCreate");
        QTRY_VERIFY(editor->property("opened").toBool());
        QVERIFY(editor->property("transactionSheet").toBool());
        QVERIFY(editor->property("y").toReal() > 0);
        const auto account = ledger.snapshot().toMap().value("accounts").toList().first().toMap().value("id");
        updateEditorField("account", account);
        writeField("financeField_amount", "42.50");
        writeField("financeField_name", "mobile lunch");
        clickNamed("saveFinanceEditor");
        QTRY_VERIFY(!editor->property("visible").toBool());
        const auto transaction = ledger.snapshot().toMap().value("transactions").toList().last().toMap();
        QCOMPARE(transaction.value("name").toString(), QStringLiteral("mobile lunch"));
        QCOMPARE(transaction.value("amount").toInt(), 4250);
        clickNamed("mobileTransactionFilters");
        QTRY_VERIFY(visibleItem("transactionFrom"));
        checkSelection("transactions");
        clickNamed("mobileNav_plan");
        QTRY_VERIFY(visibleItem("mobilePlanAdd"));
        clickNamed("mobilePlanAdd");
        QTRY_VERIFY(editor->property("opened").toBool());
        QVERIFY(editor->property("planScreen").toBool());
        clickNamed("mobileNewPlanMonth");
        writeField("planMonthInput", "2099-02");
        QTest::keyClick(window, Qt::Key_Return);
        auto *monthEditor = window->findChild<QObject *>("mobileMonthPicker");
        QTRY_VERIFY(monthEditor && !monthEditor->property("visible").toBool());
        writeField("mobileNewPlanName", "mobile February plan");
        writeField("mobileNewPlanIncomeName", "mobile salary");
        writeField("mobileNewPlanIncomeAmount", "2000");
        writeField("mobileNewPlanExpenseName", "mobile bills");
        writeField("mobileNewPlanExpenseAmount", "65.25");
        writeField("mobileNewPlanExpenseDay", "31");
        clickNamed("saveFinanceEditor");
        QTRY_VERIFY(!editor->property("visible").toBool());
        QCOMPARE(ledger.month(), QStringLiteral("2099-02"));
        const auto mobilePlan = ledger.snapshot().toMap().value("plans").toList().last().toMap();
        QCOMPARE(mobilePlan.value("name").toString(), QStringLiteral("mobile February plan"));
        QCOMPARE(mobilePlan.value("income").toList().first().toMap().value("amount").toInt(), 200000);
        const auto expense = mobilePlan.value("items").toList().first().toMap();
        QCOMPARE(expense.value("expected").toInt(), 6525);
        QCOMPARE(expense.value("due").toString(), QStringLiteral("2099-02-28"));
        clickNamed("mobileNav_categories");
        auto *categoryOverview = item(window->contentItem(), "mobileCategoriesOverview");
        QTRY_VERIFY(categoryOverview && categoryOverview->isVisible());
        QCOMPARE(categoryOverview->property("caption").toString(), QString("spent"));
        clickNamed("mobileCategorySwitch");
        QTRY_COMPARE(categoryOverview->property("caption").toString(), QString("expected"));
        clickNamed("mobileCategorySwitch");
        clickNamed("mobileAddCategory");
        QTRY_VERIFY(editor->property("opened").toBool());
        QVERIFY(editor->property("categoryScreen").toBool());
        writeField("mobileNewCategoryName", "mobile gifts");
        writeField("mobileNewCategoryBudget", "10000");
        updateEditorField("icon", QString("gift"));
        updateEditorField("color", QString("#7eddd1"));
        clickNamed("saveFinanceEditor");
        QTRY_VERIFY(!editor->property("visible").toBool());
        const auto mobileCategory = ledger.snapshot().toMap().value("categories").toList().last().toMap();
        QCOMPARE(mobileCategory.value("name").toString(), QStringLiteral("mobile gifts"));
        QCOMPARE(mobileCategory.value("icon").toString(), QStringLiteral("gift"));
        QCOMPARE(mobileCategory.value("color").toString(), QStringLiteral("#7eddd1"));
        const auto budget = ledger.snapshot().toMap().value("budgets").toList().last().toMap();
        QCOMPARE(budget.value("category"), mobileCategory.value("id"));
        QCOMPARE(budget.value("limit").toInt(), 1000000);
        clickNamed("mobileNav_reports");
        QTRY_VERIFY(visibleItem("mobileReportsHeading"));
        clickNamed("mobileReportChange");
        QTRY_VERIFY(visibleItem("reportFrom"));
        checkSelection("reports");
        QVERIFY(!visibleItem("nav_settings"));
        clickNamed("openPhoneNavigation");
        QTRY_VERIFY(visibleItem("mobileMenuHeading"));
        checkSelection("menu");
        clickNamed("mobileMenuSettings");
        QTRY_COMPARE(heading->property("text").toString(), QStringLiteral("Settings"));

        auto *mobileDrawer = window->findChild<QObject *>("phoneNavigationDrawer");
        QVERIFY(mobileDrawer);
        clickNamed("openPhoneNavigation");
        clickNamed("mobileAllSections");
        QTRY_VERIFY(mobileDrawer->property("opened").toBool());
        clickNamed("phoneNav_transactions");
        QTRY_VERIFY(!mobileDrawer->property("visible").toBool());
        QTRY_VERIFY(visibleItem("mobileTransactionsHeading"));
        QVERIFY2(warnings.isEmpty(),qPrintable(warnings.join('\n')));
        QCoreApplication::removeTranslator(&translator);
    }

    void headlessCommands() {
        QTemporaryDir dir;
        auto run = [&](const QStringList &arguments, int expectedCode) {
            QProcess command;
            auto env = QProcessEnvironment::systemEnvironment();
            env.remove("DISPLAY");
            env.remove("WAYLAND_DISPLAY");
            env.remove("QT_QPA_PLATFORM");
            env.insert("LEDGER_DATA_DIR", dir.path());
            command.setProcessEnvironment(env);
#ifdef Q_OS_WIN
            const auto executable = QStringLiteral("ledger.exe");
#else
            const auto executable = QStringLiteral("ledger");
#endif
            command.start(QDir(QCoreApplication::applicationDirPath()).filePath(executable), arguments);
            if (!command.waitForFinished() || command.exitStatus() != QProcess::NormalExit
                || command.exitCode() != expectedCode)
                QTest::qFail(qPrintable(command.readAllStandardError()), __FILE__, __LINE__);
            return QJsonDocument::fromJson(command.readAllStandardOutput()).object();
        };
        const auto added = run({"add", "income", "23.45", "2026-12-10", "Sale", "--json"}, 0);
        QCOMPARE(added.value("balanceCents").toInteger(), 2345);
        QCOMPARE(run({"list", "--json"}, 0), added);
        run({"add", "expense", "wrong", "2026-12-10", "Test", "--json"}, 1);
        const auto food = run({"add", "expense", "12.34", "2026-12-10", "Lunch", "--category", "Food", "--json"}, 0);
        const auto id = food.value("entries").toArray().first().toObject().value("id").toString();
        run({"edit", id, "expense", "10", "2026-12-10", "Lunch", "--json"}, 0);
        const auto budget = run({"budget", "2026-12", "Food", "25", "--json"}, 0);
        QCOMPARE(budget.value("remainingCents").toInteger(), 1500);
        QCOMPARE(budget.value("categories").toArray().size(), 1);
        QCOMPARE(run({"budget", "2026-12", "--json"}, 0), budget);
    }

    void themeFallsBack() {
        QTemporaryDir dir;
        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QColor("#FFD60A"));
        QCOMPARE(theme.accentForeground(), QColor("black"));
        QVERIFY(!theme.light());
        QCOMPARE(theme.radius(), 0);
    }

    void themeReadsThePalette() {
        QTemporaryDir dir;
        QVERIFY(QDir(dir.path()).mkpath("theme"));
        QVERIFY(write(dir.path() + "/theme/colors.toml", "mode = \"light\"\n"
                                                         "theme_type = \"dark\"\n"
                                                         "accent = \"#112233\"\n"
                                                         "bg = #fafafa # paper\n"
                                                         "foreground = '#202020'\n"
                                                         "color1 = \"#aa0000\"\n"));

        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QColor("#112233"));
        QCOMPARE(theme.accentForeground(), QColor("white"));
        QCOMPARE(theme.background(), QColor("#fafafa"));
        QCOMPARE(theme.foreground(), QColor("#202020"));
        QCOMPARE(theme.colors().value("red").value<QColor>(), QColor("#aa0000"));
        QVERIFY(theme.light());
    }

#ifndef Q_OS_WIN
    void themeAsksHyprlandAgainOnlyWhenItReloads() {
        // The fake Hyprland lives outside the theme directory, whose changes
        // the Theme also follows.
        QTemporaryDir dir, hypr;
        const QString command = fakeHyprctl(hypr.path());
        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":4}"));
        QLocalServer events;
        QVERIFY(events.listen(hypr.filePath("events.sock")));

        // Once on start, and once more when the event socket connects.
        Theme theme(dir.path(), nullptr, command, events.fullServerName());
        QTRY_VERIFY(events.hasPendingConnections());
        QLocalSocket *hyprland = events.nextPendingConnection();
        QTRY_COMPARE(lines(hypr.filePath("calls")), 2);
        QTRY_COMPARE(theme.radius(), 4);

        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":10}"));
        QTest::qWait(300);
        QCOMPARE(lines(hypr.filePath("calls")), 2);
        // Events arrive in pieces; only a whole configreloaded line counts.
        hyprland->write("activewindow>>kitty,~\nconfigrel");
        hyprland->flush();
        QTest::qWait(100);
        QCOMPARE(lines(hypr.filePath("calls")), 2);
        hyprland->write("oaded>>\n");
        QTRY_COMPARE(theme.radius(), 10);
        QCOMPARE(lines(hypr.filePath("calls")), 3);
    }

    void themeReachesHyprlandOnceItListens() {
        QTemporaryDir dir, hypr;
        const QString command = fakeHyprctl(hypr.path());
        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":4}"));
        Theme theme(dir.path(), nullptr, command, hypr.filePath("events.sock"));
        QTRY_COMPARE(theme.radius(), 4);

        QVERIFY(write(hypr.filePath("response.json"), "{\"int\":8}"));
        QLocalServer events;
        QVERIFY(events.listen(hypr.filePath("events.sock")));
        QTRY_VERIFY_WITH_TIMEOUT(events.hasPendingConnections(), 5000);
        QTRY_COMPARE(theme.radius(), 8);
    }

#endif

    void translatorFallsBackToEnglish() {
        QTemporaryDir dir;
        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("en"));
        QVERIFY(translator.translate("Main", "Save").isNull());
    }

    void translatorFollowsTheLanguageFile() {
        QTemporaryDir dir;
        QVERIFY(write(dir.path() + "/language", "pt-BR\n"));
        QVERIFY(write(dir.path() + "/pt.json", R"({"Save": "Guardar", "Open": "Abrir"})"));
        QVERIFY(write(dir.path() + "/pt-BR.json", R"({"Save": "Salvar"})"));

        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.language(), QString("pt-BR"));
        QCOMPARE(translator.translate("Main", "Save"), QString("Salvar"));
        QCOMPARE(translator.translate("Main", "Open"), QString("Abrir"));
        QVERIFY(translator.translate("Main", "Quit").isNull());
    }

    void translatorSeesAFirstPick() {
        // Before the first pick there is no ~/.config/omarchy to watch.
        QTemporaryDir dir;
        QVERIFY(write(dir.path() + "/da.json", R"({"Save": "Gem"})"));
        Translator translator(dir.path() + "/omarchy/language", dir.path());
        QVERIFY(QDir(dir.path()).mkpath("omarchy"));
        QVERIFY(write(dir.path() + "/omarchy/language", "da\n"));
        QTRY_COMPARE(translator.translate("Main", "Save"), QString("Gem"));
    }

    void translatorPicksPluralForms() {
        QTemporaryDir dir;
        QVERIFY(write(dir.path() + "/language", "ru\n"));
        QVERIFY(write(dir.path() + "/en.json", R"({"%n clips": {"one": "%n clip", "other": "%n clips"},
                                                   "%n files": {"one": "%n file", "other": "%n files"}})"));
        QVERIFY(write(dir.path() + "/ru.json", R"({"%n clips": {"one": "%n клип", "few": "%n клипа", "many": "%n клипов", "other": "%n клипа"}})"));

        Translator translator(dir.path() + "/language", dir.path());
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 21), QString("%n клип"));
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 22), QString("%n клипа"));
        QCOMPARE(translator.translate("Main", "%n clips", nullptr, 25), QString("%n клипов"));
        // An untranslated counted string falls back to English, with English rules.
        QCOMPARE(translator.translate("Main", "%n files", nullptr, 21), QString("%n files"));
    }

    void englishCatalogListsEveryString() {
        // en.json is what translators work from: every text the sources
        // translate is in it, as itself or, when counted, as its English
        // plural forms, and nothing else is.
        const QString sources = QFileInfo(QFINDTESTDATA("../src/Main.qml")).absolutePath();
        QStringList problems;
        const QMap<QString, bool> used = translatables(sources, &problems);
        const QJsonObject english = readCatalog(sources + "/i18n/en.json");
        for (auto it = used.begin(); it != used.end(); ++it) {
            const QJsonValue value = english.value(it.key());
            if (value.isUndefined())
                problems << "missing from en.json: " + it.key();
            else if (it.value() && (value.toObject().keys() != QStringList{"one", "other"}
                                    || value.toObject().value("other").toString() != it.key()))
                problems << "counted, so needs its one and other forms: " + it.key();
            else if (!it.value() && value.toString() != it.key())
                problems << "should be itself: " + it.key();
        }
        for (const QString &key : english.keys())
            if (!used.contains(key))
                problems << "in en.json but no source translates it: " + key;
        QVERIFY2(problems.isEmpty(), qPrintable(problems.join('\n')));
    }

    void catalogsMatchTheEnglishOne() {
        // A catalog may lack a string (it shows in English meanwhile), but what
        // it has translates something in en.json, with the same placeholders,
        // and a counted string has every form its language uses.
        const QString folder = QFileInfo(QFINDTESTDATA("../src/i18n/en.json")).absolutePath();
        const QJsonObject english = readCatalog(folder + "/en.json");
        QStringList problems;
        for (const QFileInfo &file : QDir(folder).entryInfoList({"*.json"}, QDir::Files)) {
            const QString code = file.completeBaseName();
            const QJsonObject catalog = readCatalog(file.filePath());
            if (catalog.isEmpty())
                problems << code + ": not a JSON object, or empty";
            // Some languages reach a form only at a million ("many" in French).
            QSet<QString> categories{"other", Translator::pluralCategory(code, 1000000)};
            for (long long n = 0; n <= 1000; ++n)
                categories << Translator::pluralCategory(code, n);
            for (auto it = catalog.begin(); it != catalog.end(); ++it) {
                const QString where = code + ": " + it.key() + ": ";
                const QJsonValue source = english.value(it.key());
                if (source.isUndefined()) {
                    problems << where + "not in en.json";
                } else if (source.isString()) {
                    if (!it.value().isString() || it.value().toString().isEmpty())
                        problems << where + "needs a translation";
                    else if (placeholders(it.value().toString()) != placeholders(it.key()))
                        problems << where + "has other placeholders than the English";
                } else {
                    const QJsonObject forms = it.value().toObject();
                    const QStringList wanted = placeholders(source.toObject().value("other").toString());
                    for (const QString &category : categories)
                        if (forms.value(category).toString().isEmpty())
                            problems << where + "needs its " + category + " form";
                    // A form other than "other" may say its number in words.
                    for (auto form = forms.begin(); form != forms.end(); ++form) {
                        const QStringList has = placeholders(form.value().toString());
                        QStringList needed = wanted;
                        if (form.key() != "other")
                            needed.removeIf([&](const QString &p) { return p.endsWith('n') && !has.contains(p); });
                        if (has != needed)
                            problems << where + form.key() + " has other placeholders than the English";
                    }
                }
            }
        }
        QVERIFY2(problems.isEmpty(), qPrintable(problems.join('\n')));
    }

    void windowLoadsAndAnswersTheKeyboard() {
        // A temp language and theme, so the test never depends on the desktop's.
        QTemporaryDir dir;
        Translator translator(dir.path() + "/language");
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());
        Backend backend(dir.filePath("ledger.json"));

        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine, &QQmlEngine::warnings, this, [&](const QList<QQmlError> &errors) {
            for (const auto &error : errors)
                warnings << error.toString();
        });
        engine.rootContext()->setContextProperty("translator", &translator);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.load(QUrl("qrc:/Legacy.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));

        auto *description = item(window->contentItem(), "description");
        auto *amount = item(window->contentItem(), "amount");
        auto *button = item(window->contentItem(), "saveTransaction");
        QVERIFY(description && amount && button);

        QTest::keyClick(window, Qt::Key_N, Qt::ControlModifier);
        QTRY_VERIFY(description->hasActiveFocus());
        for (const char key : QByteArray("Coffee"))
            QTest::keyClick(window, key);
        QTest::keyClick(window, Qt::Key_Return);
        QTRY_VERIFY(amount->hasActiveFocus());
        for (const char key : QByteArray("125.50"))
            QTest::keyClick(window, key);
        auto *category = item(window->contentItem(), "transactionCategoryInput");
        QVERIFY(category);
        category->forceActiveFocus();
        for (const char key : QByteArray("Food"))
            QTest::keyClick(window, key);
        QTest::keyClick(window, Qt::Key_S, Qt::ControlModifier);
        QTRY_COMPARE(backend.expenses(), 12550);
        QCOMPARE(backend.entries().first().toMap().value("description").toString(), QString("Coffee"));
        QTest::keyClick(window, Qt::Key_Z, Qt::ControlModifier);
        QTRY_COMPARE(backend.expenses(), 0);
        QTest::keyClick(window, Qt::Key_Z, Qt::ControlModifier | Qt::ShiftModifier);
        QTRY_COMPARE(backend.expenses(), 12550);
        QTest::keyClick(window, Qt::Key_L, Qt::ControlModifier);
        QTest::keyClick(window, Qt::Key_Return);
        QTRY_VERIFY(description->hasActiveFocus());
        QTest::keyClick(window, Qt::Key_D, Qt::ControlModifier);
        auto *deletion = window->findChild<QObject *>("deletion");
        QVERIFY(deletion);
        QTRY_VERIFY(deletion->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!deletion->property("visible").toBool());
        QCOMPARE(backend.expenses(), 12550);

        auto *help = window->findChild<QObject *>("help");
        QVERIFY(help);
        QTest::keyClick(window, Qt::Key_F1);
        QTRY_VERIFY(help->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!help->property("visible").toBool());

        description->forceActiveFocus();
        QTest::keyClick(window, 'X');
        QTest::keyClick(window, Qt::Key_Q, Qt::ControlModifier);
        auto *confirm = window->findChild<QObject *>("confirm");
        QVERIFY(confirm);
        QTRY_VERIFY(confirm->property("opened").toBool());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!confirm->property("visible").toBool());
        QVERIFY(window->isVisible());

        QCOMPARE(backend.entries().first().toMap().value("category").toString(), QString("Food"));
        QTest::keyClick(window, Qt::Key_B, Qt::ControlModifier);
        auto *budgetCategory = item(window->contentItem(), "budgetCategoryInput");
        auto *budgetLimit = item(window->contentItem(), "budgetLimit");
        QVERIFY(budgetCategory && budgetLimit && budgetLimit->isVisible());
        budgetCategory->forceActiveFocus();
        for (const char key : QByteArray("Food"))
            QTest::keyClick(window, key);
        budgetLimit->forceActiveFocus();
        for (const char key : QByteArray("200"))
            QTest::keyClick(window, key);
        QTest::keyClick(window, Qt::Key_S, Qt::ControlModifier);
        QTRY_COMPARE(backend.monthlyBudget().value("remainingCents").toLongLong(), 7450);

        QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
        QCoreApplication::removeTranslator(&translator);
    }
};

QTEST_MAIN(LedgerTests)
#include "ledger_tests.moc"
