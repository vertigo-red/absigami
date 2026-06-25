// Copyright 2026 Markov Dmitry Mikhailovich

#include "about.h"
#include "audiobookshelfapi.h"
#include "bookserver.h"
#include "mprisplayer.h"
#include "settings.h"

#include <QtWebEngineQuick>

#include <QApplication>
#include <QIcon>
#include <QLocale>
#include <QTranslator>
#include <QLocalServer>
#include <QLocalSocket>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QSharedMemory>
#include <QVariantList>
#include <QVariantMap>
#include <QtWebChannelQuick/QQmlWebChannel>

static const char *SHM_KEY = "absigami-single-instance";
static const char *SOCKET_NAME = "absigami-single-instance";

class ReaderBridge : public QObject {
    Q_OBJECT
 public:
    using QObject::QObject;
    Q_INVOKABLE void dispatch(const QString &json) {
        emit messageReceived(json);
    }
 signals:
    void messageReceived(const QString &json);
};

class SingleInstance : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool isPrimary READ isPrimary CONSTANT)

 public:
    explicit SingleInstance(QObject *parent = nullptr)
        : QObject(parent)
        , m_sharedMemory(
              new QSharedMemory(QString::fromLatin1(SHM_KEY), this)) {
        if (!m_sharedMemory->create(1)) {
            m_sharedMemory->attach();
            m_isPrimary = false;
        }
        if (!m_isPrimary) {
            auto *socket = new QLocalSocket(this);
            socket->connectToServer(QString::fromLatin1(SOCKET_NAME));
            if (socket->waitForConnected(1000)) {
                socket->write("raise");
                socket->waitForBytesWritten(1000);
            }
        } else {
            auto *server = new QLocalServer(this);
            server->removeServer(QString::fromLatin1(SOCKET_NAME));
            server->listen(QString::fromLatin1(SOCKET_NAME));
            QObject::connect(
                server, &QLocalServer::newConnection, this,
                [this, server]() {
                    while (auto *socket =
                               server->nextPendingConnection()) {
                        QObject::connect(
                            socket, &QLocalSocket::readyRead, this,
                            [this, socket]() {
                                if (socket->readAll().trimmed()
                                    == "raise")
                                    emit raiseRequested();
                                socket->deleteLater();
                            });
                    }
                });
        }
    }

    bool isPrimary() const { return m_isPrimary; }

 signals:
    void raiseRequested();

 private:
    QSharedMemory *m_sharedMemory;
    bool m_isPrimary = true;
};

int main(int argc, char *argv[]) {
    QtWebEngineQuick::initialize();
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

    SingleInstance instance;
    if (!instance.isPrimary())
        return 0;

    auto *settings = new Settings(&app);
    auto *api = new AudiobookshelfApi(settings, &app);
    auto *bookServer = new BookServer(&app);
    api->setBookServer(bookServer);

    auto *readerBridge = new ReaderBridge(&app);
    readerBridge->setObjectName(QStringLiteral("readerBridge"));

    auto *readerChannel = new QQmlWebChannel(&app);
    readerChannel->registerObject(QStringLiteral("readerBridge"), readerBridge);

    qmlRegisterSingletonInstance<Settings>(
        "abs", 1, 0, "AppSettings", settings);
    qmlRegisterSingletonInstance<AudiobookshelfApi>(
        "abs", 1, 0, "Api", api);
    qmlRegisterSingletonInstance<MprisPlayer>("abs", 1, 0, "Mpris",
        new MprisPlayer(&app));
    qmlRegisterSingletonInstance<BookServer>("abs", 1, 0, "BookServer",
        bookServer);

    QQmlApplicationEngine engine;
    QQmlContext *ctx = engine.rootContext();
    ctx->setContextProperty(QStringLiteral("aboutVersion"), aboutVersion());
    ctx->setContextProperty(QStringLiteral("singleInstance"), &instance);
    ctx->setContextProperty(QStringLiteral("readerBridge"), readerBridge);
    ctx->setContextProperty(QStringLiteral("readerChannel"), readerChannel);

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
