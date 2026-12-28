#include <QPointer>
#include <QDir>
#include <QDate>
#include <QDateTime>
#include <QJSEngine>
#include <QFile>
#include <QFont>
#include <QRawFont>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocalServer>
#include <QLocalSocket>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlIncubationController>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QTemporaryDir>
#include <QtTest>

#include "backend.h"
#include "localsync.h"
#include "syncstore.h"
#include <QProcess>
#include <QProcessEnvironment>
#include <QSslSocket>
#include "theme.h"
#include "translator.h"

namespace {

bool write(const QString &path, const QByteArray &contents) {
    QFile file(path);
    return file.open(QIODevice::WriteOnly) && file.write(contents) == contents.size();
}

int lines(const QString &path) {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? file.readAll().count('\n') : 0;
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

// A hyprctl that answers with response.json beside it and counts its calls.
QString fakeHyprctl(const QString &directory) {
    const QString command = directory + "/hyprctl";
    write(command, "#!/bin/bash\necho >> '" + directory.toUtf8() + "/calls'\ncat '" + directory.toUtf8()
                       + "/response.json'\n");
    QFile::setPermissions(command, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    return command;
}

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

    void recordsSortByDateTimeAndKeepCompletedPlansLast() {
        QFile source(":/RecordOrder.js");
        QVERIFY(source.open(QIODevice::ReadOnly));
        QString script=QString::fromUtf8(source.readAll());
        script.remove(".pragma library");
        QJSEngine js;
        QVERIFY(!js.evaluate(script).isError());
        auto result=js.evaluate(R"JS(
            var records = [
                {id:"late",date:"2026-12-20",time:"18:30"},
                {id:"early",date:"2026-12-20",time:"09:00"},
                {id:"new-day",date:"2026-12-21",time:"01:00"},
                {id:"done",date:"2026-12-25",_done:true}
            ];
            newest(records,true).map(r=>r.id).join(",")
        )JS");
        QCOMPARE(result.toString(),QString("new-day,late,early,done"));
        QCOMPARE(js.evaluate("newest(records,false)[0].id").toString(),QString("done"));
        QCOMPARE(js.evaluate(R"JS(newest([
            {id:"old",date:"2026-12-20"}, {id:"new",date:"2026-12-20"}
        ],false)[0].id)JS").toString(),QString("new"));
        QCOMPARE(js.evaluate(R"JS(newest([
            {id:"later",createdAt:"2026-12-20T15:00:00.001Z"},
            {id:"earlier",createdAt:"2026-12-20T09:00:00.001Z"}
        ],false)[0].id)JS").toString(),QString("later"));
        QCOMPARE(js.evaluate(R"JS(newest([
            {id:"previous-utc-day",date:"2026-12-20",createdAt:"2026-12-19T23:30:00.001Z"},
            {id:"current-utc-day",date:"2026-12-20",createdAt:"2026-12-20T00:30:00.001Z"}
        ],false)[0].id)JS").toString(),QString("current-utc-day"));
        QTemporaryDir dir;
        Backend backend(nullptr,dir.path());
        QVariantMap loan{{"id","loan"},{"name","Loan"},{"currency","USD"},{"amount",10000},{"saved",0}};
        QVERIFY(backend.saveRecord("debts",loan));
        const auto stamp=backend.data()["debts"].toList()[0].toMap()["createdAt"].toString();
        QVERIFY(QDateTime::fromString(stamp,Qt::ISODateWithMs).isValid());
        loan["name"]="Renamed loan";
        QVERIFY(backend.saveRecord("debts",loan));
        QCOMPARE(backend.data()["debts"].toList()[0].toMap()["createdAt"].toString(),stamp);
    }

    void storesExactAmountsAndTransfers() {
        QTemporaryDir dir;
        Backend b(nullptr,dir.path());
        QVERIFY(b.saveRecord("accounts",{{"id","a"},{"name","Checking"},{"currency","USD"},{"amount",10000}}));
        QVERIFY(b.saveRecord("accounts",{{"id","b"},{"name","Savings"},{"currency","USD"},{"amount",0}}));
        const QString date=QDate::currentDate().toString(Qt::ISODate);
        QVERIFY(b.saveRecord("transactions",{{"name","Salary"},{"type","income"},{"amount",25001},{"account","a"},{"date",date}}));
        QVERIFY(b.saveRecord("transactions",{{"name","Coffee"},{"type","expense"},{"amount",325},{"account","a"},{"date",date}}));
        QVERIFY(b.saveRecord("transactions",{{"name","Move"},{"type","transfer"},{"amount",1000},{"account","a"},{"destination","b"},{"date",date}}));
        QCOMPARE(b.summary()["income"].toLongLong(),25001);
        QCOMPARE(b.summary()["expense"].toLongLong(),325);
        QCOMPARE(b.summary()["balance"].toLongLong(),34676);
        auto accounts=b.summary()["accounts"].toList();
        QCOMPARE(accounts[1].toMap()["balance"].toLongLong(),1000);
        QVERIFY(!b.removeRecord("accounts","a"));
        QVERIFY(!b.saveRecord("transactions",{{"name","Bad"},{"type","expense"},{"amount",1.2},{"account","a"},{"date",date}}));
        QVERIFY(!b.saveRecord("transactions",{{"name","Bad"},{"type","expense"},{"amount",100},{"account","missing"},{"date",date}}));
        QVERIFY(b.saveRecord("accounts",{{"id","e"},{"name","Euro"},{"currency","EUR"},{"amount",9999}}));
        QCOMPARE(b.summary()["balance"].toLongLong(),34676);
        QVERIFY(!b.saveRecord("transactions",{{"name","FX"},{"type","transfer"},{"amount",100},{"account","a"},{"destination","e"},{"date",date}}));
        b.setCurrency("EUR");
        QCOMPARE(b.summary()["balance"].toLongLong(),9999);
    }

    void sriLankanRupeesPersistAndReportSeparately() {
        QTemporaryDir dir;
        const QString date=QDate::currentDate().toString(Qt::ISODate);
        {
            Backend b(nullptr,dir.path());
            QVERIFY(b.saveRecord("accounts",{{"id","lkr"},{"name","Rupee wallet"},{"currency","LKR"},{"amount",1000000}}));
            QVERIFY(b.saveRecord("accounts",{{"id","usd"},{"name","Dollar wallet"},{"currency","USD"},{"amount",5000}}));
            b.setCurrency("LKR");
            QVERIFY(b.saveRecord("transactions",{{"name","Lunch"},{"type","expense"},{"account","lkr"},{"amount",125050},{"date",date}}));
            QCOMPARE(b.summary()["balance"].toLongLong(),874950);
            QCOMPARE(b.summary()["expense"].toLongLong(),125050);
            b.setCurrency("USD");
            QCOMPARE(b.summary()["balance"].toLongLong(),5000);
            b.setCurrency("LKR");
        }
        Backend restored(nullptr,dir.path());
        QCOMPARE(restored.currency(),QString("LKR"));
        QCOMPARE(restored.summary()["balance"].toLongLong(),874950);
    }

    void plannedPaymentsSaveAtomicallyAndUndoTogether() {
        QTemporaryDir dir;
        Backend b(nullptr,dir.path());
        b.setCurrency("LKR");
        const QString date=QDate::currentDate().toString(Qt::ISODate);
        QVERIFY(b.saveRecord("accounts",{{"id","cash"},{"name","Cash"},{"currency","LKR"},{"amount",100000}}));
        QVERIFY(b.saveRecord("accounts",{{"id","usd"},{"name","USD"},{"currency","USD"},{"amount",5000}}));
        QVariantMap plan{{"id","rent"},{"name","Rent"},{"amount",10000},{"currency","LKR"},{"type","expense"},{"month",b.month()}};
        QVERIFY(b.saveRecord("plans",plan)); // Older month-only plans remain readable.
        plan["date"]="2026-02-30";
        QVERIFY(!b.saveRecord("plans",plan));
        plan["date"]=date;
        QVERIFY(b.saveRecord("plans",plan));
        QVariantMap payment{{"name","Rent paid"},{"amount",9000},{"type","expense"},{"account","usd"},{"date",date}};
        QVERIFY(!b.completePlan("rent",payment));
        QCOMPARE(b.data()["transactions"].toList().size(),0);
        payment["account"]="cash";
        payment["date"]="invalid";
        QVERIFY(!b.completePlan("rent",payment));
        QVERIFY(b.data()["plans"].toList()[0].toMap()["transactionId"].toString().isEmpty());
        payment["date"]=date;
        QVERIFY(b.completePlan("rent",payment));
        QCOMPARE(b.summary()["plannedExpense"].toLongLong(),10000);
        QCOMPARE(b.summary()["expense"].toLongLong(),9000);
        QCOMPARE(b.summary()["balance"].toLongLong(),91000);
        const auto posted=b.data();
        QVERIFY(QDateTime::fromString(posted["transactions"].toList()[0].toMap()["createdAt"].toString(),Qt::ISODateWithMs).isValid());
        const QString transaction=posted["plans"].toList()[0].toMap()["transactionId"].toString();
        QCOMPARE(posted["transactions"].toList()[0].toMap()["id"].toString(),transaction);
        QVERIFY(!b.completePlan("rent",payment));
        QCOMPARE(b.data(),posted);
        b.undo();
        QCOMPARE(b.data()["transactions"].toList().size(),0);
        QVERIFY(b.data()["plans"].toList()[0].toMap()["transactionId"].toString().isEmpty());
        b.redo();
        QCOMPARE(b.data(),posted);
        QVERIFY(b.backup(dir.path()+"/payment.ledger"));
        QTemporaryDir other;
        Backend restored(nullptr,other.path());
        QVERIFY(restored.restore(dir.path()+"/payment.ledger"));
        QCOMPARE(restored.data(),posted);
        QVERIFY(b.removeRecord("transactions",transaction));
        QVERIFY(b.completePlan("rent",payment));
        QCOMPARE(b.data()["transactions"].toList().size(),1);
    }

    void categoryTypesAndMotionPreferencesPersist() {
        QTemporaryDir dir;
        {
            Backend b(nullptr,dir.path());
            QVERIFY(b.saveRecord("categories",{{"id","salary"},{"name","Salary"},{"kind","income"},{"icon","salary"},{"color","#DDF5E9"}}));
            QVERIFY(b.saveRecord("categories",{{"id","spotify"},{"name","Spotify"},{"kind","expense"},{"icon","spotify"},{"color","#DDF5E9"}}));
            QCOMPARE(b.data()["categories"].toList().size(),2);
            QVERIFY(!b.saveRecord("categories",{{"name","Invalid category"},{"kind","invalid"}}));
            QCOMPARE(b.data()["categories"].toList().size(),2);
            for(const auto &v:b.data()["categories"].toList()) {
                const auto category=v.toMap();
                QVERIFY((QStringList{"income","expense"}.contains(category["kind"].toString())));
                QVERIFY(!category["icon"].toString().isEmpty());
            }
            b.setReducedMotion(true);
            QVERIFY(b.reducedMotion());
            QCOMPARE(b.data()["accounts"].toList().size(),0);
            QCOMPARE(b.data()["transactions"].toList().size(),0);
        }
        Backend reopened(nullptr,dir.path());
        QVERIFY(reopened.reducedMotion());
        QCOMPARE(reopened.data()["categories"].toList().size(),2);
    }

    void undoRedoAndReload() {
        QTemporaryDir dir;
        {
            Backend b(nullptr,dir.path());
            QVERIFY(b.saveRecord("accounts",{{"name","Cash"},{"currency","USD"},{"amount",12345}}));
            b.undo(); QCOMPARE(b.data()["accounts"].toList().size(),0);
            b.redo(); QCOMPARE(b.data()["accounts"].toList().size(),1);
            Backend locked(nullptr,dir.path());
            QVERIFY(!locked.error().isEmpty());
        }
        Backend b(nullptr,dir.path());
        QCOMPARE(b.summary()["balance"].toLongLong(),12345);
        QVERIFY(b.createWorkspace("Work"));
        QCOMPARE(b.summary()["balance"].toLongLong(),0);
        QVERIFY(b.selectWorkspace("Personal"));
        QCOMPARE(b.summary()["balance"].toLongLong(),12345);
        QVERIFY(!b.createWorkspace("../escape"));
    }

    void csvBackupAndValidation() {
        QTemporaryDir dir;
        Backend b(nullptr,dir.path());
        QVERIFY(b.createWorkspace("Example",true));
        auto before=b.data();
        const QString backup=dir.filePath("copy.ledger");
        QVERIFY(b.backup(backup));
        QVERIFY(!b.backup(backup));
        QVERIFY(b.saveRecord("accounts",{{"name","Extra"},{"currency","USD"},{"amount",1}}));
        QVERIFY(b.restore(backup));
        QCOMPARE(b.data(),before);
        const QString path=dir.filePath("roundtrip.csv");
        auto transactions=b.data()["transactions"].toList();
        auto r=transactions[0].toMap(); r["name"]="A comma, a \"quote\"\nand a new line";
        QVERIFY(b.saveRecord("transactions",r));
        QVERIFY(b.exportCsv(path));
        auto exported=b.data()["transactions"];
        for(const auto &v:exported.toList()) QVERIFY(b.removeRecord("transactions",v.toMap()["id"].toString()));
        QVERIFY(b.importCsv(path));
        QCOMPARE(b.data()["transactions"],exported);
        QVERIFY(!b.importCsv(path));
        QCOMPARE(b.data()["transactions"],exported);
        QVERIFY(write(dir.filePath("invalid.ledger"),"{broken"));
        QVERIFY(!b.restore(dir.filePath("invalid.ledger")));
        QCOMPARE(b.data()["transactions"],exported);
        QVERIFY(b.saveRecord("categories",{{"id","c1"},{"name","Parent"}}));
        QVERIFY(b.saveRecord("categories",{{"id","c2"},{"name","Child"},{"parent","c1"}}));
        QVERIFY(!b.saveRecord("categories",{{"id","c1"},{"name","Cycle"},{"parent","c2"}}));
    }

    void forecastsAndFutureTransactions() {
        QTemporaryDir dir;
        Backend b(nullptr,dir.path());
        QVERIFY(b.saveRecord("accounts",{{"id","a"},{"name","Cash"},{"currency","USD"},{"amount",10000}}));
        QVERIFY(b.saveRecord("transactions",{{"name","Future"},{"type","expense"},{"amount",500},{"account","a"},{"date",QDate::currentDate().addDays(1).toString(Qt::ISODate)}}));
        QCOMPARE(b.summary()["balance"].toLongLong(),10000);
        QCOMPARE(b.summary()["expense"].toLongLong(),0);
        QVERIFY(b.saveRecord("plans",{{"name","Forecast"},{"type","income"},{"currency","USD"},{"month",b.month()},{"amount",40000}}));
        QCOMPARE(b.summary()["plannedIncome"].toLongLong(),40000);
        b.setMonth("2020-01");
        QCOMPARE(b.summary()["plannedIncome"].toLongLong(),0);
    }

    void recurringBillPaymentIsAtomicAndUndoable() {
        QTemporaryDir dir;
        Backend b(nullptr,dir.path());
        QVERIFY(b.createWorkspace("Bills",true));
        auto bill=b.data()["bills"].toList()[0].toMap();
        bill["category"]="home";
        QVERIFY(b.saveRecord("bills",bill));
        const int before=b.data()["transactions"].toList().size();
        QVERIFY(!b.payBill(bill["id"].toString(),"missing"));
        QCOMPARE(b.data()["transactions"].toList().size(),before);
        QVERIFY(b.payBill(bill["id"].toString(),"bank"));
        QCOMPARE(b.data()["transactions"].toList().size(),before+1);
        QCOMPARE(b.data()["transactions"].toList().last().toMap()["category"].toString(),QString("home"));
        auto after=b.data()["bills"].toList()[0].toMap();
        QVERIFY(after["date"].toString()>bill["date"].toString());
        QCOMPARE(after["category"].toString(),QString("home"));
        b.undo();
        QCOMPARE(b.data()["bills"].toList()[0].toMap(),bill);
        QCOMPARE(b.data()["transactions"].toList().size(),before);
    }

    void headlessCliUsesTheSameStore() {
        QTemporaryDir dir;
        auto env=QProcessEnvironment::systemEnvironment();
        env.insert("LEDGER_DATA_DIR",dir.path());
        env.remove("DISPLAY"); env.remove("WAYLAND_DISPLAY");
        QProcess process; process.setProcessEnvironment(env);
        auto run=[&](const QStringList &args) {
            process.start(QCoreApplication::applicationDirPath()+"/ledger",args);
            if(!process.waitForFinished(10000)) return -1;
            return process.exitCode();
        };
        QCOMPARE(run({"--help"}),0);
        QCOMPARE(run({"add","accounts","{\"name\":\"CLI cash\",\"currency\":\"USD\",\"amount\":12345}","--json"}),0);
        QCOMPARE(run({"summary","--json"}),0);
        auto summary=QJsonDocument::fromJson(process.readAllStandardOutput()).object();
        QCOMPARE(summary["balance"].toInteger(),12345);
        QCOMPARE(run({"add","transactions","{}","--json"}),1);
        QVERIFY(!process.readAllStandardError().isEmpty());
        QCOMPARE(run({"backup",dir.path()+"/out.ledger","--json"}),0);
        QVERIFY(QFile::exists(dir.path()+"/out.ledger"));
        QCOMPARE(run({"backup",dir.path()+"/out.ledger","--json"}),1);
    }

    void themeFallsBack() {
        QTemporaryDir dir;
        Theme theme(dir.path());
        QCOMPARE(theme.accent(), QColor("#FFD60A"));
        QCOMPARE(theme.accentForeground(), QColor("black"));
        QVERIFY(!theme.light());
        QCOMPARE(theme.radius(), 0);
    }

    void textSizeFollowsShellSettings() {
        QTemporaryDir dir;
        QVERIFY(write(dir.path()+"/shell.toml","[font]\nbase-size = 15\n"));
        Theme theme(dir.path());
        QCOMPARE(theme.textScale(),1.25);
        QVERIFY(write(dir.path()+"/shell.toml","[font]\nbase-size = 18\n"));
        QTRY_COMPARE(theme.textScale(),1.5);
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

    void localSyncMergesEditsDeletesAndRejectsInvalidFiles() {
        QTemporaryDir dir;
        Backend b(nullptr,dir.path());
        QVERIFY(b.saveRecord("accounts",{{"id","cash"},{"name","Cash"},{"amount",1000},{"currency","LKR"}}));
        QVERIFY(b.saveRecord("categories",{{"id","food"},{"name","Food"}}));
        QString error;
        const auto base=SyncStore::read(dir.path(),&error);QVERIFY2(error.isEmpty(),qPrintable(error));
        auto local=base,remote=base;
        auto ld=local["Personal"].toObject(),rd=remote["Personal"].toObject();
        auto a=ld["accounts"].toArray()[0].toObject();a["name"]="Cash wallet";ld["accounts"]=QJsonArray{a};
        rd["categories"]=QJsonArray();
        local["Personal"]=ld;remote["Personal"]=rd;
        QStringList conflicts;
        const auto merged=SyncStore::merge(base,local,remote,&conflicts);
        QVERIFY(conflicts.isEmpty());
        QCOMPARE(merged["Personal"].toObject()["accounts"].toArray()[0].toObject()["name"].toString(),QString("Cash wallet"));
        QVERIFY(merged["Personal"].toObject()["categories"].toArray().isEmpty());
        auto other=a;other["name"]="Phone cash";rd["accounts"]=QJsonArray{other};remote["Personal"]=rd;
        conflicts.clear();SyncStore::merge(base,local,remote,&conflicts);QCOMPARE(conflicts,QStringList{"Personal"});
        const auto phoneWins=SyncStore::merge(base,local,remote,&conflicts,true);
        QCOMPARE(phoneWins["Personal"].toObject()["accounts"].toArray()[0].toObject()["name"].toString(),QString("Phone cash"));
        QVERIFY(SyncStore::apply(dir.path(),b.workspace(),base,merged,&error));
        b.finishSync(SyncStore::read(dir.path(),&error)[b.workspace()].toObject());QCOMPARE(b.data()["accounts"].toList()[0].toMap()["name"].toString(),QString("Cash wallet"));
        QVERIFY(!QDir(dir.path()+"/.device-sync/recovery").entryList(QDir::Dirs|QDir::NoDotAndDotDot).isEmpty());
        QVERIFY(!SyncStore::apply(dir.path(),b.workspace(),base,remote,&error));
        QVERIFY(error.contains("Data changed"));
        error.clear();auto invalid=remote;invalid["../escape"]=rd;
        QVERIFY(!SyncStore::validate(invalid,&error));
        error.clear();QVERIFY(write(dir.path()+"/Broken.json","{not json}"));
        QVERIFY(SyncStore::read(dir.path(),&error).isEmpty());QVERIFY(!error.isEmpty());
    }

    void localSyncPairsOverTlsAndSyncsBothWays() {
        QTemporaryDir desktopDir,phoneDir;
        Backend desktop(nullptr,desktopDir.path()),phone(nullptr,phoneDir.path());
        // These isolated managers allow loopback only in tests. Production QR
        // parsing accepts private LAN addresses and never public endpoints.
        LocalSync host(&desktop,nullptr,true),client(&phone,nullptr,true);
        QVERIFY(desktop.saveRecord("accounts",{{"id","cash"},{"name","Desktop wallet"},{"amount",10000},{"currency","LKR"}}));
        host.host("127.0.0.1");
        QTRY_VERIFY_WITH_TIMEOUT(!host.state()["code"].toString().isEmpty(),10000);
        const auto code=host.state()["code"].toString();
        QVERIFY(LocalSync::parsePairing(code).isEmpty());
        QVERIFY(!LocalSync::parsePairing(code,true).isEmpty());
        QVERIFY(host.state()["qr"].toString().startsWith("data:image/svg+xml;base64,"));
        client.pair(code);
        QTRY_VERIFY2_WITH_TIMEOUT(!host.state()["approval"].toString().isEmpty(), qPrintable(host.state()["error"].toString()+" | "+client.state()["error"].toString()+" | "+client.state()["status"].toString()),10000);
        QVERIFY(!host.state()["paired"].toBool());QVERIFY(!client.state()["paired"].toBool());
        host.approve(true);
        QTRY_VERIFY_WITH_TIMEOUT(host.state()["paired"].toBool(),10000);
        QTRY_VERIFY_WITH_TIMEOUT(client.state()["paired"].toBool(),10000);
        QTRY_COMPARE_WITH_TIMEOUT(phone.data()["accounts"].toList().size(),1,12000);
        QTRY_VERIFY_WITH_TIMEOUT(!host.state()["lastSync"].toString().isEmpty(),12000);
        QCOMPARE(phone.data()["accounts"].toList()[0].toMap()["currency"].toString(),QString("LKR"));
        QVERIFY(phone.saveRecord("categories",{{"id","gym"},{"name","Gym"},{"icon","gym"},{"kind","expense"}}));
        QTRY_COMPARE_WITH_TIMEOUT(desktop.data()["categories"].toList().size(),1,12000);
        QVERIFY(desktop.createWorkspace("Family"));
        QVERIFY(desktop.saveRecord("categories",{{"id","rent"},{"name","Rent"}}));
        QTRY_VERIFY_WITH_TIMEOUT(phone.workspaces().contains("Family"),12000);
        QTRY_VERIFY(phone.selectWorkspace("Family"));
        QTRY_COMPARE_WITH_TIMEOUT(phone.data()["categories"].toList().size(),1,12000);
        QVERIFY(phone.removeRecord("categories","rent"));
        QTRY_VERIFY_WITH_TIMEOUT(desktop.data()["categories"].toList().isEmpty(),12000);
        // Disconnect both sides before making simultaneous edits to one record.
        host.pause();client.pause();
        QTRY_VERIFY(!host.state()["enabled"].toBool());QTRY_VERIFY(!client.state()["enabled"].toBool());
        QVERIFY(desktop.selectWorkspace("Personal"));QVERIFY(phone.selectWorkspace("Personal"));
        auto dl=desktop.data()["accounts"].toList()[0].toMap();dl["name"]="Desktop edit";
        auto pl=phone.data()["accounts"].toList()[0].toMap();pl["name"]="Phone edit";
        QVERIFY(desktop.saveRecord("accounts",dl));QVERIFY(phone.saveRecord("accounts",pl));
        host.resume();client.resume();
        QTRY_VERIFY_WITH_TIMEOUT(!host.state()["conflicts"].toStringList().isEmpty(),12000);
        QCOMPARE(desktop.data()["accounts"].toList()[0].toMap()["name"].toString(),QString("Desktop edit"));
        QCOMPARE(phone.data()["accounts"].toList()[0].toMap()["name"].toString(),QString("Phone edit"));
        host.resolve(true);
        QTRY_COMPARE_WITH_TIMEOUT(desktop.data()["accounts"].toList()[0].toMap()["name"].toString(),QString("Phone edit"),12000);
        QTRY_VERIFY_WITH_TIMEOUT(!host.state()["busy"].toBool(),12000);
        QVERIFY(!QDir(desktopDir.path()+"/.device-sync/recovery").entryList(QDir::Dirs|QDir::NoDotAndDotDot).isEmpty());
        auto stale=dl;stale["name"]="Old form";QVERIFY(!desktop.saveEditedRecord("accounts",stale,dl));
        QVERIFY(desktop.error().contains("another device"));
        client.forget();host.forget();
        QTRY_VERIFY(!host.state()["paired"].toBool());QTRY_VERIFY(!client.state()["paired"].toBool());
        QCOMPARE(phone.data()["accounts"].toList().size(),1);
    }

    void localSyncRejectsInvalidPairingAndChangedCertificate() {
        QTemporaryDir a,b;
        Backend desktop(nullptr,a.path()),phone(nullptr,b.path());
        LocalSync host(&desktop,nullptr,true),client(&phone,nullptr,true);
        host.host("127.0.0.1");QTRY_VERIFY_WITH_TIMEOUT(!host.state()["code"].toString().isEmpty(),10000);
        auto offer=LocalSync::parsePairing(host.state()["code"].toString(),true);
        auto encode=[](const QJsonObject &o){return "ledger-sync://pair/"+QString::fromLatin1(QJsonDocument(o).toJson(QJsonDocument::Compact).toBase64(QByteArray::Base64UrlEncoding|QByteArray::OmitTrailingEquals));};
        auto invalid=offer;invalid["host"]="8.8.8.8";QVERIFY(LocalSync::parsePairing(encode(invalid),true).isEmpty());
        invalid=offer;invalid["port"]=70000;QVERIFY(LocalSync::parsePairing(encode(invalid),true).isEmpty());
        offer["pin"]=QString(64,'0');client.pair(encode(offer));
        QTest::qWait(1500);
        QVERIFY(!host.state()["paired"].toBool());QVERIFY(host.state()["approval"].toString().isEmpty());
        QVERIFY(!client.state()["paired"].toBool());
        host.pause();client.pause();
    }

    void localSyncPanelFitsDesktopAndMobile() {
        QTemporaryDir dir;
        Translator translator(dir.path()+"/language");
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());Backend backend(nullptr,dir.path()+"/data");
        backend.setReducedMotion(true);
        LocalSync host(&backend,nullptr,true);
        QQmlApplicationEngine engine;QStringList warnings;
        connect(&engine,&QQmlEngine::warnings,this,[&](const QList<QQmlError> &errors){for(const auto &e:errors) warnings<<e.toString();});
        engine.rootContext()->setContextProperty("translator",&translator);
        engine.rootContext()->setContextProperty("theme",&theme);
        engine.rootContext()->setContextProperty("backend",&backend);
        engine.load(QUrl("qrc:/Main.qml"));QVERIFY(!engine.rootObjects().isEmpty());
        auto *window=qobject_cast<QQuickWindow *>(engine.rootObjects().first());QVERIFY(window);
        window->setProperty("welcoming",false);window->setProperty("page",10);
        QVERIFY(QTest::qWaitForWindowExposed(window));QTRY_VERIFY(window->property("viewReady").toBool());
        auto *panel=item(window->contentItem(),"localSyncPanel");QVERIFY(panel);
        QVERIFY(panel->setProperty("service",QVariant::fromValue(static_cast<QObject *>(&host))));
        host.host("127.0.0.1");QTRY_VERIFY_WITH_TIMEOUT(!host.state()["code"].toString().isEmpty(),10000);
        auto *qr=item(window->contentItem(),"localSyncQr");QVERIFY(qr);
        QTRY_COMPARE(qr->property("status").toInt(),1); // Image.Ready
        for(const auto &size:QList<QSize>{{1000,760},{820,480},{640,480},{390,844},{320,480}}) {
            window->resize(size);QTest::qWait(120);
            // Desktop and phone layouts are separate components; rebind the isolated test peer after a switch.
            QTRY_VERIFY(item(window->contentItem(),"localSyncPanel"));
            panel=item(window->contentItem(),"localSyncPanel");
            QVERIFY(panel->setProperty("service",QVariant::fromValue(static_cast<QObject *>(&host))));
            QTRY_VERIFY(item(window->contentItem(),"localSyncQr"));
            qr=item(window->contentItem(),"localSyncQr");
            QTRY_COMPARE(qr->property("status").toInt(),1);
            auto *flick=window->findChild<QQuickItem *>("pageFlick");QVERIFY(flick);
            const double y=flick->property("contentY").toDouble()+qr->mapToItem(flick,QPointF()).y()-16;
            const double max=qMax(0.0,flick->property("contentHeight").toDouble()-flick->height());
            flick->setProperty("contentY",qBound(0.0,y,max));QTest::qWait(80);
            QVERIFY(qr->width()<=panel->width());QVERIFY(qr->width()>=180);
            const auto top=qr->mapToItem(window->contentItem(),QPointF());
            QVERIFY(top.x()>=0);QVERIFY(top.x()+qr->width()<=window->width()+1);
            if(qEnvironmentVariableIsSet("LEDGER_TEST_SYNC_SHOTS"))
                QVERIFY(window->grabWindow().save(dir.path()+QString("/sync-%1x%2.png").arg(size.width()).arg(size.height())));
        }
        if(const auto output=qEnvironmentVariable("LEDGER_TEST_SYNC_SHOTS");!output.isEmpty()) {
            QDir().mkpath(output);
            for(const auto &f:QDir(dir.path()).entryList({"sync-*.png"},QDir::Files)) QVERIFY(QFile::copy(dir.path()+"/"+f,output+"/"+f));
        }
        QVERIFY2(warnings.isEmpty(),qPrintable(warnings.join('\n')));
        host.pause();QCoreApplication::removeTranslator(&translator);
    }

    void desktopStartsWithoutAnOpenGlContext() {
        QTemporaryDir dir;
        for(const auto &renderer:QStringList{QString(),QString("rhi")}) {
            QProcess app;
            auto env=QProcessEnvironment::systemEnvironment();env.remove("QT_QUICK_BACKEND");env.remove("QSG_RHI_BACKEND");
            if(!renderer.isEmpty()) env.insert("QT_QUICK_BACKEND",renderer);
            env.insert("QT_QPA_PLATFORM","offscreen");env.insert("LEDGER_DATA_DIR",dir.path());
            env.insert("OMARCHY_LOOK_SCREENSHOT",dir.path()+"/startup-"+renderer+".png");env.insert("OMARCHY_LOOK_SIZE","820x480");
            app.setProcessEnvironment(env);app.start(QCoreApplication::applicationDirPath()+"/ledger",{"open"});
            QVERIFY(app.waitForFinished(15000));QCOMPARE(app.exitStatus(),QProcess::NormalExit);QCOMPARE(app.exitCode(),0);
            QVERIFY(QFile::exists(dir.path()+"/startup-"+renderer+".png"));
            QVERIFY2(!app.readAllStandardError().contains("Failed to initialize graphics backend"),"Desktop startup must use its safe renderer fallback.");
        }
    }

    void offlineSymbolFontCoversStoredIconMappings() {
        for(const auto &pair:QList<QPair<QString,QString>>{{":/fonts/LedgerSymbols.ttf",":/LedgerSymbols.js"}}) {
            QFile file(pair.first);
            QVERIFY(file.open(QIODevice::ReadOnly));
            QRawFont font(file.readAll(),24);
            QVERIFY(font.isValid());
            QCOMPARE(font.familyName(),QString("Ledger Symbols Outlined"));
            QFile mapping(pair.second);
            QVERIFY(mapping.open(QIODevice::ReadOnly));
            const QString source=QString::fromUtf8(mapping.readAll());
            QRegularExpression codepoint("\\\\u([0-9a-f]{4})");
            auto matches=codepoint.globalMatch(source);
            int covered=0;
            while(matches.hasNext()) {
                const auto match=matches.next();
                const QString glyph(QChar(match.captured(1).toUShort(nullptr,16)));
                QVERIFY2(font.glyphIndexesForString(glyph).value(0)!=0,qPrintable(match.captured(0)));
                ++covered;
            }
            QVERIFY(covered>=57);
        }
        QVERIFY(!QFile::exists(":/art/hero.svg"));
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

    void unreadableWorkspaceShowsUnavailableInsteadOfZeroBalances() {
        QTemporaryDir dir;
        const auto data=dir.path()+"/data";
        QVERIFY(QDir().mkpath(data));
        const auto original=data+"/Personal.json";
        QVERIFY(write(original,"{broken"));
        Backend backend(nullptr,data);
        QVERIFY(backend.workspace().isEmpty());
        Translator translator(dir.path()+"/language");
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());
        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine,&QQmlEngine::warnings,this,[&](const QList<QQmlError> &errors) {
            for(const auto &error:errors) warnings<<error.toString();
        });
        engine.rootContext()->setContextProperty("translator",&translator);
        engine.rootContext()->setContextProperty("theme",&theme);
        engine.rootContext()->setContextProperty("backend",&backend);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window=qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        window->setProperty("welcoming",false);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        QVERIFY(!window->property("workspaceAvailable").toBool());
        auto *state=item(window->contentItem(),"workspaceError");
        QVERIFY(state);
        QVERIFY(state->isVisible());
        QVERIFY(!item(window->contentItem(),"balance"));
        QVERIFY(backend.createWorkspace("Clean"));
        QTRY_VERIFY(window->property("viewReady").toBool());
        QVERIFY(item(window->contentItem(),"balance"));
        QFile preserved(original);
        QVERIFY(preserved.open(QIODevice::ReadOnly));
        QCOMPARE(preserved.readAll(),QByteArray("{broken"));
        QVERIFY2(warnings.isEmpty(),qPrintable(warnings.join('\n')));
        QCoreApplication::removeTranslator(&translator);
    }

    void billCategoryCanBeSelectedAndReopenedInTheWindow() {
        QTemporaryDir dir;
        Translator translator(dir.path()+"/language");
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());
        Backend backend(nullptr,dir.path()+"/data");
        backend.setReducedMotion(true);
        QVERIFY(backend.saveRecord("accounts",{{"id","cash"},{"name","Cash"},{"currency","USD"},{"amount",100000}}));
        QVERIFY(backend.saveRecord("categories",{{"id","spotify"},{"name","Spotify"},{"kind","expense"},{"icon","spotify"}}));
        QVERIFY(backend.saveRecord("categories",{{"id","salary"},{"name","Salary"},{"kind","income"},{"icon","salary"}}));
        QVERIFY(backend.saveRecord("categories",{{"id","shared"},{"name","Shared"},{"icon","wallet"}}));
        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine,&QQmlEngine::warnings,this,[&](const QList<QQmlError> &errors) {for(const auto &e:errors) warnings<<e.toString();});
        engine.rootContext()->setContextProperty("translator",&translator);
        engine.rootContext()->setContextProperty("theme",&theme);
        engine.rootContext()->setContextProperty("backend",&backend);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window=qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        window->resize(qEnvironmentVariableIsSet("LEDGER_TEST_MOBILE") ? 390 : 1000, qEnvironmentVariableIsSet("LEDGER_TEST_MOBILE") ? 844 : 900);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));
        window->setProperty("page",7);
        QTRY_VERIFY(window->property("viewReady").toBool());
        QTest::keyClick(window,Qt::Key_N,Qt::ControlModifier);
        auto *editor=window->findChild<QObject *>("editor");
        QTRY_VERIFY(editor->property("opened").toBool());
        QCOMPARE(window->property("editTable").toString(),QString("bills"));
        auto *category=item(window->contentItem(),"categoryPicker");
        QVERIFY(category && category->isVisible());
        QCOMPARE(category->property("iconRole").toString(),QString("icon"));
        QCOMPARE(category->property("count").toInt(),3); // Uncategorized, expense, and legacy shared.
        item(window->contentItem(),"nameField")->setProperty("text","Music subscription");
        item(window->contentItem(),"amountField")->setProperty("text","10.99");
        auto *form=window->findChild<QObject *>("entryForm");
        auto *flick=form->property("contentItem").value<QObject *>();
        flick->setProperty("contentY",qMax(0.0,flick->property("contentHeight").toDouble()-flick->property("height").toDouble()));
        auto click=[&](const QString &name) {
            auto *target=item(window->contentItem(),name);
            if(!target || !target->isVisible()) return false;
            QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,target->mapToScene(QPointF(target->width()/2,target->height()/2)).toPoint());
            return true;
        };
        QTest::qWait(80);
        QVERIFY(click("categoryPicker"));
        auto *popup=category->property("popup").value<QObject *>();
        QTRY_VERIFY(popup->property("opened").toBool());
        QTRY_VERIFY(item(window->contentItem(),"categoryPickerOptionText1"));
        QTest::qWait(100);
        const QString evidence=qEnvironmentVariable("LEDGER_TEST_EVIDENCE");
        if(!evidence.isEmpty()) {QDir().mkpath(evidence); window->grabWindow().save(evidence+"/bill-category.png");}
        QVERIFY(click("categoryPickerOptionText1"));
        QTRY_VERIFY(!popup->property("visible").toBool());
        QCOMPARE(category->property("selectedIcon").toString(),QString("spotify"));
        QVERIFY(click("saveEntry"));
        QTRY_VERIFY(!editor->property("visible").toBool());
        QCOMPARE(backend.data()["bills"].toList().size(),1);
        const auto bill=backend.data()["bills"].toList()[0].toMap();
        QCOMPARE(bill["category"].toString(),QString("spotify"));
        QVERIFY(QMetaObject::invokeMethod(window,"openEditor",Q_ARG(QVariant,QVariant("bills")),Q_ARG(QVariant,QVariant(bill))));
        QTRY_VERIFY(editor->property("opened").toBool());
        QCOMPARE(category->property("currentValue").toString(),QString("spotify"));
        QVERIFY(QMetaObject::invokeMethod(editor,"close"));
        QTRY_VERIFY(!editor->property("visible").toBool());
        QVERIFY(backend.payBill(bill["id"].toString(),"cash"));
        QCOMPARE(backend.data()["transactions"].toList().last().toMap()["category"].toString(),QString("spotify"));
        QVERIFY2(warnings.isEmpty(),qPrintable(warnings.join('\n')));
        QCoreApplication::removeTranslator(&translator);
    }

    void calendarAndPlanCompletionWorkInTheRealWindow() {
        QTemporaryDir dir;
        Translator translator(dir.path()+"/language");
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());
        Backend backend(nullptr,dir.path()+"/data");
        backend.setCurrency("LKR");
        backend.setReducedMotion(true);
        QVERIFY(backend.saveRecord("accounts",{{"id","cash"},{"name","Cash"},{"currency","LKR"},{"amount",100000}}));
        for(const auto &icon:QStringList{"grocery","spotify","claude","gym","pool"})
            QVERIFY(backend.saveRecord("categories",{{"id",icon},{"name",icon},{"kind","expense"},{"icon",icon},{"color","#DDF5E9"}}));
        QVERIFY(backend.saveRecord("categories",{{"id","salary"},{"name","Salary"},{"kind","income"},{"icon","salary"},{"color","#DDF5E9"}}));
        QVERIFY(backend.saveRecord("plans",{{"id","salary-plan"},{"name","Salary"},{"currency","LKR"},{"amount",50000},{"type","income"},{"month",backend.month()}}));
        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine,&QQmlEngine::warnings,this,[&](const QList<QQmlError> &errors) {for(const auto &e:errors) warnings<<e.toString();});
        engine.rootContext()->setContextProperty("translator",&translator);
        engine.rootContext()->setContextProperty("theme",&theme);
        engine.rootContext()->setContextProperty("backend",&backend);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window=qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        window->resize(qEnvironmentVariableIsSet("LEDGER_TEST_MOBILE") ? 390 : 1000, qEnvironmentVariableIsSet("LEDGER_TEST_MOBILE") ? 844 : 900);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));
        window->setProperty("page",2);
        QTRY_VERIFY(window->property("viewReady").toBool());
        auto click=[&](const QString &name) {
            auto *target=item(window->contentItem(),name);
            if(!target || !target->isVisible()) return false;
            QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,target->mapToScene(QPointF(target->width()/2,target->height()/2)).toPoint());
            return true;
        };
        // The plan row may sit below the initial viewport.
        auto *page=window->findChild<QObject *>("pageFlick");
        QVERIFY(page);
        QTRY_VERIFY(item(window->contentItem(),"completePlansalary-plan"));
        auto *action=item(window->contentItem(),"completePlansalary-plan");
        QTRY_VERIFY(action->width()>0 && action->height()>0);
        if(auto *controller=engine.incubationController()) controller->incubateFor(100);
        QTest::qWait(80);
        auto *viewport=qobject_cast<QQuickItem *>(page);
        QVERIFY(viewport);
        auto revealAction=[&]() {
            const qreal y=action->mapToItem(viewport,QPointF(action->width()/2,action->height()/2)).y();
            const qreal bottom=viewport->height()-80;
            if(y>=20 && y<=bottom) return true;
            page->setProperty("contentY",qMax(0.0,page->property("contentY").toDouble()+y-bottom/2));
            return false;
        };
        QTRY_VERIFY(revealAction());
        QVERIFY(click("completePlansalary-plan"));
        auto *editor=window->findChild<QObject *>("editor");
        QTRY_VERIFY(editor->property("opened").toBool());
        QCOMPARE(window->property("completingPlan").toString(),QString("salary-plan"));
        QVERIFY(click("saveEntry"));
        QTRY_VERIFY(!editor->property("opened").toBool());
        QCOMPARE(backend.data()["transactions"].toList().size(),1);
        QVERIFY(!backend.data()["plans"].toList()[0].toMap()["transactionId"].toString().isEmpty());
        QTRY_VERIFY(!editor->property("visible").toBool());
        QVERIFY(backend.saveRecord("plans",{{"id","pending-plan"},{"name","Pending plan"},{"currency","LKR"},{"amount",1000},{"type","expense"},{"month",backend.month()},{"date",backend.month()+"-01"}}));
        auto *planPage=window->findChild<QObject *>("monthlyPlanPage");
        QVERIFY(planPage);
        auto entries=[&]() { return planPage->property("entries").value<QJSValue>().toVariant().toList(); };
        QTRY_COMPARE(entries().size(),2);
        QCOMPARE(entries().last().toMap()["id"].toString(),QString("salary-plan"));
        QVERIFY(entries().last().toMap()["_done"].toBool());
        auto *completed=item(window->contentItem(),"upcomingsalary-plan");
        QVERIFY(completed);
        QCOMPARE(completed->property("color").value<QColor>(),QColor("#DCFCE7"));
        QTest::keyClick(window,Qt::Key_N,Qt::ControlModifier);
        QTRY_VERIFY(editor->property("opened").toBool());
        auto *form=window->findChild<QObject *>("entryForm");
        QVERIFY(form);
        auto *flick=form->property("contentItem").value<QObject *>();
        QVERIFY(flick);
        flick->setProperty("contentY",qMax(0.0,flick->property("contentHeight").toDouble()-flick->property("height").toDouble()));
        auto *categories=item(window->contentItem(),"categoryPicker");
        QVERIFY(categories);
        QCOMPARE(categories->property("iconRole").toString(),QString("icon"));
        QVERIFY(click("categoryPicker"));
        auto *options=categories->property("popup").value<QObject *>();
        QVERIFY(options);
        QTRY_VERIFY(options->property("opened").toBool());
        QTRY_VERIFY(item(window->contentItem(),"categoryPickerOptionText2"));
        QTest::qWait(100);
        const QString categoryEvidence=qEnvironmentVariable("LEDGER_TEST_EVIDENCE");
        if(!categoryEvidence.isEmpty()) {
            QDir().mkpath(categoryEvidence);
            window->grabWindow().save(categoryEvidence+"/category-picker.png");
        }
        QVERIFY(click("categoryPickerOptionText2"));
        QTRY_VERIFY(!options->property("visible").toBool());
        QCOMPARE(categories->property("selectedIcon").toString(),QString("spotify"));
        QVERIFY(click("chooseDate"));
        auto *calendar=window->findChild<QObject *>("dateCalendar");
        QVERIFY(calendar);
        QTRY_VERIFY(calendar->property("opened").toBool());
        const QString chosen=backend.month()+"-15";
        QTRY_VERIFY(item(window->contentItem(),"calendarDay"+chosen));
        QTRY_VERIFY(item(window->contentItem(),"calendarDay"+chosen)->width() >= 44);
        QTest::qWait(100);
        const QString evidence=qEnvironmentVariable("LEDGER_TEST_EVIDENCE");
        if(!evidence.isEmpty()) {
            QDir().mkpath(evidence);
            window->grabWindow().save(evidence+"/calendar.png");
        }
        QVERIFY(click("calendarDay"+chosen));
        QTRY_VERIFY(!calendar->property("opened").toBool());
        auto *date=window->findChild<QObject *>("entryDate");
        QVERIFY(date);
        QCOMPARE(date->property("text").toString(),chosen);
        auto *name=item(window->contentItem(),"nameField");
        auto *amount=item(window->contentItem(),"amountField");
        QVERIFY(name && amount);
        name->setProperty("text","Dated plan");
        amount->setProperty("text","24.50");
        QVERIFY(click("saveEntry"));
        QTRY_VERIFY(!editor->property("opened").toBool());
        const auto created=backend.data()["plans"].toList().last().toMap();
        QCOMPARE(created["date"].toString(),chosen);
        QCOMPARE(created["month"].toString(),backend.month());
        QTRY_VERIFY(!editor->property("visible").toBool());
        QTest::qWait(100);
        if(auto *controller=engine.incubationController()) controller->incubateFor(100);
        QVERIFY2(warnings.isEmpty(),qPrintable(warnings.join('\n')));
        QCoreApplication::removeTranslator(&translator);
    }

    void redesignSupportsOfflineWelcomeAndMobileEntry() {
        QTemporaryDir dir;
        Translator translator(dir.path()+"/language");
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());
        Backend backend(nullptr,dir.path()+"/data");
        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine,&QQmlEngine::warnings,this,[&](const QList<QQmlError> &errors) {
            for(const auto &error:errors) warnings<<error.toString();
        });
        engine.rootContext()->setContextProperty("translator",&translator);
        engine.rootContext()->setContextProperty("theme",&theme);
        engine.rootContext()->setContextProperty("backend",&backend);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window=qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        window->resize(390,844);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));
        QVERIFY(window->property("welcoming").toBool());
        auto click=[&](const QString &name) {
            auto *target=item(window->contentItem(),name);
            if(!target || !target->isVisible()) return false;
            QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,target->mapToScene(QPointF(target->width()/2,target->height()/2)).toPoint());
            return true;
        };
        QVERIFY(click("startOffline"));
        QTRY_VERIFY(!window->property("welcoming").toBool());
        QTRY_VERIFY(window->property("viewReady").toBool());
        QCOMPARE(backend.data()["accounts"].toList().size(),0);
        auto *balance=item(window->contentItem(),"balance");
        QVERIFY(balance);
        QCOMPARE(balance->property("font").value<QFont>().family(),QString("JetBrains Mono"));
        QVERIFY(backend.saveRecord("accounts",{{"id","cash"},{"name","Cash"},{"currency","USD"},{"amount",10000}}));
        const auto beforePrivacy=backend.data();
        QVERIFY(click("toggleBalance"));
        QVERIFY(balance->property("text").toString().contains(QChar(0x2022)));
        QCOMPARE(backend.data(),beforePrivacy);
        QVERIFY(click("toggleBalance"));

        QVERIFY(click("monthPicker"));
        QTest::qWait(100);
        auto *currency=item(window->contentItem(),"reportingCurrency");
        QVERIFY(currency);
        QVERIFY(click("reportingCurrency"));
        auto *currencyPopup=currency->property("popup").value<QObject *>();
        QVERIFY(currencyPopup);
        QTRY_VERIFY(currencyPopup->property("opened").toBool());
        QTRY_VERIFY(item(window->contentItem(),"reportingCurrencyOptionText1"));
        auto *option=item(window->contentItem(),"reportingCurrencyOptionText1");
        QCOMPARE(option->property("text").toString(),QString("EUR"));
        QVERIFY(option->property("color").value<QColor>().lightnessF()<0.3);
        QTest::keyClick(window,Qt::Key_Escape);
        QTRY_VERIFY(!currencyPopup->property("visible").toBool());
        QTest::keyClick(window,Qt::Key_Escape);

        QTest::keyClick(window,Qt::Key_N,Qt::ControlModifier);
        auto *editor=window->findChild<QObject *>("editor");
        QVERIFY(editor);
        QTRY_VERIFY(editor->property("opened").toBool());
        auto *name=item(window->contentItem(),"nameField");
        QVERIFY(name);
        name->forceActiveFocus();
        for(char c:QByteArray("Mobile coffee")) QTest::keyClick(window,c);
        auto *amountInput=item(window->contentItem(),"amountField");
        QVERIFY(amountInput);
        amountInput->forceActiveFocus();
        QTRY_VERIFY(item(window->contentItem(),"keypad1") && item(window->contentItem(),"keypad1")->isVisible());
        QTest::qWait(80); // Let the footer finish laying out after amount focus.
        for(const QString &key:QStringList{"1","2",".","3","4"}) {
            auto *button=item(window->contentItem(),"keypad"+key);
            QVERIFY(button);
            QVERIFY(button->height()>=44);
            QVERIFY2(click("keypad"+key),qPrintable("Keypad key became unavailable: "+key));
        }
        QCOMPARE(item(window->contentItem(),"amountField")->property("text").toString(),QString("12.34"));
        QVERIFY(click("saveEntry"));
        QTRY_VERIFY(!editor->property("visible").toBool());
        QCOMPARE(backend.data()["transactions"].toList().size(),1);
        QCOMPARE(backend.data()["transactions"].toList()[0].toMap()["amount"].toLongLong(),1234);

        QVERIFY(click("mobileNav1"));
        QTRY_VERIFY(window->property("viewReady").toBool());
        auto *search=item(window->contentItem(),"activitySearch");
        QVERIFY(search);
        search->forceActiveFocus();
        QTest::keyClick(window,'q');
        QCOMPARE(search->property("text").toString(),QString("q"));
        QVERIFY(window->isVisible());

        window->setProperty("page",4);
        QTRY_VERIFY(window->property("viewReady").toBool());
        QTest::keyClick(window,Qt::Key_N,Qt::ControlModifier);
        QTRY_VERIFY(editor->property("opened").toBool());
        name=item(window->contentItem(),"nameField");
        QVERIFY(name);
        name->forceActiveFocus();
        for(char c:QByteArray("Coffee category")) QTest::keyClick(window,c);
        QVERIFY(!editor->property("iconSelection").toBool());
        QVERIFY(!item(window->contentItem(),"iconPicker")->isVisible());
        QVERIFY(click("color#FF6B2C"));
        QVERIFY(click("saveEntry"));
        QTRY_VERIFY(!editor->property("visible").toBool());
        QCOMPARE(backend.data()["categories"].toList().size(),1);
        QCOMPARE(backend.data()["categories"].toList()[0].toMap()["icon"].toString(),QString("shopping"));
        QCOMPARE(backend.data()["categories"].toList()[0].toMap()["color"].toString(),QString("#FF6B2C"));

        QVERIFY(backend.saveRecord("categories",{{"id","food"},{"name","Food"},{"icon","basket"},{"color","#FF6B2C"}}));
        QVERIFY(backend.saveRecord("budgets",{{"id","limit"},{"name","Food limit"},{"category","food"},{"month",backend.month()},{"currency","USD"},{"amount",1000}}));
        QVERIFY(backend.saveRecord("transactions",{{"name","Groceries"},{"account","cash"},{"category","food"},{"type","expense"},{"amount",1500},{"date",QDate::currentDate().toString(Qt::ISODate)}}));
        window->setProperty("page",5);
        QTRY_VERIFY(window->property("viewReady").toBool());
        auto *budgetStatus=item(window->contentItem(),"budgetStatuslimit");
        QVERIFY(budgetStatus);
        QVERIFY(budgetStatus->property("text").toString().contains("Over budget"));
        window->setProperty("page",10);
        QTRY_VERIFY(window->property("viewReady").toBool());
        auto *sync=item(window->contentItem(),"localSyncStatus");
        QVERIFY(sync);
        QCOMPARE(sync->property("text").toString(),QString("Local sync is off"));
        QVERIFY2(warnings.isEmpty(),qPrintable(warnings.join('\n')));
        QCoreApplication::removeTranslator(&translator);
    }

    void desktopReferenceFormsPreserveRecordsAndDrafts() {
        QTemporaryDir dir;
        Translator translator(dir.path()+"/language");
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());
        Backend backend(nullptr,dir.path()+"/data");
        backend.setCurrency("LKR");
        backend.setReducedMotion(true);
        QVERIFY(backend.saveRecord("accounts",{{"id","cash"},{"name","Cash"},{"currency","LKR"},{"amount",100000}}));
        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine,&QQmlEngine::warnings,this,[&](const QList<QQmlError> &errors) { for(const auto &e:errors) warnings << e.toString(); });
        engine.rootContext()->setContextProperty("translator",&translator);
        engine.rootContext()->setContextProperty("theme",&theme);
        engine.rootContext()->setContextProperty("backend",&backend);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window=qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        window->resize(1320,900);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));
        auto click=[&](const QString &name) {
            auto *target=item(window->contentItem(),name);
            if(!target || !target->isVisible()) return false;
            QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,target->mapToScene(QPointF(target->width()/2,target->height()/2)).toPoint());
            return true;
        };
        window->setProperty("page",3);
        QTRY_VERIFY(window->property("viewReady").toBool());
        QTest::keyClick(window,Qt::Key_N,Qt::ControlModifier);
        QPointer<QObject> editor=window->findChild<QObject *>("editor");
        QVERIFY(editor);
        QTRY_VERIFY(editor->property("opened").toBool());
        QVERIFY(item(window->contentItem(),"nameField"));
        item(window->contentItem(),"nameField")->setProperty("text","Reserve");
        item(window->contentItem(),"amountField")->setProperty("text","2000.00");
        // The popup can report opened before its icon grid has been polished.
        QTRY_VERIFY(item(window->contentItem(),"desktopIconcard")->x()>0);
        QVERIFY(click("desktopIconcard"));
        QVERIFY(click("saveEntry"));
        QTRY_VERIFY(!editor->property("visible").toBool());
        const auto account=backend.data()["accounts"].toList().last().toMap();
        QCOMPARE(account["name"].toString(),QString("Reserve"));
        QCOMPARE(account["icon"].toString(),QString("card"));
        QCOMPARE(account["currency"].toString(),QString("LKR"));
        QCOMPARE(account["amount"].toLongLong(),200000);
        window->setProperty("page",6);
        QTRY_VERIFY(window->property("viewReady").toBool());
        QTest::keyClick(window,Qt::Key_N,Qt::ControlModifier);
        QTRY_VERIFY(editor->property("opened").toBool());
        item(window->contentItem(),"nameField")->setProperty("text","Next trip");
        item(window->contentItem(),"amountField")->setProperty("text","5000.00");
        item(window->contentItem(),"savedField")->setProperty("text","250.00");
        QVERIFY(!editor->property("iconSelection").toBool());
        QVERIFY(!item(window->contentItem(),"iconPicker")->isVisible());
        QVERIFY(click("saveEntry"));
        QTRY_VERIFY(!editor->property("visible").toBool());
        const auto goal=backend.data()["goals"].toList().last().toMap();
        QCOMPARE(goal["icon"].toString(),QString("flight"));
        QCOMPARE(goal["saved"].toLongLong(),25000);
        // The account currency governs transaction records even with another reporting currency selected.
        backend.setCurrency("USD");
        window->setProperty("page",1);
        QTRY_VERIFY(window->property("viewReady").toBool());
        QTest::keyClick(window,Qt::Key_N,Qt::ControlModifier);
        QTRY_VERIFY(editor->property("opened").toBool());
        item(window->contentItem(),"nameField")->setProperty("text","LKR purchase");
        item(window->contentItem(),"amountField")->setProperty("text","10.00");
        QVERIFY(click("saveEntry"));
        QTRY_VERIFY(!editor->property("visible").toBool());
        const auto purchase=backend.data()["transactions"].toList().last().toMap();
        QCOMPARE(purchase["account"].toString(),QString("cash"));
        QVERIFY(!purchase.contains("currency")); // The existing schema derives it from the account.
        QTRY_VERIFY(item(window->contentItem(),"desktopRecordAmount"+purchase["id"].toString()));
        QVERIFY(item(window->contentItem(),"desktopRecordAmount"+purchase["id"].toString())->property("text").toString().contains("LKR 10.00"));
        QCOMPARE(backend.summary()["expense"].toLongLong(),0);
        backend.setCurrency("LKR");
        const auto beforeDraft=backend.data();
        window->setProperty("page",1);
        QTRY_VERIFY(window->property("viewReady").toBool());
        QTest::keyClick(window,Qt::Key_N,Qt::ControlModifier);
        QTRY_VERIFY(editor->property("opened").toBool());
        auto *amountCard=item(window->contentItem(),"desktopAmountCard");
        QVERIFY(amountCard);
        QCOMPARE(amountCard->property("color").value<QColor>(),QColor("#DC2626"));
        QVERIFY(click("transactionTypeTabsOption1"));
        QCOMPARE(amountCard->property("color").value<QColor>(),QColor("#00E013"));
        QVERIFY(click("transactionTypeTabsOption2"));
        QCOMPARE(amountCard->property("color").value<QColor>(),QColor("#7C3AED"));
        item(window->contentItem(),"nameField")->setProperty("text","Unsaved transfer");
        item(window->contentItem(),"amountField")->setProperty("text","24.50");
        window->resize(640,480);
        QTest::qWait(150);
        QVERIFY(editor);
        QVERIFY(editor->property("opened").toBool());
        QCOMPARE(item(window->contentItem(),"nameField")->property("text").toString(),QString("Unsaved transfer"));
        QCOMPARE(item(window->contentItem(),"amountField")->property("text").toString(),QString("24.50"));
        QCOMPARE(backend.data(),beforeDraft);
        QVERIFY(QMetaObject::invokeMethod(editor,"close"));
        QTRY_VERIFY(!window->property("entryEditing").toBool());
        QVERIFY2(warnings.isEmpty(),qPrintable(warnings.join('\n')));
        QCoreApplication::removeTranslator(&translator);
    }

    void pageTransitionsKeepCardsStableAndFinishVisible() {
        QTemporaryDir dir;
        Translator translator(dir.path()+"/language");
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());
        Backend backend(nullptr,dir.path()+"/data");
        QVERIFY(backend.saveRecord("accounts",{{"id","cash"},{"name","Cash"},{"currency","USD"},{"amount",10000}}));
        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine,&QQmlEngine::warnings,this,[&](const QList<QQmlError> &errors) {for(const auto &e:errors) warnings<<e.toString();});
        engine.rootContext()->setContextProperty("translator",&translator);
        engine.rootContext()->setContextProperty("theme",&theme);
        engine.rootContext()->setContextProperty("backend",&backend);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window=qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        window->resize(1320,1024);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        auto *loader=item(window->contentItem(),"currentView");
        QVERIFY(loader);
        for(int route:QList<int>{0,2,1,3,7,6,9,10,0}) {
            window->setProperty("page",route);
            QTRY_VERIFY(window->property("viewReady").toBool());
            QVERIFY(loader->property("item").value<QQuickItem *>());
            auto *loading=item(window->contentItem(),"viewLoadingState");
            QVERIFY(loading);
            QVERIFY(!loading->isVisible());
            const auto cards=loader->findChildren<QQuickItem *>();
            for(auto *card:cards) if(card->metaObject()->indexOfProperty("appeared")>=0) {
                QCOMPARE(card->opacity(),1.0);
                QCOMPARE(card->scale(),1.0);
            }
        }
        // Rapid requests must cancel obsolete loads and the last fade must finish.
        for(int route:QList<int>{2,9,1,10,7,0}) window->setProperty("page",route);
        QTRY_VERIFY(window->property("viewReady").toBool());
        QTRY_COMPARE(loader->opacity(),1.0);
        QVERIFY(item(window->contentItem(),"balance"));
        backend.setReducedMotion(true);
        window->setProperty("page",2);
        QTRY_VERIFY(window->property("viewReady").toBool());
        QCOMPARE(loader->opacity(),1.0);
        QVERIFY2(warnings.isEmpty(),qPrintable(warnings.join('\n')));
        QCoreApplication::removeTranslator(&translator);
    }

    void windowLoadsAndAnswersTheKeyboard() {
        // A temp language and theme, so the test never depends on the desktop's.
        QTemporaryDir dir;
        Translator translator(dir.path() + "/language");
        QCoreApplication::installTranslator(&translator);
        Theme theme(dir.path());
        Backend backend(nullptr,dir.path()+"/data");
        QVERIFY(backend.saveRecord("accounts",{{"id","cash"},{"name","Cash"},{"currency","USD"},{"amount",10000}}));

        QQmlApplicationEngine engine;
        QStringList warnings;
        connect(&engine, &QQmlEngine::warnings, this, [&](const QList<QQmlError> &errors) {
            for (const auto &error : errors)
                warnings << error.toString();
        });
        engine.rootContext()->setContextProperty("translator", &translator);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        QVERIFY(QTest::qWaitForWindowExposed(window));
        window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(window));

        QTRY_VERIFY(item(window->contentItem(),"balance"));
        QTest::keyClick(window,Qt::Key_N,Qt::ControlModifier);
        auto *editor=window->findChild<QObject *>("editor");
        QTRY_VERIFY(editor->property("opened").toBool());
        auto *name=item(window->contentItem(),"nameField");
        QVERIFY(name);
        for(char c:QByteArray("Quiet groceries")) QTest::keyClick(window,c);
        QCOMPARE(name->property("text").toString(),QString("Quiet groceries"));
        auto *amount=item(window->contentItem(),"amountField");
        QVERIFY(amount);
        amount->forceActiveFocus();
        for(char c:QByteArray("12.34")) QTest::keyClick(window,c);
        auto *save=item(window->contentItem(),"saveEntry");
        QVERIFY(save);
        QTest::mouseClick(window,Qt::LeftButton,Qt::NoModifier,save->mapToScene(QPointF(save->width()/2,save->height()/2)).toPoint());
        QTRY_VERIFY(!editor->property("visible").toBool());
        QCOMPARE(backend.data()["transactions"].toList().size(),1);
        QCOMPARE(backend.summary()["expense"].toLongLong(),1234);
        for(int i=0;i<11;++i) {
            window->setProperty("page",i);
            QTRY_VERIFY(window->property("viewReady").toBool());
        }
        for(const auto size:QList<QSize>{QSize(820,480),QSize(640,480)}) {
            window->resize(size);
            QTRY_COMPARE(window->size(),size);
            for(int i=0;i<11;++i) {window->setProperty("page",i); QTRY_VERIFY(window->property("viewReady").toBool());}
        }
        window->resize(390,844);
        QTest::qWait(50);
        for(int i=0;i<11;++i) {window->setProperty("page",i); QTRY_VERIFY(window->property("viewReady").toBool());}
        auto *help = window->findChild<QObject *>("help");
        QTest::keyClick(window, '?');
        QTRY_VERIFY(help->property("opened").toBool());
        // A Material popup animates out: `opened` drops at once, `visible` after.
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!help->property("visible").toBool());

        QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join('\n')));
        QCoreApplication::removeTranslator(&translator);
    }
};

QTEST_MAIN(LedgerTests)
#include "ledger_tests.moc"
