// Copyright 2026 Markov Dmitry Mikhailovich

#include "credentialstore.h"

#include <qt6keychain/keychain.h>

#include <QJsonDocument>
#include <QJsonObject>

static const char *SERVICE = "absigami";
static const char *KEY_DATA = "credentials";

void CredentialStore::save(const QString &serverUrl,
                  const QString &username,
                  const QString &token,
                  const QString &refreshToken) {
    QJsonObject obj;
    obj[QStringLiteral("serverUrl")] = serverUrl;
    obj[QStringLiteral("username")] = username;
    obj[QStringLiteral("token")] = token;
    obj[QStringLiteral("refreshToken")] = refreshToken;
    QByteArray data = QJsonDocument(obj).toJson(
        QJsonDocument::Compact);

    auto *job = new QKeychain::WritePasswordJob(
        QString::fromLatin1(SERVICE));
    job->setKey(QString::fromLatin1(KEY_DATA));
    job->setTextData(QString::fromUtf8(data));

    connect(job, &QKeychain::Job::finished, this,
        [this, job]() {
            bool ok = job->error() == QKeychain::NoError;
            if (!ok)
                qWarning("QtKeychain: save failed: %s",
                    qPrintable(job->errorString()));
            job->deleteLater();
        });

    job->start();
}

void CredentialStore::load() {
    auto *job = new QKeychain::ReadPasswordJob(
        QString::fromLatin1(SERVICE));
    job->setKey(QString::fromLatin1(KEY_DATA));

    connect(job, &QKeychain::Job::finished, this,
        [this, job]() {
            Credentials c;

            if (job->error()) {
                if (job->error() != QKeychain::EntryNotFound)
                    qWarning("QtKeychain: load failed: %s",
                        qPrintable(job->errorString()));
                emit credentialsLoaded(c);
                job->deleteLater();
                return;
            }

            QJsonDocument doc = QJsonDocument::fromJson(
                job->textData().toUtf8());
            if (!doc.isObject()) {
                qWarning(
                    "QtKeychain: stored data is not valid JSON");
                emit credentialsLoaded(c);
                job->deleteLater();
                return;
            }

            QJsonObject obj = doc.object();
            c.serverUrl =
                obj[QStringLiteral("serverUrl")].toString();
            c.username =
                obj[QStringLiteral("username")].toString();
            c.token = obj[QStringLiteral("token")].toString();
            c.refreshToken = obj[QStringLiteral("refreshToken")].toString();
            c.valid = !c.token.isEmpty();
            emit credentialsLoaded(c);
            job->deleteLater();
        });

    job->start();
}

void CredentialStore::clear() {
    auto *job = new QKeychain::DeletePasswordJob(
        QString::fromLatin1(SERVICE));
    job->setKey(QString::fromLatin1(KEY_DATA));

    connect(job, &QKeychain::Job::finished, this,
        [this, job]() {
            bool ok = job->error() == QKeychain::NoError
                      || job->error()
                          == QKeychain::EntryNotFound;
            if (!ok)
                qWarning("QtKeychain: clear failed: %s",
                    qPrintable(job->errorString()));
            job->deleteLater();
        });

    job->start();
}
