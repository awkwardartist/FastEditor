#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QCoreApplication>
#include <QQmlContext>
#include "src/fs/FileBuffer.hpp"

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    QQmlApplicationEngine engine;
	QQmlContext *root = engine.rootContext();

	// instantiate all QML objects that exist
	// in the C++ sources 
	FileBuffer bufferCtl;
	root->setContextProperty("bufferCtl", &bufferCtl);

    engine.loadFromModule("FastEditor", "Main");

    if (engine.rootObjects().isEmpty())
        return 1;

    return app.exec();
}
