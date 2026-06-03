// Copyright 2024 <Copyright Owner>

#include "audiobookshelfapi.h"
#include "jsoncache.h"

#include <QSslError>
#include <QUrl>
#include <QUrlQuery>
#include <QTimer>
#include <QSettings>

#include "wallet.h"

AudiobookshelfApi::AudiobookshelfApi(QObject *parent)
    : QObject(parent)
    , m_nam(new QNetworkAccessManager(this))
    , m_cache(new JsonCache(this))
    , m_syncTimer(new QTimer(this))
    , m_syncInterval(60)
{
    QSettings settings;
    m_syncInterval = settings.value(
        QStringLiteral("syncInterval"), 60).toInt();
    if (m_syncInterval < 10) m_syncInterval = 10;
    m_syncTimer->setInterval(m_syncInterval * 1000);
    connect(m_syncTimer, &QTimer::timeout, this, &AudiobookshelfApi::fetchLibraries);
    connect(m_syncTimer, &QTimer::timeout, this, [this]() {
        if (!m_currentLibraryId.isEmpty()) {
            fetchLibraryItems(m_currentLibraryId);
            fetchPlaylists();
            fetchCollections(m_currentLibraryId);
        }
    });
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

QString AudiobookshelfApi::cacheKey(const QString &path) const
{
    QString key = m_serverUrl + path;
    int idx = key.indexOf(QLatin1Char('?'));
    if (idx >= 0)
        key = key.left(idx);
    return key;
}

void AudiobookshelfApi::setCurrentLibraryId(const QString &id)
{
    m_currentLibraryId = id;
}

int AudiobookshelfApi::syncInterval() const
{
    return m_syncInterval;
}

int AudiobookshelfApi::savedSyncInterval() const
{
    QSettings settings;
    return settings.value(
        QStringLiteral("syncInterval"), 60).toInt();
}

void AudiobookshelfApi::setSyncInterval(int seconds)
{
    if (seconds < 10) seconds = 10;
    if (m_syncInterval != seconds) {
        m_syncInterval = seconds;
        m_syncTimer->setInterval(seconds * 1000);
        if (m_syncTimer->isActive())
            m_syncTimer->start();
        emit syncIntervalChanged();
    }
}

void AudiobookshelfApi::saveSyncInterval()
{
    QSettings settings;
    settings.setValue(QStringLiteral("syncInterval"), m_syncInterval);
}

void AudiobookshelfApi::resetSyncInterval()
{
    setSyncInterval(60);
    QSettings settings;
    settings.remove(QStringLiteral("syncInterval"));
}

void AudiobookshelfApi::startAutoSync()
{
    if (!m_syncTimer->isActive())
        m_syncTimer->start();
}

void AudiobookshelfApi::stopAutoSync()
{
    m_syncTimer->stop();
}

bool AudiobookshelfApi::emitCachedLibraries()
{
    QJsonDocument doc = m_cache->load(
        cacheKey(QStringLiteral("/api/libraries")));
    if (doc.isNull()) return false;
    QJsonArray arr = doc.object()[
        QStringLiteral("libraries")].toArray();
    QVariantList out;
    for (const QJsonValue &v : arr)
        out.append(v.toObject().toVariantMap());
    emit librariesFetched(out);
    return true;
}

bool AudiobookshelfApi::emitCachedLibraryItems(
    const QString &libraryId)
{
    QString path = QStringLiteral(
        "/api/libraries/%1/items").arg(libraryId);
    QJsonDocument doc = m_cache->load(cacheKey(path));
    if (doc.isNull()) return false;
    QJsonArray arr = doc.object()[
        QStringLiteral("results")].toArray();
    QVariantList out;
    for (const QJsonValue &v : arr)
        out.append(v.toObject().toVariantMap());
    emit libraryItemsFetched(out);
    return true;
}

bool AudiobookshelfApi::emitCachedPlaylists()
{
    QJsonDocument doc = m_cache->load(
        cacheKey(QStringLiteral("/api/playlists")));
    if (doc.isNull()) return false;
    QJsonArray arr = doc.object().value(
        QStringLiteral("playlists")).toArray();
    QVariantList out;
    for (const QJsonValue &v : arr)
        out.append(v.toObject().toVariantMap());
    emit playlistsFetched(out);
    return true;
}

bool AudiobookshelfApi::emitCachedCollections(
    const QString &libraryId)
{
    QString path = QStringLiteral(
        "/api/libraries/%1/collections").arg(libraryId);
    QJsonDocument doc = m_cache->load(cacheKey(path));
    if (doc.isNull()) return false;
    QJsonObject obj = doc.object();
    QJsonArray arr = obj.value(
        QStringLiteral("results")).toArray();
    if (arr.isEmpty())
        arr = obj.value(
            QStringLiteral("collections")).toArray();
    QVariantList out;
    for (const QJsonValue &v : arr)
        out.append(v.toObject().toVariantMap());
    emit collectionsFetched(out);
    return true;
}

bool AudiobookshelfApi::emitCachedItem(const QString &itemId)
{
    QString path = QStringLiteral(
        "/api/items/%1").arg(itemId);
    QJsonDocument doc = m_cache->load(cacheKey(path));
    if (doc.isNull()) return false;
    emit itemFetched(doc.object().toVariantMap());
    return true;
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
    stopAutoSync();
    m_cache->clear();
}

void AudiobookshelfApi::fetchLibraries() {
    QNetworkReply *reply = m_nam->get(
        makeRequest(QStringLiteral("/api/libraries")));
    handleReply(reply, [this](const QJsonDocument &doc) {
        m_cache->save(cacheKey(QStringLiteral("/api/libraries")), doc);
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
    handleReply(reply, [this, libraryId](const QJsonDocument &doc) {
        QString cachePath = QStringLiteral(
            "/api/libraries/%1/items").arg(libraryId);
        m_cache->save(cacheKey(cachePath), doc);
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
    handleReply(reply, [this, itemId](const QJsonDocument &doc) {
        QString cachePath = QStringLiteral(
            "/api/items/%1").arg(itemId);
        m_cache->save(cacheKey(cachePath), doc);
        emit itemFetched(doc.object().toVariantMap());
    });
}

void AudiobookshelfApi::fetchPlaylists() {
    QNetworkReply *reply = m_nam->get(
        makeRequest(QStringLiteral("/api/playlists")));
    handleReply(reply, [this](const QJsonDocument &doc) {
        m_cache->save(cacheKey(QStringLiteral("/api/playlists")), doc);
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
    handleReply(reply, [this, libraryId](const QJsonDocument &doc) {
        QString cachePath = QStringLiteral(
            "/api/libraries/%1/collections").arg(libraryId);
        m_cache->save(cacheKey(cachePath), doc);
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
