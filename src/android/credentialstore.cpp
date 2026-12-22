#include "credentialstore.h"

#include <QCoreApplication>
#include <QJniObject>
#include <QJsonDocument>
#include <QJsonObject>

static constexpr auto bridge = "org/absigami/app/AndroidBridge";

static void storeLogin(const QString &data) {
    if (!QJniObject::callStaticMethod<jboolean>(bridge, "save",
            "(Landroid/content/Context;Ljava/lang/String;)Z",
            QNativeInterface::QAndroidApplication::context().object(),
            QJniObject::fromString(data).object<jstring>()))
        qWarning("Cannot update saved credentials");
}

void CredentialStore::save(const QString &serverUrl, const QString &username,
                           const QString &token, const QString &refreshToken) {
    QJsonObject data{{"server", serverUrl}, {"user", username},
                     {"token", token}, {"refresh", refreshToken}};
    storeLogin(QString::fromUtf8(QJsonDocument(data).toJson(QJsonDocument::Compact)));
}

void CredentialStore::load() {
    const auto json = QJniObject::callStaticObjectMethod(bridge, "load",
        "(Landroid/content/Context;)Ljava/lang/String;",
        QNativeInterface::QAndroidApplication::context().object()).toString();
    const auto data = QJsonDocument::fromJson(json.toUtf8()).object();
    Credentials c{data["server"].toString(), data["user"].toString(),
                  data["token"].toString(), data["refresh"].toString()};
    c.valid = !c.serverUrl.isEmpty() && !c.token.isEmpty();
    emit credentialsLoaded(c);
}

void CredentialStore::clear() {
    storeLogin({});
}
