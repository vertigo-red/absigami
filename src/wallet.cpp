// Copyright 2026 Markov Dmitry Mikhailovich

#include "wallet.h"

#include <qt6keychain/keychain.h>

#include <QEventLoop>
#include <QJsonDocument>
#include <QJsonObject>

static const char *SERVICE = "absigami";
static const char *KEY_DATA = "credentials";

void Wallet::save(const QString &serverUrl,
                  const QString &username,
                  const QString &token) {
    QJsonObject obj;
    obj[QStringLiteral("serverUrl")] = serverUrl;
    obj[QStringLiteral("username")] = username;
    obj[QStringLiteral("token")] = token;
    QByteArray data = QJsonDocument(obj).toJson(
        QJsonDocument::Compact);

    auto *job = new QKeychain::WritePasswordJob(
        QString::fromLatin1(SERVICE));
    job->setKey(QString::fromLatin1(KEY_DATA));
    job->setTextData(QString::fromUtf8(data));

    QEventLoop loop;
    QObject::connect(job, &QKeychain::Job::finished,
                     &loop, &QEventLoop::quit);
    job->start();
    loop.exec();

    if (job->error())
        qWarning("QtKeychain: save failed: %s",
                 qPrintable(job->errorString()));
}

Credentials Wallet::load() {
    Credentials c;

    auto *job = new QKeychain::ReadPasswordJob(
        QString::fromLatin1(SERVICE));
    job->setKey(QString::fromLatin1(KEY_DATA));

    QEventLoop loop;
    QObject::connect(job, &QKeychain::Job::finished,
                     &loop, &QEventLoop::quit);
    job->start();
    loop.exec();

    if (job->error()) {
        if (job->error() != QKeychain::EntryNotFound)
            qWarning("QtKeychain: load failed: %s",
                     qPrintable(job->errorString()));
        return c;
    }

    QJsonDocument doc = QJsonDocument::fromJson(
        job->textData().toUtf8());
    if (!doc.isObject()) {
        qWarning("QtKeychain: stored data is not valid JSON");
        return c;
    }

    QJsonObject obj = doc.object();
    c.serverUrl = obj[QStringLiteral("serverUrl")].toString();
    c.username = obj[QStringLiteral("username")].toString();
    c.token = obj[QStringLiteral("token")].toString();
    c.valid = !c.token.isEmpty();
    return c;
}

void Wallet::clear() {
    auto *job = new QKeychain::DeletePasswordJob(
        QString::fromLatin1(SERVICE));
    job->setKey(QString::fromLatin1(KEY_DATA));

    QEventLoop loop;
    QObject::connect(job, &QKeychain::Job::finished,
                     &loop, &QEventLoop::quit);
    job->start();
    loop.exec();

    if (job->error() && job->error() != QKeychain::EntryNotFound)
        qWarning("QtKeychain: clear failed: %s",
                 qPrintable(job->errorString()));
}
