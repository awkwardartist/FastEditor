#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QCoreApplication>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    QQmlApplicationEngine engine;
    engine.loadFromModule("FastEditor", "Main");

    if (engine.rootObjects().isEmpty())
        return 1;

    return app.exec();
}
