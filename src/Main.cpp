#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QCoreApplication>
#include <QQmlContext>
#include "src/fs/FileBuffer.hpp"

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

	// Must outlive the QML engine: bindings are torn down after
	// QML objects are destroyed.
	FileBuffer bufferCtl;

    QQmlApplicationEngine engine;
	QQmlContext *root = engine.rootContext();

	root->setContextProperty("bufferCtl", &bufferCtl);

    engine.loadFromModule("FastEditor", "Main");

    if (engine.rootObjects().isEmpty())
        return 1;

    return app.exec();
}
