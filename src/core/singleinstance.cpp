// Copyright 2026 Markov Dmitry Mikhailovich

#include "singleinstance.h"

#include <QLocalServer>
#include <QLocalSocket>
#include <QStandardPaths>
#include <QUrl>

static QString normalizedCallbackUrl(const QString &input) {
    QString s = input.trimmed();
    if (s.size() >= 2
        && ((s.startsWith(QLatin1Char('"'))
                && s.endsWith(QLatin1Char('"')))
            || (s.startsWith(QLatin1Char('\''))
                && s.endsWith(QLatin1Char('\'')))))
        s = s.mid(1, s.size() - 2);

    if (s.startsWith(QStringLiteral("file://"), Qt::CaseInsensitive))
        s = s.mid(7);
    if (s.startsWith(QStringLiteral("url:"), Qt::CaseInsensitive))
        s = s.mid(4);

    const QString marker = QStringLiteral("absigami");
    int idx = s.indexOf(marker, Qt::CaseInsensitive);
    if (idx > 0)
        s = s.mid(idx);

    if (s.startsWith(marker, Qt::CaseInsensitive)) {
        const QString rest = s.mid(marker.size());
        if (rest.startsWith(QStringLiteral("://")))
            return QStringLiteral("absigami://")
                + rest.mid(3);
        if (rest.startsWith(QStringLiteral("%3a"),
                           Qt::CaseInsensitive)) {
            const QString decoded = QUrl::fromPercentEncoding(
                (QStringLiteral("absigami") + rest).toUtf8());
            if (decoded.startsWith(
                    QStringLiteral("absigami://")))
                return decoded;
        }
    }
    return QString();
}

QString findCallbackUrl(const QStringList &arguments) {
    for (const QString &a : arguments) {
        const QString url = normalizedCallbackUrl(a);
        if (!url.isEmpty())
            return url;
    }
    return QString();
}

SingleInstance::SingleInstance(const QStringList &arguments,
                               QObject *parent)
    : QObject(parent)
    , m_lockFile(new QLockFile(
          QStandardPaths::writableLocation(QStandardPaths::TempLocation)
          + QStringLiteral("/absigami.lock"))) {
#ifdef Q_OS_ANDROID
    // Android routes new intents to the existing activity.
    m_isPrimary = true;
    return;
#endif
    m_isPrimary = m_lockFile->tryLock(100);

    const QString callbackUrl = findCallbackUrl(arguments);

    if (!m_isPrimary) {
        const QByteArray payload = callbackUrl.isEmpty()
            ? QByteArray("raise")
            : callbackUrl.toUtf8();
        auto *socket = new QLocalSocket(this);
        socket->connectToServer(QStringLiteral("absigami-single-instance"));
        if (socket->waitForConnected(1000)) {
            socket->write(payload);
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
                                    QByteArray("absigami://")))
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
