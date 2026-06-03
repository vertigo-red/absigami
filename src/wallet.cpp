// Copyright 2024 <Copyright Owner>

#include "wallet.h"

#ifdef KWALLET_IS_KF5
#include <KWallet/kwallet.h>
#else
#include <KWallet/Wallet>
#endif

#include <QDebug>
#include <QDir>
#include <QJsonDocument>
#include <QJsonObject>

static const char *FOLDER = "absigami";
static const char *KEY_DATA = "credentials";

static KWallet::Wallet *openWallet() {
    const QStringList wallets = {
        KWallet::Wallet::NetworkWallet(),
        KWallet::Wallet::LocalWallet(),
        QStringLiteral("kdewallet"),
        QDir::home().dirName(),
    };
    for (const QString &name : wallets) {
        if (name.isEmpty())
            continue;
        auto *w = KWallet::Wallet::openWallet(name, 0);
        if (w) {
            qDebug() << "KWallet: opened wallet" << name;
            return w;
        }
        qDebug() << "KWallet: could not open" << name;
    }
    qWarning("KWallet: no wallet available"
             " — credentials cannot be stored");
    return nullptr;
}

void Wallet::save(const QString &serverUrl,
                   const QString &username,
                   const QString &token) {
    auto *wallet = openWallet();
    if (!wallet)
        return;

    if (!wallet->hasFolder(QString::fromLatin1(FOLDER)))
        wallet->createFolder(QString::fromLatin1(FOLDER));
    if (!wallet->setFolder(QString::fromLatin1(FOLDER))) {
        qWarning("KWallet: setFolder failed");
        delete wallet;
        return;
    }

    QJsonObject obj;
    obj[QStringLiteral("serverUrl")] = serverUrl;
    obj[QStringLiteral("username")] = username;
    obj[QStringLiteral("token")] = token;
    QByteArray data = QJsonDocument(obj).toJson(
        QJsonDocument::Compact);

    int ret = wallet->writePassword(
        QString::fromLatin1(KEY_DATA), QString::fromUtf8(data));
    if (ret != 0)
        qWarning("KWallet: writePassword failed");
    else
        qDebug() << "KWallet: credentials saved";
    delete wallet;
}

Credentials Wallet::load() {
    Credentials c;
    auto *wallet = openWallet();
    if (!wallet)
        return c;

    if (!wallet->hasFolder(QString::fromLatin1(FOLDER))) {
        delete wallet;
        return c;
    }

    wallet->setFolder(QString::fromLatin1(FOLDER));
    QString value;
    int ret = wallet->readPassword(
        QString::fromLatin1(KEY_DATA), value);
    delete wallet;

    if (ret != 0) {
        qWarning("KWallet: readPassword failed");
        return c;
    }

    QJsonDocument doc = QJsonDocument::fromJson(value.toUtf8());
    if (!doc.isObject()) {
        qWarning("KWallet: stored data is not valid JSON");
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
    auto *wallet = openWallet();
    if (!wallet)
        return;

    if (!wallet->hasFolder(QString::fromLatin1(FOLDER))) {
        delete wallet;
        return;
    }

    wallet->setFolder(QString::fromLatin1(FOLDER));
    wallet->removeEntry(QString::fromLatin1(KEY_DATA));
    qDebug() << "KWallet: credentials cleared";
    delete wallet;
}
