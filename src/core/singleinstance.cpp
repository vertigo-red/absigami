// Copyright 2026 Markov Dmitry Mikhailovich

#include "singleinstance.h"

#include <QLocalServer>
#include <QLocalSocket>

SingleInstance::SingleInstance(QObject *parent)
    : QObject(parent)
    , m_lockFile(new QLockFile(
          QStandardPaths::writableLocation(QStandardPaths::TempLocation)
          + QStringLiteral("/absigami.lock"))) {
    m_isPrimary = m_lockFile->tryLock(100);

    if (!m_isPrimary) {
        auto *socket = new QLocalSocket(this);
        socket->connectToServer(QStringLiteral("absigami-single-instance"));
        if (socket->waitForConnected(1000)) {
            socket->write("raise");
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
                            if (socket->readAll().trimmed()
                                == "raise")
                                emit raiseRequested();
                            socket->deleteLater();
                        });
                }
            });
    }
}
