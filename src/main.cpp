// Copyright 2026 Markov Dmitry Mikhailovich

#include "about.h"
#include "audiobookshelfapi.h"
#include "mprisplayer.h"

#include <QtWebEngineQuick>

#include <QApplication>
#include <QIcon>
#include <QLocalServer>
#include <QLocalSocket>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QSharedMemory>
#include <QVariantList>
#include <QVariantMap>

static const char *SHM_KEY = "absigami-single-instance";
static const char *SOCKET_NAME = "absigami-single-instance";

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
    app.setWindowIcon(QIcon(QStringLiteral(":/audiobookshelf.svg")));

    SingleInstance instance;
    if (!instance.isPrimary())
        return 0;

    qmlRegisterSingletonInstance<AudiobookshelfApi>("abs", 1, 0, "Api",
        new AudiobookshelfApi(&app));

    qmlRegisterSingletonInstance<MprisPlayer>("abs", 1, 0, "Mpris",
        new MprisPlayer(&app));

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

    engine.load(QStringLiteral("qrc:/abs/qml/main.qml"));

    return app.exec();
}

#include "main.moc"
