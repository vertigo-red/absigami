#include <QApplication>          // правильный заголовок
#include <QQmlApplicationEngine>

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);   // теперь найдётся
    QQmlApplicationEngine engine;
    engine.load(u"qrc:/abs/qml/main.qml"_qs);
    return app.exec();
}
