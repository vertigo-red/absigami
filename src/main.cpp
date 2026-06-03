// Copyright 2024 <Copyright Owner>

#include "audiobookshelfapi.h"

#include <QApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>

int main(int argc, char *argv[]) {
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("absigami"));
    app.setWindowIcon(QIcon(QStringLiteral(":/audiobookshelf.svg")));

    qmlRegisterSingletonInstance<AudiobookshelfApi>("abs", 1, 0, "Api",
        new AudiobookshelfApi(&app));

    QQmlApplicationEngine engine;
    engine.load(QStringLiteral("qrc:/abs/qml/main.qml"));
    return app.exec();
}
