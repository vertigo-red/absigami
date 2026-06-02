#include <QApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include "audiobookshelfapi.h"

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);

    qmlRegisterSingletonInstance<AudiobookshelfApi>("abs", 1, 0, "Api",
        new AudiobookshelfApi(&app));

    QQmlApplicationEngine engine;
    engine.load(QStringLiteral("qrc:/abs/qml/main.qml"));
    return app.exec();
}
