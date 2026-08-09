// Copyright 2026 Markov Dmitry Mikhailovich

#include "about.h"
#include "audiobookshelfapi.h"
#include "bookpageitem.h"
#include "cbzreader.h"
#include "idledetector.h"
#include "mprisplayer.h"
#include "pdfbookdocument.h"
#include "settings.h"
#include "singleinstance.h"
#include "textbookdocument.h"

#include <QApplication>
#include <QDebug>
#include <QFile>
#include <QIcon>
#include <QLocale>
#include <QTranslator>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QVariantList>
#include <QVariantMap>

int main(int argc, char *argv[]) {
    QApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("absigami"));
    app.setApplicationName(QStringLiteral("absigami"));
    app.setWindowIcon(QIcon(QStringLiteral(":/absigami.svg")));

    QTranslator translator;
    const QString langEnv = qEnvironmentVariable("LANG");
    if (!langEnv.isEmpty()) {
        QString l = langEnv.left(langEnv.indexOf(QLatin1Char('.')));
        l.replace(QLatin1Char('-'), QLatin1Char('_'));
        QString path =
            QStringLiteral(":/translations/absigami_%1.qm").arg(l);
        if (!translator.load(path) && l.size() >= 2) {
            path = QStringLiteral(":/translations/absigami_%1.qm")
                       .arg(l.left(2));
            (void)translator.load(path);
        }
    }
    if (translator.isEmpty()) {
        const QStringList uiLanguages = QLocale::system().uiLanguages();
        for (const QString &locale : uiLanguages) {
            if (locale.size() >= 2) {
                const QString path =
                    QStringLiteral(":/translations/absigami_%1.qm")
                        .arg(locale.left(2));
                if (translator.load(path))
                    break;
            }
        }
    }
    if (!translator.isEmpty())
        app.installTranslator(&translator);

    const QStringList args = app.arguments();
    const QString oidcCallbackUrl = findCallbackUrl(args);

    SingleInstance instance(args);
    qDebug() << "main: args =" << args
             << "oidcCallbackUrl =" << oidcCallbackUrl
             << "isPrimary =" << instance.isPrimary();
    if (!instance.isPrimary()) {
        QFile log(QStringLiteral("/tmp/absigami_secondary_argv.log"));
        if (log.open(QIODevice::WriteOnly | QIODevice::Append)) {
            log.write(args.join(QLatin1Char('|')).toUtf8());
            log.write("\n");
        }
        return 0;
    }

    auto *settings = new Settings(&app);
    auto *api = new AudiobookshelfApi(settings, &app);

    if (!oidcCallbackUrl.isEmpty())
        api->handleOidcCallbackUrl(oidcCallbackUrl);
    QObject::connect(&instance, &SingleInstance::urlReceived,
        api, &AudiobookshelfApi::handleOidcCallbackUrl);

    qmlRegisterSingletonInstance<Settings>(
        "abs", 1, 0, "AppSettings", settings);
    qmlRegisterSingletonInstance<AudiobookshelfApi>(
        "abs", 1, 0, "Api", api);
    qmlRegisterSingletonInstance<MprisPlayer>("abs", 1, 0, "Mpris",
        new MprisPlayer(&app));
    qmlRegisterSingletonInstance<IdleDetector>("abs", 1, 0, "IdleDetector",
        new IdleDetector(&app));

    qmlRegisterType<BookPageItem>("abs.reader", 1, 0, "BookPageItem");
    qmlRegisterType<TextBookDocument>("abs.reader", 1, 0, "TextBookDocument");
    qmlRegisterType<CbzReader>("abs.reader", 1, 0, "CbzReader");
    qmlRegisterType<PdfBookDocument>("abs.reader", 1, 0, "PdfBookDocument");

    QQmlApplicationEngine engine;
    QQmlContext *ctx = engine.rootContext();
    ctx->setContextProperty(QStringLiteral("aboutVersion"), aboutVersion());
    ctx->setContextProperty(QStringLiteral("singleInstance"), &instance);

    QVariantList deps;
    for (const auto &d : aboutDependencies()) {
        QVariantMap m;
        m[QStringLiteral("name")] = d.name;
        m[QStringLiteral("version")] = d.version;
        deps.append(m);
    }
    ctx->setContextProperty(QStringLiteral("aboutDependencies"), deps);

    QObject::connect(&app, &QApplication::aboutToQuit, [api]() {
        api->closeSession();
    });

    engine.loadFromModule(QStringLiteral("abs"), QStringLiteral("App"));

    return app.exec();
}

#include "main.moc"
