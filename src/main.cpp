// Ledger keeps personal finances on the device.

#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QFile>
#include <QDir>
#include <QTextStream>
#include <QStandardPaths>
#include <QIcon>
#include <QKeySequence>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QOpenGLContext>
#include <QSGRendererInterface>
#include <QTimer>
#include <QUrl>

#include "backend.h"
#include "theme.h"
#include "translator.h"

int main(int argc, char *argv[]) {
    const QString command=argc>1 ? QString::fromLocal8Bit(argv[1]) : "open";
    const bool headless=command!="open";
    if(headless) qputenv("QT_QPA_PLATFORM","offscreen");
    QGuiApplication app(argc, argv);
    app.setApplicationName("ledger");
    app.setApplicationVersion("0.3.0");

    // Matches the window to ledger.desktop, so the compositor (Wayland app_id)
    // and the launcher pick up the installed icon. The compiled-in copy covers
    // a run from build/, and needs qt6-svg's icon engine.
    app.setDesktopFileName("ledger");
    app.setWindowIcon(QIcon::fromTheme("ledger", QIcon(":/ledger.svg")));

    QQuickStyle::setStyle("Material");

    // Installed before anything is translated, and every qsTr() binding is
    // re-evaluated when the Omarchy language changes.
    Translator translator;
    app.installTranslator(&translator);

    Theme theme;
    const QString root=qEnvironmentVariable("LEDGER_DATA_DIR");
    Backend backend(nullptr,root);
    const auto args=app.arguments();
    if(headless) {
        bool ok=true;
        QJsonObject result;
        const int ws=args.indexOf("--workspace");
        if(ws>=0 && ws+1<args.size()) ok=backend.selectWorkspace(args[ws+1]);
        if(command=="--help" || command=="--version") {
            QTextStream(stdout) << "Ledger 0.3.0\nledger open | summary | list TABLE | add TABLE JSON | remove TABLE ID\nledger backup PATH | restore PATH | export PATH | import PATH\nledger workspace NAME | demo NAME | skill install\nAll data commands accept --workspace NAME and --json. Amounts in record JSON use integer cents.\n";
            return 0;
        }
        if(ok && !backend.error().isEmpty()) ok=false;
        if(ok) {
            if(command=="summary") result=QJsonObject::fromVariantMap(backend.summary());
            else if(command=="list" && args.size()>2 && Backend::tables().contains(args[2])) result["records"]=QJsonValue::fromVariant(backend.data()[args[2]]);
            else if(command=="add" && args.size()>3) {
                QJsonParseError error;
                auto doc=QJsonDocument::fromJson(args[3].toUtf8(),&error);
                ok=error.error==QJsonParseError::NoError && doc.isObject() && backend.saveRecord(args[2],doc.object().toVariantMap());
            }
            else if(command=="remove" && args.size()>3) ok=backend.removeRecord(args[2],args[3]);
            else if(command=="backup" && args.size()>2) ok=backend.backup(args[2]);
            else if(command=="restore" && args.size()>2) ok=backend.restore(args[2]);
            else if(command=="export" && args.size()>2) ok=backend.exportCsv(args[2]);
            else if(command=="import" && args.size()>2) ok=backend.importCsv(args[2]);
            else if(command=="workspace" && args.size()>2) ok=backend.createWorkspace(args[2]);
            else if(command=="demo" && args.size()>2) ok=backend.createWorkspace(args[2],true);
            else if(command=="skill" && args.size()>2 && args[2]=="install") {
                const QString dir=QDir::homePath()+"/.agents/skills/ledger";
                QDir().mkpath(dir);
                QFile source(":/agent-skill.md"),target(dir+"/SKILL.md");
                ok=source.open(QIODevice::ReadOnly) && target.open(QIODevice::WriteOnly|QIODevice::NewOnly);
                if(ok) {auto bytes=source.readAll(); ok=target.write(bytes)==bytes.size();}
            }
            else ok=false;
        }
        result["ok"]=ok;
        if(!ok) {result["error"]=backend.error().isEmpty()?QString("Invalid command, arguments, JSON, or existing skill file. Run ledger --help."):backend.error(); QTextStream(stderr)<<result["error"].toString()<<'\n';}
        QTextStream(stdout)<<QJsonDocument(result).toJson(QJsonDocument::Compact)<<'\n';
        return ok?0:1;
    }
    if(qEnvironmentVariableIsSet("LEDGER_DEMO")) {
        if(backend.workspaces().contains("Demo")) backend.selectWorkspace("Demo");
        else backend.createWorkspace("Demo",true);
    }

#if defined(Q_OS_LINUX) && !defined(Q_OS_ANDROID)
    // Offscreen platforms cannot create a usable GL render thread on many
    // desktops. Probe before loading QML so startup has a software fallback
    // instead of Qt's fatal scenegraph initialization failure.
    const auto quickBackend=qEnvironmentVariable("QT_QUICK_BACKEND");
    const bool offscreen=QGuiApplication::platformName()=="offscreen" || QGuiApplication::platformName()=="minimal";
    if(offscreen && (quickBackend.isEmpty() || quickBackend=="rhi")) {
        // Omarchy's screenshot helper first requests RHI, even where no GL
        // context exists. Avoid a crash notification for that preview attempt.
        qputenv("QT_QUICK_BACKEND","software");
        QQuickWindow::setGraphicsApi(QSGRendererInterface::Software);
    } else if(quickBackend.isEmpty() && !qEnvironmentVariableIsSet("QSG_RHI_BACKEND")) {
        QOpenGLContext probe;
        if(!probe.create()) QQuickWindow::setGraphicsApi(QSGRendererInterface::Software);
    }
#endif
    backend.sync();
    QQmlApplicationEngine engine;
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
    engine.rootContext()->setContextProperty("translator", &translator);
    engine.rootContext()->setContextProperty("theme", &theme);
    engine.rootContext()->setContextProperty("backend", &backend);
    engine.load(QUrl("qrc:/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;

    // `omarchy agent look app` runs the app offscreen with these set, to see
    // the window without a display: size it to OMARCHY_LOOK_SIZE when given,
    // press the keys in OMARCHY_LOOK_KEYS through the window's Shortcuts,
    // save it once it has settled, and quit.
    if (const QString shot = qEnvironmentVariable("OMARCHY_LOOK_SCREENSHOT"); !shot.isEmpty()) {
        if(qEnvironmentVariableIsSet("LEDGER_LOOK_PAGE")) {
            engine.rootObjects().constFirst()->setProperty("welcoming",false);
            engine.rootObjects().constFirst()->setProperty("page",qEnvironmentVariableIntValue("LEDGER_LOOK_PAGE"));
        }
        const QString popupName=qEnvironmentVariable("LEDGER_LOOK_DIALOG");
        if(!popupName.isEmpty()) {
            QTimer::singleShot(1400,&app,[&engine,popupName] {
                auto *root=engine.rootObjects().constFirst();
                QObject *popup=root->findChild<QObject *>(popupName);
                if(!popup && popupName.startsWith("popup-")) {
                    if(auto *control=root->findChild<QObject *>(popupName.mid(6)))
                        popup=control->property("popup").value<QObject *>();
                }
                if(popup)
                    QMetaObject::invokeMethod(popup,"open");
                else
                    qWarning("Preview popup was not found: %s",qPrintable(popupName));
            });
        }
        if(qEnvironmentVariableIsSet("LEDGER_LOOK_SCROLL")) {
            const double fraction=qBound(0.0,qEnvironmentVariable("LEDGER_LOOK_SCROLL").toDouble(),1.0);
            QTimer::singleShot(700,&app,[&engine,fraction] {
                if(auto *flick=engine.rootObjects().constFirst()->findChild<QObject *>("pageFlick")) {
                    const double maximum=qMax(0.0,flick->property("contentHeight").toDouble()-flick->property("height").toDouble());
                    flick->setProperty("contentY",fraction*maximum);
                }
            });
        }
        const QStringList size = qEnvironmentVariable("OMARCHY_LOOK_SIZE").split('x');
        if (auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst()); window && size.size() == 2)
            window->resize(size[0].toInt(), size[1].toInt());
        const QStringList keys = qEnvironmentVariable("OMARCHY_LOOK_KEYS").split(' ', Qt::SkipEmptyParts);
        for (int i = 0; i < keys.size(); ++i) {
            QTimer::singleShot(800 + i * 300, &app, [&engine, key = QKeySequence(keys[i])] {
                for (QObject *shortcut : engine.rootObjects().constFirst()->findChildren<QObject *>()) {
                    if (qstrcmp(shortcut->metaObject()->className(), "QQuickShortcut") == 0
                        && shortcut->property("enabled").toBool()
                        && QKeySequence(shortcut->property("sequence").toString()) == key) {
                        QMetaObject::invokeMethod(shortcut, "activated");
                        break;
                    }
                }
            });
        }
        const int delay = qEnvironmentVariableIsSet("OMARCHY_LOOK_DELAY_MS") ? qEnvironmentVariableIntValue("OMARCHY_LOOK_DELAY_MS") : 1500;
        QTimer::singleShot(800 + keys.size() * 300 + delay, &app, [&engine, shot] {
            if (auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst()))
                window->grabWindow().save(shot);
            QCoreApplication::exit(0);
        });
    }

    return app.exec();
}
