// Copyright 2026 Markov Dmitry Mikhailovich

#include "audiobookshelfapi.h"

#include <QMetaType>
#include <QSettings>
#include <QSslError>
#include <QTimer>
#include <QUrl>
#include <QUrlQuery>
#include <QVariantList>
#include <QVariantMap>

#include "jsoncache.h"
#include "mediacache.h"
#include "wallet.h"

static QVariantMap stripNullValues(const QVariantMap &in) {
    QVariantMap out;
    for (auto it = in.begin(); it != in.end(); ++it) {
        if (it.value().isNull())
            continue;
        if (it.value().typeId() == QMetaType::QVariantMap) {
            out.insert(it.key(), stripNullValues(it.value().toMap()));
        } else if (it.value().typeId() == QMetaType::QVariantList) {
            QVariantList cleaned;
            for (const QVariant &v : it.value().toList()) {
                if (v.isNull())
                    continue;
                if (v.typeId() == QMetaType::QVariantMap) {
                    cleaned.append(stripNullValues(v.toMap()));
                } else {
                    cleaned.append(v);
                }
            }
            if (!cleaned.isEmpty())
                out.insert(it.key(), cleaned);
        } else {
            out.insert(it.key(), it.value());
        }
    }
    return out;
}

AudiobookshelfApi::AudiobookshelfApi(QObject *parent)
    : QObject(parent)
    , m_nam(new QNetworkAccessManager(this))
    , m_cache(new JsonCache(this))
    , m_mediaCache(new MediaCache(this))
    , m_syncTimer(new QTimer(this))
    , m_syncInterval(60)
    , m_progressInterval(30)
    , m_playerLocked(false) {
    QSettings settings;
    m_syncInterval = settings.value(
        QStringLiteral("syncInterval"), 60).toInt();
    if (m_syncInterval < 10) m_syncInterval = 10;
    m_progressInterval = settings.value(
        QStringLiteral("progressInterval"), 30).toInt();
    if (m_progressInterval < 5) m_progressInterval = 5;
    m_playerLocked = settings.value(
        QStringLiteral("playerLocked"), false).toBool();
    m_syncTimer->setInterval(m_syncInterval * 1000);
    connect(m_syncTimer, &QTimer::timeout,
        this, &AudiobookshelfApi::fetchLibraries);
    connect(m_syncTimer, &QTimer::timeout, this, [this]() {
        if (!m_currentLibraryId.isEmpty()) {
            fetchLibraryItems(m_currentLibraryId);
            fetchPlaylists();
            fetchCollections(m_currentLibraryId);
        }
    });
    connect(m_syncTimer, &QTimer::timeout,
        this, &AudiobookshelfApi::refreshUserProgress);

    m_mediaCache->setNetworkAccessManager(m_nam);

    connect(m_mediaCache, &MediaCache::trackCached, this,
        [this](const QString &itemId, int trackIndex) {
            emit mediaCacheTrackCached(itemId, trackIndex);
        });
    connect(m_mediaCache, &MediaCache::itemCached, this,
        [this](const QString &itemId) {
            emit mediaCacheItemCached(itemId);
        });
    connect(m_mediaCache, &MediaCache::itemCacheProgress, this,
        [this](const QString &itemId, double progress) {
            emit mediaCacheItemProgress(itemId, progress);
        });
    connect(m_mediaCache, &MediaCache::totalSizeChanged, this,
        [this]() {
            emit mediaCacheSizeChanged();
        });
    connect(m_mediaCache, &MediaCache::cacheCleared, this,
        [this]() {
            emit mediaCacheCleared();
        });
    connect(m_mediaCache, &MediaCache::downloadError, this,
        [this](const QString &itemId,
               int trackIndex,
               const QString &error) {
            emit mediaCacheDownloadError(
                itemId, trackIndex, error);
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
                QJsonDocument doc =
                    QJsonDocument::fromJson(body);
                if (doc.isObject()) {
                    QJsonObject obj = doc.object();
                    QString err = obj.value(
                        QStringLiteral("error")).toString();
                    if (err.isEmpty())
                        err = obj.value(
                            QStringLiteral("message"))
                            .toString();
                    if (!err.isEmpty())
                        msg = err;
                } else if (
                    !body.trimmed().isEmpty()) {
                    msg = QString::fromUtf8(
                        body.left(200).trimmed());
                }
            }
            if (httpStatus > 0)
                msg = QStringLiteral(
                    "[HTTP %1] %2\n\nURL: %3")
                    .arg(httpStatus)
                    .arg(msg)
                    .arg(requestedUrl);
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

QString AudiobookshelfApi::cacheKey(const QString &path) const {
    QString key = m_serverUrl + path;
    int idx = key.indexOf(QLatin1Char('?'));
    if (idx >= 0)
        key = key.left(idx);
    return key;
}

void AudiobookshelfApi::setCurrentLibraryId(
    const QString &id) {
    m_currentLibraryId = id;
}

int AudiobookshelfApi::syncInterval() const {
    return m_syncInterval;
}

int AudiobookshelfApi::savedSyncInterval() const {
    QSettings settings;
    return settings.value(
        QStringLiteral("syncInterval"), 60).toInt();
}

void AudiobookshelfApi::setSyncInterval(int seconds) {
    if (seconds < 10) seconds = 10;
    if (m_syncInterval != seconds) {
        m_syncInterval = seconds;
        m_syncTimer->setInterval(seconds * 1000);
        if (m_syncTimer->isActive())
            m_syncTimer->start();
        emit syncIntervalChanged();
    }
}

void AudiobookshelfApi::saveSyncInterval() {
    QSettings settings;
    settings.setValue(
        QStringLiteral("syncInterval"), m_syncInterval);
}

void AudiobookshelfApi::resetSyncInterval() {
    setSyncInterval(60);
    QSettings settings;
    settings.remove(QStringLiteral("syncInterval"));
}

int AudiobookshelfApi::progressInterval() const {
    return m_progressInterval;
}

int AudiobookshelfApi::savedProgressInterval() const {
    QSettings settings;
    return settings.value(
        QStringLiteral("progressInterval"), 30).toInt();
}

void AudiobookshelfApi::setProgressInterval(int seconds) {
    if (seconds < 5) seconds = 5;
    if (m_progressInterval != seconds) {
        m_progressInterval = seconds;
        emit progressIntervalChanged();
    }
}

void AudiobookshelfApi::saveProgressInterval() {
    QSettings settings;
    settings.setValue(
        QStringLiteral("progressInterval"), m_progressInterval);
}

void AudiobookshelfApi::resetProgressInterval() {
    setProgressInterval(30);
    QSettings settings;
    settings.remove(QStringLiteral("progressInterval"));
}

void AudiobookshelfApi::startAutoSync() {
    if (!m_syncTimer->isActive())
        m_syncTimer->start();
}

void AudiobookshelfApi::stopAutoSync() {
    m_syncTimer->stop();
}

bool AudiobookshelfApi::emitCachedLibraries() {
    QJsonDocument doc = m_cache->load(
        cacheKey(QStringLiteral("/api/libraries")));
    if (doc.isNull()) return false;
    QJsonArray arr = doc.object()[
        QStringLiteral("libraries")].toArray();
    QVariantList out;
    for (const QJsonValue &v : arr)
        out.append(stripNullValues(
            v.toObject().toVariantMap()));
    emit librariesFetched(out);
    return true;
}

bool AudiobookshelfApi::emitCachedLibraryItems(
    const QString &libraryId) {
    QString path = QStringLiteral(
        "/api/libraries/%1/items").arg(libraryId);
    QJsonDocument doc = m_cache->load(cacheKey(path));
    if (doc.isNull()) return false;
    QJsonArray arr = doc.object()[
        QStringLiteral("results")].toArray();
    QVariantList out;
    for (const QJsonValue &v : arr)
        out.append(stripNullValues(
            v.toObject().toVariantMap()));
    emit libraryItemsFetched(out);
    return true;
}

bool AudiobookshelfApi::emitCachedPlaylists() {
    QJsonDocument doc = m_cache->load(
        cacheKey(QStringLiteral("/api/playlists")));
    if (doc.isNull()) return false;
    QJsonArray arr = doc.object().value(
        QStringLiteral("playlists")).toArray();
    QVariantList out;
    for (const QJsonValue &v : arr)
        out.append(stripNullValues(
            v.toObject().toVariantMap()));
    emit playlistsFetched(out);
    return true;
}

bool AudiobookshelfApi::emitCachedCollections(
    const QString &libraryId) {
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
        out.append(stripNullValues(
            v.toObject().toVariantMap()));
    emit collectionsFetched(out);
    return true;
}

bool AudiobookshelfApi::emitCachedItem(
    const QString &itemId) {
    QString path = QStringLiteral(
        "/api/items/%1").arg(itemId);
    QJsonDocument doc = m_cache->load(cacheKey(path));
    if (doc.isNull()) return false;
    emit itemFetched(stripNullValues(
        doc.object().toVariantMap()));
    return true;
}

void AudiobookshelfApi::login(
    const QString &serverUrl,
    const QString &username,
    const QString &password) {
    setServerUrl(serverUrl);

    QUrl url(m_serverUrl + QStringLiteral("/login"));
    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::ContentTypeHeader,
                  QStringLiteral("application/json"));
    req.setRawHeader("Accept", "application/json");
    req.setAttribute(
        QNetworkRequest::RedirectPolicyAttribute,
        QNetworkRequest::NoLessSafeRedirectPolicy);

    QJsonObject body;
    body[QStringLiteral("username")] = username;
    body[QStringLiteral("password")] = password;

    QNetworkReply *reply = m_nam->post(
        req, QJsonDocument(body).toJson(
            QJsonDocument::Compact));
    connect(reply, &QNetworkReply::sslErrors, this,
            [reply](const QList<QSslError> &) {
                reply->ignoreSslErrors();
            });

    handleReply(reply,
        [this, username](const QJsonDocument &doc) {
            QJsonObject obj = doc.object();
            QJsonObject user = obj[
                QStringLiteral("user")].toObject();
            m_token = user[
                QStringLiteral("token")].toString();
            m_username = user[
                QStringLiteral("username")].toString();
            if (m_username.isEmpty())
                m_username = username;
            QJsonArray progressArr = user[
                QStringLiteral("mediaProgress")].toArray();
            m_userProgress.clear();
            for (const QJsonValue &v : progressArr)
                m_userProgress.append(stripNullValues(
                    v.toObject().toVariantMap()));
            emit userProgressData(m_userProgress);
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
        [this](const QJsonDocument &doc) {
            QJsonObject obj = doc.object();
            QJsonArray progressArr = obj[
                QStringLiteral("mediaProgress")].toArray();
            m_userProgress.clear();
            for (const QJsonValue &v : progressArr)
                m_userProgress.append(stripNullValues(
                    v.toObject().toVariantMap()));
            emit userProgressData(m_userProgress);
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
    m_trackInos.clear();
    m_mediaCache->setToken(QString());
    m_mediaCache->clearCache();
    emit usernameChanged();
    emit loggedInChanged();
    stopAutoSync();
    m_cache->clear();
}

void AudiobookshelfApi::refreshUserProgress() {
    if (!isLoggedIn())
        return;
    QNetworkReply *reply = m_nam->get(
        makeRequest(QStringLiteral("/api/me")));
    handleReply(reply,
        [this](const QJsonDocument &doc) {
            QJsonObject obj = doc.object();
            QJsonArray progressArr = obj[
                QStringLiteral("mediaProgress")].toArray();
            m_userProgress.clear();
            for (const QJsonValue &v : progressArr)
                m_userProgress.append(stripNullValues(
                    v.toObject().toVariantMap()));
            emit userProgressData(m_userProgress);
        },
        [](const QString &) {});
}

void AudiobookshelfApi::fetchLibraries() {
    QNetworkReply *reply = m_nam->get(
        makeRequest(QStringLiteral("/api/libraries")));
    handleReply(reply, [this](const QJsonDocument &doc) {
        m_cache->save(
            cacheKey(QStringLiteral("/api/libraries")),
            doc);
        QJsonArray arr = doc.object()[
            QStringLiteral("libraries")].toArray();
        QVariantList out;
        for (const QJsonValue &v : arr)
            out.append(stripNullValues(
                v.toObject().toVariantMap()));
        emit librariesFetched(out);
    });
}

void AudiobookshelfApi::fetchLibraryItems(
    const QString &libraryId) {
    QString path = QStringLiteral(
        "/api/libraries/%1/items?expanded=1&include=progress")
        .arg(libraryId);
    QNetworkReply *reply = m_nam->get(makeRequest(path));
    handleReply(reply,
        [this, libraryId](const QJsonDocument &doc) {
        QString cachePath = QStringLiteral(
            "/api/libraries/%1/items").arg(libraryId);
        m_cache->save(cacheKey(cachePath), doc);
        QJsonArray arr = doc.object()[
            QStringLiteral("results")].toArray();
        QVariantList out;
        for (const QJsonValue &v : arr)
            out.append(stripNullValues(
                v.toObject().toVariantMap()));
        emit libraryItemsFetched(out);
    });
}

void AudiobookshelfApi::fetchItem(
    const QString &itemId, const QString &libraryId) {
    QString path = QStringLiteral(
        "/api/items/%1?expanded=1&include=progress").arg(itemId);
    QNetworkReply *reply = m_nam->get(makeRequest(path));
    handleReply(reply,
        [this, itemId](const QJsonDocument &doc) {
        QString cachePath = QStringLiteral(
            "/api/items/%1").arg(itemId);
        m_cache->save(cacheKey(cachePath), doc);

        QJsonObject root = doc.object();
        QJsonObject media = root.value(
            QStringLiteral("media")).toObject();
        QJsonArray audioFiles = media.value(
            QStringLiteral("audioFiles")).toArray();
        QStringList inos;
        for (const QJsonValue &v : audioFiles) {
            inos.append(v.toObject().value(
                QStringLiteral("ino")).toString());
        }
        if (!inos.isEmpty())
            m_trackInos[itemId] = inos;

        emit itemFetched(stripNullValues(
            root.toVariantMap()));
    });
}

void AudiobookshelfApi::fetchPlaylists() {
    QNetworkReply *reply = m_nam->get(
        makeRequest(QStringLiteral("/api/playlists")));
    handleReply(reply, [this](const QJsonDocument &doc) {
        m_cache->save(
            cacheKey(QStringLiteral("/api/playlists")),
            doc);
        QJsonArray arr = doc.object().value(
            QStringLiteral("playlists")).toArray();
        QVariantList out;
        for (const QJsonValue &v : arr)
            out.append(stripNullValues(
                v.toObject().toVariantMap()));
        emit playlistsFetched(out);
    });
}

void AudiobookshelfApi::fetchCollections(
    const QString &libraryId) {
    QString path = QStringLiteral(
        "/api/libraries/%1/collections"
        "?minified=0&expanded=1")
        .arg(libraryId);
    QNetworkReply *reply = m_nam->get(makeRequest(path));
    handleReply(reply,
        [this, libraryId](const QJsonDocument &doc) {
        QString cachePath = QStringLiteral(
            "/api/libraries/%1/collections")
            .arg(libraryId);
        m_cache->save(cacheKey(cachePath), doc);
        QJsonObject obj = doc.object();
        QJsonArray arr = obj.value(
            QStringLiteral("results")).toArray();
        if (arr.isEmpty())
            arr = obj.value(
                QStringLiteral("collections"))
                .toArray();
        QVariantList out;
        for (const QJsonValue &v : arr)
            out.append(stripNullValues(
                v.toObject().toVariantMap()));
        emit collectionsFetched(out);
    });
}

void AudiobookshelfApi::updateProgress(
    const QString &libraryItemId,
    double currentTime,
    double duration) {
    bool isFinished =
        (duration > 0 && currentTime >= duration - 5);

    QString path = QStringLiteral(
        "/api/me/progress/%1").arg(libraryItemId);
    QNetworkReply *reply = m_nam->sendCustomRequest(
        makeRequest(path),
        "PATCH",
        QJsonDocument(QJsonObject{
            {QStringLiteral("duration"), duration},
            {QStringLiteral("currentTime"), currentTime},
            {QStringLiteral("isFinished"), isFinished}
        }).toJson(QJsonDocument::Compact));
    handleReply(reply, [this](const QJsonDocument &) {
        emit progressUpdated();
    });
}

QString AudiobookshelfApi::playbackUrl(
    const QString &itemId, int trackIndex) const {
    if (isTrackCached(itemId, trackIndex)) {
        QString local = localTrackUrl(itemId, trackIndex);
        if (!local.isEmpty())
            return local;
    }
    return streamUrl(itemId, trackIndex);
}

QVariantList AudiobookshelfApi::userProgress() const {
    return m_userProgress;
}

int AudiobookshelfApi::mediaCacheSize() const {
    return m_mediaCache->totalSize();
}

void AudiobookshelfApi::cacheItem(
    const QString &itemId, int trackCount) {
    m_mediaCache->setServerUrl(m_serverUrl);
    m_mediaCache->setToken(m_token);
    QStringList inos = m_trackInos.value(itemId);
    m_mediaCache->cacheItem(itemId, trackCount, inos);
}

bool AudiobookshelfApi::isTrackCached(
    const QString &itemId, int trackIndex) const {
    return m_mediaCache->isTrackCached(
        itemId, trackIndex);
}

QString AudiobookshelfApi::localTrackUrl(
    const QString &itemId, int trackIndex) const {
    return m_mediaCache->localUrl(itemId, trackIndex);
}

double AudiobookshelfApi::itemCacheProgress(
    const QString &itemId) const {
    return m_mediaCache->itemProgress(itemId);
}

QStringList AudiobookshelfApi::cachedMediaItems() const {
    return m_mediaCache->cachedItems();
}

void AudiobookshelfApi::removeCachedItem(
    const QString &itemId) {
    m_mediaCache->removeItem(itemId);
}

void AudiobookshelfApi::clearMediaCache() {
    m_mediaCache->clearCache();
}

void AudiobookshelfApi::clearFinishedMediaCache() {
    QStringList cached = m_mediaCache->cachedItems();
    for (const QString &itemId : cached) {
        for (const QVariant &p : m_userProgress) {
            QVariantMap pm = p.toMap();
            if (pm.value(QStringLiteral("libraryItemId")).toString() == itemId
                && pm.value(QStringLiteral("isFinished")).toBool()) {
                m_mediaCache->removeItem(itemId);
                break;
            }
        }
    }
}

void AudiobookshelfApi::cancelItemDownload(
    const QString &itemId) {
    m_mediaCache->cancelDownload(itemId);
}

bool AudiobookshelfApi::playerLocked() const {
    return m_playerLocked;
}

void AudiobookshelfApi::setPlayerLocked(bool locked) {
    if (m_playerLocked != locked) {
        m_playerLocked = locked;
        emit playerLockedChanged();
    }
}

bool AudiobookshelfApi::savedPlayerLocked() const {
    QSettings settings;
    return settings.value(
        QStringLiteral("playerLocked"), false).toBool();
}

void AudiobookshelfApi::savePlayerLocked() {
    QSettings settings;
    settings.setValue(
        QStringLiteral("playerLocked"), m_playerLocked);
}

void AudiobookshelfApi::resetPlayerLocked() {
    setPlayerLocked(false);
    QSettings settings;
    settings.remove(QStringLiteral("playerLocked"));
}

void AudiobookshelfApi::setPlayerEngine(QObject *engine) {
    if (m_playerEngine != engine) {
        m_playerEngine = engine;
        emit playerEngineChanged();
    }
}

QObject* AudiobookshelfApi::playerEngine() const {
    return m_playerEngine;
}

QString AudiobookshelfApi::coverUrl(
    const QString &itemId) const {
    if (m_serverUrl.isEmpty() || itemId.isEmpty())
        return {};
    return m_serverUrl + QStringLiteral(
        "/api/items/%1/cover?token=%2")
        .arg(itemId, m_token);
}

QString AudiobookshelfApi::streamUrl(
    const QString &itemId, int trackIndex) const {
    if (m_serverUrl.isEmpty() || itemId.isEmpty())
        return {};
    QStringList inos = m_trackInos.value(itemId);
    if (trackIndex < 0 || trackIndex >= inos.size())
        return {};
    return m_serverUrl + QStringLiteral(
        "/api/items/%1/file/%2?token=%3")
        .arg(itemId, inos.at(trackIndex), m_token);
}

QStringList AudiobookshelfApi::trackInos(
    const QString &itemId) const {
    return m_trackInos.value(itemId);
}
