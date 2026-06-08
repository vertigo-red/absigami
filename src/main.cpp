// Copyright 2026 Markov Dmitry Mikhailovich

#include "about.h"
#include "audiobookshelfapi.h"
#include "mprisplayer.h"

#include <QApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QVariantList>
#include <QVariantMap>

int main(int argc, char *argv[]) {
    QApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("absigami"));
    app.setApplicationName(QStringLiteral("absigami"));
    app.setWindowIcon(QIcon(QStringLiteral(":/audiobookshelf.svg")));

    qmlRegisterSingletonInstance<AudiobookshelfApi>("abs", 1, 0, "Api",
        new AudiobookshelfApi(&app));

    qmlRegisterSingletonInstance<MprisPlayer>("abs", 1, 0, "Mpris",
        new MprisPlayer(&app));

    QQmlApplicationEngine engine;
    QQmlContext *ctx = engine.rootContext();
    ctx->setContextProperty(QStringLiteral("aboutVersion"), aboutVersion());

    QVariantList deps;
    for (const auto &d : aboutDependencies()) {
        QVariantMap m;
        m[QStringLiteral("name")] = d.name;
        m[QStringLiteral("version")] = d.version;
        deps.append(m);
    }
    ctx->setContextProperty(QStringLiteral("aboutDependencies"), deps);

    engine.load(QStringLiteral("qrc:/abs/qml/main.qml"));
    return app.exec();
}
