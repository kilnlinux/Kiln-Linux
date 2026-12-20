#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include "runner.h"

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("Kiln Hub"));
    app.setDesktopFileName(QStringLiteral("kiln-hub"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("kiln")));

    // --tab software|kernels|updates opens that tab (the welcome app uses it).
    const QStringList tabs{QStringLiteral("software"), QStringLiteral("kernels"), QStringLiteral("updates")};
    const int i = app.arguments().indexOf(QStringLiteral("--tab"));
    const int tab = i >= 0 && i + 1 < app.arguments().size() ? qMax(0, int(tabs.indexOf(app.arguments().at(i + 1)))) : 0;

    Runner runner;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("runner"), &runner);
    engine.rootContext()->setContextProperty(QStringLiteral("initialTab"), tab);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("KilnHub", "Main");
    return app.exec();
}
