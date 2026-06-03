// Copyright 2024 <Copyright Owner>

#include "audiobookshelfapi.h"

#include <QSslError>
#include <QUrl>
#include <QUrlQuery>

#include "wallet.h"

AudiobookshelfApi::AudiobookshelfApi(QObject *parent)
    : QObject(parent)
    , m_nam(new QNetworkAccessManager(this))
{
}

bool AudiobookshelfApi::isLoggedIn() const {
    return !m_token.isEmpty();
}

QString AudiobookshelfApi::username() const {
    return m_username;
}

QString AudiobookshelfApi::serverUrl() const {
    return m_serverUrl;
}

void AudiobookshelfApi::setServerUrl(const QString &url) {
    QString clean = url;
    while (clean.endsWith(QLatin1Char('/')))
        clean.chop(1);
    if (m_serverUrl != clean) {
        m_serverUrl = clean;
        emit serverUrlChanged();
    }
}

void AudiobookshelfApi::setToken(const QString &token) {
    if (m_token != token) {
        m_token = token;
        emit loggedInChanged();
    }
}

QString AudiobookshelfApi::token() const {
    return m_token;
}

QNetworkRequest AudiobookshelfApi::makeRequest(
    const QString &path) const {
    QUrl url(m_serverUrl + path);
    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::ContentTypeHeader,
                  QStringLiteral("application/json"));
    if (!m_token.isEmpty())
        req.setRawHeader("Authorization",
                         ("Bearer " + m_token).toUtf8());
    return req;
}

void AudiobookshelfApi::handleReply(
    QNetworkReply *reply,
    std::function<void(const QJsonDocument &)> onSuccess,
    std::function<void(const QString &)> onError) {
    connect(reply, &QNetworkReply::sslErrors, this,
            [reply](const QList<QSslError> &) {
                reply->ignoreSslErrors();
            });

    connect(reply, &QNetworkReply::finished, this,
            [this, reply, onSuccess, onError]() {
        reply->deleteLater();
        int httpStatus = reply->attribute(
            QNetworkRequest::HttpStatusCodeAttribute).toInt();

        if (reply->error() != QNetworkReply::NoError) {
            QString msg = reply->errorString();
            QByteArray body = reply->readAll();
            QString requestedUrl = reply->url().toString();

            if (!body.isEmpty()) {
                QJsonDocument doc = QJsonDocument::fromJson(body);
                if (doc.isObject()) {
                    QJsonObject obj = doc.object();
                    QString err = obj.value(
                        QStringLiteral("error")).toString();
                    if (err.isEmpty())
                        err = obj.value(
                            QStringLiteral("message")).toString();
                    if (!err.isEmpty())
                        msg = err;
                } else if (!body.trimmed().isEmpty()) {
                    msg = QString::fromUtf8(
                        body.left(200).trimmed());
                }
            }
            if (httpStatus > 0)
                msg = QStringLiteral(
                    "[HTTP %1] %2\n\nURL: %3")
                    .arg(httpStatus).arg(msg).arg(requestedUrl);
            if (onError)
                onError(msg);
            else
                emit requestError(msg);
            return;
        }
        QByteArray data = reply->readAll();
        QJsonDocument doc = QJsonDocument::fromJson(data);
        if (onSuccess)
            onSuccess(doc);
    });
}

void AudiobookshelfApi::login(const QString &serverUrl,
                               const QString &username,
                               const QString &password) {
    setServerUrl(serverUrl);

    QUrl url(m_serverUrl + QStringLiteral("/login"));
    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::ContentTypeHeader,
                  QStringLiteral("application/json"));
    req.setRawHeader("Accept", "application/json");
    req.setAttribute(QNetworkRequest::RedirectPolicyAttribute,
                     QNetworkRequest::NoLessSafeRedirectPolicy);

    QJsonObject body;
    body[QStringLiteral("username")] = username;
    body[QStringLiteral("password")] = password;

    QNetworkReply *reply = m_nam->post(
        req, QJsonDocument(body).toJson(QJsonDocument::Compact));
    connect(reply, &QNetworkReply::sslErrors, this,
            [reply](const QList<QSslError> &) {
                reply->ignoreSslErrors();
            });

    handleReply(reply,
        [this, username](const QJsonDocument &doc) {
            QJsonObject obj = doc.object();
            QJsonObject user = obj[
                QStringLiteral("user")].toObject();
            m_token = user[QStringLiteral("token")].toString();
            m_username = user[
                QStringLiteral("username")].toString();
            if (m_username.isEmpty())
                m_username = username;
            emit usernameChanged();
            emit loggedInChanged();
            emit loginSuccess(m_token);
        },
        [this](const QString &msg) {
            emit loginError(msg);
        });
}

void AudiobookshelfApi::authorize() {
    QNetworkReply *reply = m_nam->get(
        makeRequest(QStringLiteral("/api/me")));
    connect(reply, &QNetworkReply::sslErrors, this,
            [reply](const QList<QSslError> &) {
                reply->ignoreSslErrors();
            });
    handleReply(reply,
        [this](const QJsonDocument &) {
            emit authorizeSuccess();
        },
        [this](const QString &msg) {
            m_token.clear();
            emit loggedInChanged();
            emit authorizeError(msg);
        });
}

void AudiobookshelfApi::persistCredentials() {
    Wallet::save(m_serverUrl, m_username, m_token);
}

void AudiobookshelfApi::restoreCredentials() {
    auto c = Wallet::load();
    if (!c.valid)
        return;
    setServerUrl(c.serverUrl);
    m_username = c.username;
    m_token = c.token;
    emit usernameChanged();
    emit loggedInChanged();
}

void AudiobookshelfApi::clearPersistedCredentials() {
    Wallet::clear();
}

void AudiobookshelfApi::logout() {
    m_token.clear();
    m_username.clear();
    emit usernameChanged();
    emit loggedInChanged();
}

void AudiobookshelfApi::fetchLibraries() {
    QNetworkReply *reply = m_nam->get(
        makeRequest(QStringLiteral("/api/libraries")));
    handleReply(reply, [this](const QJsonDocument &doc) {
        QJsonArray arr = doc.object()[
            QStringLiteral("libraries")].toArray();
        QVariantList out;
        for (const QJsonValue &v : arr)
            out.append(v.toObject().toVariantMap());
        emit librariesFetched(out);
    });
}

void AudiobookshelfApi::fetchLibraryItems(
    const QString &libraryId) {
    QString path = QStringLiteral(
        "/api/libraries/%1/items?expanded=1").arg(libraryId);
    QNetworkReply *reply = m_nam->get(makeRequest(path));
    handleReply(reply, [this](const QJsonDocument &doc) {
        QJsonArray arr = doc.object()[
            QStringLiteral("results")].toArray();
        QVariantList out;
        for (const QJsonValue &v : arr)
            out.append(v.toObject().toVariantMap());
        emit libraryItemsFetched(out);
    });
}

void AudiobookshelfApi::fetchItem(const QString &itemId) {
    QString path = QStringLiteral("/api/items/%1").arg(itemId);
    QNetworkReply *reply = m_nam->get(makeRequest(path));
    handleReply(reply, [this](const QJsonDocument &doc) {
        emit itemFetched(doc.object().toVariantMap());
    });
}

void AudiobookshelfApi::fetchPlaylists() {
    QNetworkReply *reply = m_nam->get(
        makeRequest(QStringLiteral("/api/playlists")));
    handleReply(reply, [this](const QJsonDocument &doc) {
        QJsonArray arr = doc.object().value(
            QStringLiteral("playlists")).toArray();
        QVariantList out;
        for (const QJsonValue &v : arr)
            out.append(v.toObject().toVariantMap());
        emit playlistsFetched(out);
    });
}

void AudiobookshelfApi::fetchCollections(
    const QString &libraryId) {
    QString path = QStringLiteral(
        "/api/libraries/%1/collections?minified=0&expanded=1")
        .arg(libraryId);
    QNetworkReply *reply = m_nam->get(makeRequest(path));
    handleReply(reply, [this](const QJsonDocument &doc) {
        QJsonObject obj = doc.object();
        QJsonArray arr = obj.value(
            QStringLiteral("results")).toArray();
        if (arr.isEmpty())
            arr = obj.value(
                QStringLiteral("collections")).toArray();
        QVariantList out;
        for (const QJsonValue &v : arr)
            out.append(v.toObject().toVariantMap());
        qDebug().noquote() << "Collections API response:"
            << QJsonDocument(obj).toJson(QJsonDocument::Compact);
        emit collectionsFetched(out);
    });
}

void AudiobookshelfApi::updateProgress(
    const QString &libraryItemId,
    double currentTime,
    double duration) {
    QString path = QStringLiteral(
        "/api/items/%1/progress").arg(libraryItemId);
    QNetworkReply *reply = m_nam->post(makeRequest(path),
        QJsonDocument(QJsonObject{
            {QStringLiteral("duration"), duration},
            {QStringLiteral("currentTime"), currentTime}
        }).toJson(QJsonDocument::Compact));
    handleReply(reply, [this](const QJsonDocument &) {
        emit progressUpdated();
    });
}

QString AudiobookshelfApi::coverUrl(
    const QString &itemId) const {
    if (m_serverUrl.isEmpty() || itemId.isEmpty())
        return {};
    return m_serverUrl + QStringLiteral(
        "/api/items/%1/cover?token=%2").arg(itemId, m_token);
}

QString AudiobookshelfApi::streamUrl(
    const QString &itemId, int trackIndex) const {
    if (m_serverUrl.isEmpty() || itemId.isEmpty())
        return {};
    return m_serverUrl + QStringLiteral(
        "/api/items/%1/audio/%2?token=%3")
        .arg(itemId).arg(trackIndex).arg(m_token);
}
