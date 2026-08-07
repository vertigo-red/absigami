// Copyright 2026 Markov Dmitry Mikhailovich

#include "singleinstance.h"

#include <QLocalServer>
#include <QLocalSocket>

static QString schemeUrlFromArguments(const QStringList &arguments) {
    for (const QString &a : arguments) {
        if (a.startsWith(QStringLiteral("audiobookshelf://")))
            return a;
    }
    return QString();
}

SingleInstance::SingleInstance(const QStringList &arguments,
                               QObject *parent)
    : QObject(parent)
    , m_lockFile(new QLockFile(
          QStandardPaths::writableLocation(QStandardPaths::TempLocation)
          + QStringLiteral("/absigami.lock"))) {
    m_isPrimary = m_lockFile->tryLock(100);

    const QString callbackUrl = schemeUrlFromArguments(arguments);

    if (!m_isPrimary) {
        auto *socket = new QLocalSocket(this);
        socket->connectToServer(QStringLiteral("absigami-single-instance"));
        if (socket->waitForConnected(1000)) {
            socket->write(callbackUrl.isEmpty()
                ? QByteArray("raise")
                : callbackUrl.toUtf8());
            socket->waitForBytesWritten(1000);
        }
    } else {
        auto *server = new QLocalServer(this);
        server->removeServer(QStringLiteral("absigami-single-instance"));
        server->listen(QStringLiteral("absigami-single-instance"));
        QObject::connect(
            server, &QLocalServer::newConnection, this,
            [this, server]() {
                while (auto *socket =
                           server->nextPendingConnection()) {
                    QObject::connect(
                        socket, &QLocalSocket::readyRead, this,
                        [this, socket]() {
                            QByteArray payload =
                                socket->readAll().trimmed();
                            if (payload.startsWith(
                                    QByteArray("audiobookshelf://")))
                                emit urlReceived(
                                    QString::fromUtf8(payload));
                            else if (payload == QByteArray("raise"))
                                emit raiseRequested();
                            socket->deleteLater();
                        });
                }
            });
    }
}
