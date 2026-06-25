// Copyright 2026 Markov Dmitry Mikhailovich

#include "singleinstance.h"

#include <QLocalServer>
#include <QLocalSocket>

static const char *SHM_KEY = "absigami-single-instance";
static const char *SOCKET_NAME = "absigami-single-instance";

SingleInstance::SingleInstance(QObject *parent)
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
