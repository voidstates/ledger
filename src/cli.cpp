#include "cli.h"
#include "backend.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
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
    const bool add = command == "add";
    const bool edit = command == "edit";
    const bool budget = command == "budget" && (args.size() == 2 || args.size() == 4);
    const bool remove = command == "remove" && args.size() == 2;
    if (!add && !edit && !remove && !budget && args != QStringList{"list"})
        return fail(Usage);

    QLocale::setDefault(QLocale::c());
    Backend backend(Backend::defaultPath());
    if (!backend.ready())
        return fail(backend.error());
    if (budget) {
        const auto month = args[1];
        if (backend.budgetSummary(month).isEmpty())
            return fail("Enter a valid month in YYYY-MM format.");
        if (args.size() == 4 && !backend.setBudget(month, args[2], args[3]))
            return fail(backend.error());
        return print(backend.budgetSummary(month), json);
    }
    if (add || edit) {
        const int type = edit ? 2 : 1;
        const bool hasCategory = args.size() == type + 6 && args[type + 4] == "--category";
        if (args.size() != type + 4 && !hasCategory)
            return fail(Usage);
        if (edit && args[1].isEmpty())
            return fail("Provide the transaction ID to edit.");
        if (args[type] != "income" && args[type] != "expense")
            return fail("Choose income or expense.");
        if (!backend.saveEntry(edit ? args[1] : QString(), args[type + 3], args[type + 2], args[type + 1],
                               args[type] == "income", hasCategory ? args[type + 5] : QString(), edit && !hasCategory))
            return fail(backend.error());
    }
    if (remove && !backend.removeEntry(args[1]))
        return fail(backend.error());
    return print(backend.summary(), json);
}
