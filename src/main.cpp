#include <QApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);

    QQmlApplicationEngine engine;

    // временный мок-API
    engine.rootContext()->setContextProperty("api", new QObject(&app));

    engine.load(QStringLiteral("qrc:/abs/qml/main.qml"));
    return app.exec();
}
