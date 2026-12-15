// Ledger records personal income and expenses.

#include <QGuiApplication>
#if defined(Q_OS_WIN) || defined(Q_OS_ANDROID)
#include <QApplication>
#endif
#include <QStringList>
#include <QIcon>
#include <QKeySequence>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTimer>
#include <QUrl>

#include "backend.h"
#include "googledrive.h"
#include "cli.h"
#include "theme.h"
#include "translator.h"
#include "workspace.h"

int main(int argc, char *argv[]) {
#ifdef Q_OS_ANDROID
    // Android can recreate its OpenGL surface as the activity resumes.
    // Keep the 2D interface on the GUI render loop, without depth batching.
    qputenv("ANDROID_OPENSSL_SUFFIX", "_3");
    qputenv("QSG_RENDER_LOOP", "basic");
    qputenv("QSG_NO_DEPTH_BUFFER", "1");
#else
    QStringList args;
    for (int i = 1; i < argc; ++i)
        args.append(QString::fromLocal8Bit(argv[i]));
    if (!args.isEmpty() && args != QStringList{"open"}) {
        QCoreApplication app(argc, argv);
        app.setApplicationName("ledger");
        app.setApplicationVersion(LEDGER_VERSION);
        return runCommand(app.arguments().mid(1));
    }
#endif

#if defined(Q_OS_WIN) || defined(Q_OS_ANDROID)
    QApplication app(argc, argv);
#else
    QGuiApplication app(argc, argv);
#endif
    app.setApplicationName("ledger");
    app.setApplicationVersion(LEDGER_VERSION);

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
    Workspace workspace(Workspace::defaultPath(), Backend::defaultPath());
    if (!qEnvironmentVariableIsSet("OMARCHY_LOOK_SCREENSHOT")) {
        workspace.restoreWorkplace();
        QTimer::singleShot(0, &workspace, &Workspace::postSchedule);
    }

    GoogleDrive googleDrive(workspace);
    QQmlApplicationEngine engine;
    engine.setInitialProperties({{"googleDrive", QVariant::fromValue(static_cast<QObject *>(&googleDrive))}});
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
    engine.rootContext()->setContextProperty("translator", &translator);
    engine.rootContext()->setContextProperty("theme", &theme);
    engine.rootContext()->setContextProperty("workspace", &workspace);
    engine.load(QUrl("qrc:/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;

    // `omarchy agent look app` runs the app offscreen with these set, to see
    // the window without a display: size it to OMARCHY_LOOK_SIZE when given,
    // press the keys in OMARCHY_LOOK_KEYS through the window's Shortcuts,
    // save it once it has settled, and quit.
    if (const QString shot = qEnvironmentVariable("OMARCHY_LOOK_SCREENSHOT"); !shot.isEmpty()) {
        const QStringList size = qEnvironmentVariable("OMARCHY_LOOK_SIZE").split('x');
        if (auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst()); window && size.size() == 2)
            window->resize(size[0].toInt(), size[1].toInt());
        // Select a workspace before invoking shortcuts in an offscreen preview.
        bool hasPage = false;
        const int page = qEnvironmentVariableIntValue("LEDGER_LOOK_PAGE", &hasPage);
        if (hasPage)
            QMetaObject::invokeMethod(engine.rootObjects().constFirst(), "selectPage", Q_ARG(QVariant, page));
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
            QCoreApplication::quit();
        });
    }

    return app.exec();
}
