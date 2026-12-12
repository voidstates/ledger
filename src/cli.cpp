#include "cli.h"
#include "backend.h"
#include "workspace.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonParseError>
#include <QTextStream>

namespace {

constexpr auto Usage =
    "Usage: ledger [open]\n"
    "       ledger list [--json]\n"
    "       ledger add <income|expense> <amount> <YYYY-MM-DD> <description> [--category <name>] [--json]\n"
    "       ledger edit <id> <income|expense> <amount> <YYYY-MM-DD> <description> [--category <name>] [--json]\n"
    "       ledger remove <id> [--json]\n"
    "       ledger budget <YYYY-MM> [--json]\n"
    "       ledger budget <YYYY-MM> <category> <limit> [--json]\n"
    "       ledger workspace [--json]\n"
    "       ledger workspace report <kind> [from to] [--json]\n"
    "       ledger workspace action <action> <json-object> [--json]\n"
    "       ledger backup <path> [--json]\n"
    "       ledger restore <path> [--json]\n"
    "       ledger skill install [--json]\n"
    "\nSupply amounts in LKR using a decimal point, without digit grouping.\n";

int fail(const QString &message) {
    QTextStream(stderr) << message << '\n';
    return 1;
}

int print(QJsonObject result, bool json) {
    QTextStream(stdout) << QJsonDocument(result).toJson(json ? QJsonDocument::Compact : QJsonDocument::Indented);
    return 0;
}

int installSkill(bool json) {
    QFile source(":/agent-skill.md");
    if (!source.open(QIODevice::ReadOnly))
        return fail("The bundled Ledger skill could not be read.");
    const auto contents = source.readAll();
    const auto folder = QDir::homePath() + "/.agents/skills/ledger";
    if (!QDir().mkpath(folder))
        return fail("The Ledger skill directory could not be created.");

    QFile skill(folder + "/SKILL.md");
    if (skill.exists()) {
        if (!skill.open(QIODevice::ReadOnly) || skill.readAll() != contents)
            return fail("A different Ledger skill already exists at " + skill.fileName());
    } else if (!skill.open(QIODevice::WriteOnly | QIODevice::NewOnly)
               || skill.write(contents) != contents.size() || !skill.flush()) {
        return fail("The Ledger skill could not be installed.");
    }
    return print({{"path", skill.fileName()}}, json);
}

} // namespace

int runCommand(QStringList args) {
    const bool json = !args.isEmpty() && args.last() == "--json";
    if (json)
        args.removeLast();
    if (args == QStringList{"--help"} || args == QStringList{"-h"}) {
        QTextStream(stdout) << Usage;
        return 0;
    }
    if (args == QStringList{"--version"}) {
        QTextStream(stdout) << QCoreApplication::applicationName() << ' '
                            << QCoreApplication::applicationVersion() << '\n';
        return 0;
    }
    if (args == QStringList{"skill", "install"})
        return installSkill(json);

    const auto command = args.value(0);
    QLocale::setDefault(QLocale::c());
    Workspace workspace(Workspace::defaultPath(), Backend::defaultPath());
    if (!workspace.ready())
        return fail(workspace.error());

    if (command == "workspace") {
        if (args.size() == 1)
            return print(workspace.snapshot().toMap().isEmpty()
                             ? QJsonObject() : QJsonObject::fromVariantMap(workspace.snapshot().toMap()), json);
        if ((args.size() == 3 || args.size() == 5) && args[1] == "report") {
            const auto report = workspace.report(args[2], args.value(3), args.value(4), {}, {});
            if (const auto error = report.value("error").toString(); !error.isEmpty())
                return fail(error);
            return print(QJsonObject::fromVariantMap(report), json);
        }
        if (args.size() == 4 && args[1] == "action") {
            QJsonParseError error;
            const auto document = QJsonDocument::fromJson(args[3].toUtf8(), &error);
            if (error.error != QJsonParseError::NoError || !document.isObject())
                return fail("Provide a valid JSON object.");
            return workspace.perform(args[2], document.object().toVariantMap())
                ? print({{"ok", true}}, json) : fail(workspace.error());
        }
        return fail(Usage);
    }
    if ((command == "backup" || command == "restore") && args.size() == 2) {
        const bool ok = command == "backup" ? workspace.writeBackup(args[1]) : workspace.readBackup(args[1]);
        return ok ? print({{"ok", true}}, json) : fail(workspace.error());
    }
    if (command == "budget" && (args.size() == 2 || args.size() == 4)) {
        if (args[1].size() != 7 || !QDate::fromString(args[1] + "-01", Qt::ISODate).isValid())
            return fail("Enter a valid month in YYYY-MM format.");
        if (args.size() == 4 && !workspace.legacyAction(command, args.mid(1)))
            return fail(workspace.error());
        return print(QJsonObject::fromVariantMap(workspace.legacyBudget(args[1]).toMap()), json);
    }
    const bool add = command == "add";
    const bool edit = command == "edit";
    if (add || edit) {
        const int type = edit ? 2 : 1;
        const bool hasCategory = args.size() == type + 6 && args[type + 4] == "--category";
        if (args.size() != type + 4 && !hasCategory)
            return fail(Usage);
        if (edit && args[1].isEmpty())
            return fail("Provide the transaction ID to edit.");
        if (args[type] != "income" && args[type] != "expense")
            return fail("Choose income or expense.");
        auto fields = args.mid(1, type + 3);
        if (hasCategory)
            fields.append(args[type + 5]);
        if (!workspace.legacyAction(command, fields))
            return fail(workspace.error());
    } else if (command == "remove" && args.size() == 2) {
        if (!workspace.legacyAction(command, args.mid(1)))
            return fail(workspace.error());
    } else if (args != QStringList{"list"}) {
        return fail(Usage);
    }
    return print(QJsonObject::fromVariantMap(workspace.legacySummary().toMap()), json);
}
