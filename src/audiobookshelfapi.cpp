// Copyright 2026 Markov Dmitry Mikhailovich

#include "about.h"
#include "audiobookshelfapi.h"
#include "bookserver.h"

#include <memory>

#include <QtMath>

#include <QDateTime>
#include <QFile>
#include <QHostInfo>
#include <QJsonObject>
#include <QNetworkDiskCache>
#include <QNetworkInterface>
#include <QSysInfo>
#include <QUuid>
#include <QSettings>
#include <QStandardPaths>
#include <QSslError>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>

#include "jsoncache.h"
#include "mediacache.h"
#include "wallet.h"

AudiobookshelfApi::AudiobookshelfApi(QObject *parent)
    : QObject(parent)
    , m_nam(new QNetworkAccessManager(this))
    , m_cache(new JsonCache(this))
    , m_mediaCache(new MediaCache(this))
    , m_syncTimer(new QTimer(this))
    , m_wallet(new Wallet(this))
    , m_syncInterval(60)
    , m_progressInterval(30)
    , m_playerLocked(false) {
    auto *diskCache = new QNetworkDiskCache(this);
    diskCache->setCacheDirectory(
        QStandardPaths::writableLocation(
            QStandardPaths::CacheLocation) + QStringLiteral("/http"));
    m_nam->setCache(diskCache);
    QSettings settings;
    m_syncInterval = settings.value(
        QStringLiteral("syncInterval"), 60).toInt();
    if (m_syncInterval < 10) m_syncInterval = 10;
    m_progressInterval = settings.value(
        QStringLiteral("progressInterval"), 30).toInt();
    if (m_progressInterval < 5) m_progressInterval = 5;
    m_playerLocked = settings.value(
        QStringLiteral("playerLocked"), false).toBool();
    m_webPath = settings.value(
        QStringLiteral("webPath"), QString()).toString();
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

void AudiobookshelfApi::setServerUrl(const QString &url) {
    QString clean = url;
    while (clean.endsWith(QLatin1Char('/')))
        clean.chop(1);
    if (m_serverUrl != clean) {
        m_serverUrl = clean;
        emit serverUrlChanged();
    }
}

void AudiobookshelfApi::setWebPath(const QString &path) {
    QString clean = path;
    if (!clean.isEmpty() && !clean.startsWith(QLatin1Char('/')))
        clean.prepend(QLatin1Char('/'));
    if (m_webPath != clean) {
        m_webPath = clean;
        emit webPathChanged();
    }
}

void AudiobookshelfApi::setToken(const QString &token) {
    if (m_token != token) {
        m_token = token;
        emit loggedInChanged();
    }
}

void AudiobookshelfApi::setRefreshToken(const QString &token) {
    m_refreshToken = token;
}

QNetworkRequest AudiobookshelfApi::makeRequest(
    const QString &path) const {
    QUrl url(m_serverUrl + path);
    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::ContentTypeHeader,
                  QStringLiteral("application/json"));
    req.setRawHeader("User-Agent",
                     ("Absigami/" + aboutVersion()).toUtf8());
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

QString AudiobookshelfApi::deviceId() const {
    QSettings settings;
    const QString key = QStringLiteral("deviceId");
    QString id = settings.value(key).toString();
    if (id.isEmpty()) {
        id = QUuid::createUuid().toString(QUuid::WithoutBraces);
        settings.setValue(key, id);
    }
    return id;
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

QVariantList AudiobookshelfApi::jsonArrayToVariantList(
    const QJsonArray &arr) const {
    QVariantList out;
    for (const QJsonValue &v : arr)
        out.append(v.toObject().toVariantMap());
    return out;
}

void AudiobookshelfApi::setUserProgress(
    const QJsonArray &arr) {
    m_userProgress.clear();
    for (const QJsonValue &v : arr) {
        QJsonObject obj = v.toObject();
        bool hasCurrentPage = obj.contains(
            QStringLiteral("currentPage"))
            && !obj.value(QStringLiteral("currentPage")).isNull();
        if (!hasCurrentPage) {
            if (obj.contains(
                    QStringLiteral("ebookProgress"))) {
                double ep = obj.value(
                    QStringLiteral("ebookProgress")).toDouble();
                if (ep > 0) {
                    int page = 0;
                    QString loc = obj.value(
                        QStringLiteral("ebookLocation")).toString();
                    if (!loc.isEmpty()) {
                        bool ok = false;
                        page = loc.toInt(&ok);
                    }
                    if (page <= 0)
                        page = qMax(1, qRound(ep * 100));
                    obj[QStringLiteral("currentPage")] = page;
                    obj[QStringLiteral("totalPages")] = 100;
                }
            } else if (obj.contains(
                           QStringLiteral("progress"))) {
                double pct = obj.value(
                    QStringLiteral("progress")).toDouble();
                if (pct > 0) {
                    int page = qMax(1, qRound(pct * 100));
                    obj[QStringLiteral("currentPage")] = page;
                    obj[QStringLiteral("totalPages")] = 100;
                }
            }
        }
        m_userProgress.append(obj.toVariantMap());
    }
    emit userProgressData(m_userProgress);
}

bool AudiobookshelfApi::emitCachedLibraries() {
    QJsonDocument doc = m_cache->load(
        cacheKey(QStringLiteral("/api/libraries")));
    if (doc.isNull()) return false;
    QJsonArray arr = doc.object()[
        QStringLiteral("libraries")].toArray();
    emit librariesFetched(jsonArrayToVariantList(arr));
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
    m_currentLibraryItems = jsonArrayToVariantList(arr);
    emit libraryItemsFetched(m_currentLibraryItems);
    return true;
}

bool AudiobookshelfApi::emitCachedPlaylists() {
    QJsonDocument doc = m_cache->load(
        cacheKey(QStringLiteral("/api/playlists")));
    if (doc.isNull()) return false;
    QJsonArray arr = doc.object().value(
        QStringLiteral("playlists")).toArray();
    emit playlistsFetched(jsonArrayToVariantList(arr));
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
    emit collectionsFetched(jsonArrayToVariantList(arr));
    return true;
}

bool AudiobookshelfApi::emitCachedItem(
    const QString &itemId) {
    QString path = QStringLiteral(
        "/api/items/%1").arg(itemId);
    QJsonDocument doc = m_cache->load(cacheKey(path));
    if (doc.isNull()) return false;
    emit itemFetched(doc.object().toVariantMap());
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
    req.setRawHeader("x-return-tokens", "true");
    req.setAttribute(
        QNetworkRequest::RedirectPolicyAttribute,
        QNetworkRequest::NoLessSafeRedirectPolicy);

    QJsonObject body;
    body[QStringLiteral("username")] = username;
    body[QStringLiteral("password")] = password;

    QNetworkReply *reply = m_nam->post(
        req, QJsonDocument(body).toJson(
            QJsonDocument::Compact));

    handleReply(reply,
        [this, username](const QJsonDocument &doc) {
            QJsonObject obj = doc.object();
            QJsonObject user = obj[
                QStringLiteral("user")].toObject();
            m_token = user[
                QStringLiteral("accessToken")].toString();
            if (m_token.isEmpty())
                m_token = user[
                    QStringLiteral("token")].toString();
            m_refreshToken = user[
                QStringLiteral("refreshToken")].toString();
            m_username = user[
                QStringLiteral("username")].toString();
            if (m_username.isEmpty())
                m_username = username;
            setUserProgress(user[
                QStringLiteral("mediaProgress")].toArray());
            emit loggedInChanged();
            emit loginSuccess(m_token);
        },
        [this](const QString &msg) {
            emit loginError(msg);
        });
}

void AudiobookshelfApi::pingServer() {
    QUrl url(m_serverUrl + QStringLiteral("/ping"));
    QNetworkRequest req(url);
    req.setAttribute(
        QNetworkRequest::RedirectPolicyAttribute,
        QNetworkRequest::NoLessSafeRedirectPolicy);

    QNetworkReply *reply = m_nam->get(req);
    handleReply(reply,
        [this](const QJsonDocument &doc) {
            QJsonObject obj = doc.object();
            if (obj.value(QStringLiteral("success")).toBool())
                emit pingSuccess();
            else
                emit pingError(QStringLiteral(
                    "Ping returned unsuccessful"));
        },
        [this](const QString &msg) {
            emit pingError(msg);
        });
}

void AudiobookshelfApi::fetchServerStatus(
    const QString &serverUrl) {
    setServerUrl(serverUrl);

    QUrl url(m_serverUrl + QStringLiteral("/status"));
    QNetworkRequest req(url);
    req.setRawHeader("Accept", "application/json");

    QNetworkReply *reply = m_nam->get(req);
    handleReply(reply,
        [this](const QJsonDocument &doc) {
            QJsonObject obj = doc.object();
            if (!obj.contains(
                    QStringLiteral("isInit"))
                || !obj.contains(
                    QStringLiteral("language"))) {
                emit serverStatusError(QStringLiteral(
                    "This does not seem to be an "
                    "Audiobookshelf server"));
                return;
            }
            QJsonObject statusData;
            statusData[
                QStringLiteral("isInit")] = obj.value(
                    QStringLiteral("isInit"));
            statusData[
                QStringLiteral("language")] = obj.value(
                    QStringLiteral("language"));
            statusData[
                QStringLiteral("serverVersion")]
                = obj.value(
                    QStringLiteral("serverVersion"));
            statusData[
                QStringLiteral("authMethods")]
                = obj.value(
                    QStringLiteral("authMethods"));

            QJsonArray authMethods = obj.value(
                QStringLiteral("authMethods")).toArray();
            bool hasOidc = false;
            for (const QJsonValue &v : authMethods) {
                if (v.toString() == QStringLiteral("openid")) {
                    hasOidc = true;
                    break;
                }
            }
            if (m_oidcAvailable != hasOidc) {
                m_oidcAvailable = hasOidc;
                emit oidcAvailableChanged();
            }

            emit serverStatusFetched(
                statusData.toVariantMap());
        },
        [this](const QString &msg) {
            emit serverStatusError(msg);
        });
}

void AudiobookshelfApi::refreshToken() {
    if (m_refreshToken.isEmpty() || m_serverUrl.isEmpty()) {
        m_token.clear();
        emit loggedInChanged();
        emit authorizeError(QStringLiteral(
            "No refresh token available"));
        return;
    }

    QUrl url(m_serverUrl + QStringLiteral("/auth/refresh"));
    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::ContentTypeHeader,
                  QStringLiteral("application/json"));
    req.setRawHeader("x-refresh-token",
                     m_refreshToken.toUtf8());

    QNetworkReply *reply = m_nam->post(
        req, QByteArray("{}"));
    handleReply(reply,
        [this](const QJsonDocument &doc) {
            QJsonObject obj = doc.object();
            QJsonObject user = obj[
                QStringLiteral("user")].toObject();
            m_token = user[
                QStringLiteral("accessToken")].toString();
            m_refreshToken = user[
                QStringLiteral("refreshToken")].toString();
            if (!m_token.isEmpty()) {
                m_wallet->save(
                    m_serverUrl, m_username,
                    m_token, m_refreshToken);
                emit loggedInChanged();
                emit tokenRefreshed();
            }
        },
        [this](const QString &msg) {
            m_token.clear();
            m_refreshToken.clear();
            emit loggedInChanged();
            emit authorizeError(msg);
        });
}

void AudiobookshelfApi::authorize() {
    QNetworkReply *reply = m_nam->get(
        makeRequest(QStringLiteral("/api/me")));
    handleReply(reply,
        [this](const QJsonDocument &doc) {
            QJsonObject obj = doc.object();
            m_username = obj[QStringLiteral("username")]
                .toString();
            setUserProgress(obj[
                QStringLiteral("mediaProgress")].toArray());
            emit loggedInChanged();
            emit authorizeSuccess();
        },
        [this](const QString &msg) {
            m_token.clear();
            emit loggedInChanged();
            emit authorizeError(msg);
        });
}

void AudiobookshelfApi::persistCredentials() {
    m_wallet->save(
        m_serverUrl, m_username, m_token, m_refreshToken);
}

void AudiobookshelfApi::restoreCredentials() {
    auto conn = std::make_shared<QMetaObject::Connection>();
    *conn = connect(m_wallet, &Wallet::credentialsLoaded, this,
        [this, conn](const Credentials &c) {
            disconnect(*conn);
            if (!c.valid)
                return;
            setServerUrl(c.serverUrl);
            m_username = c.username;
            m_token = c.token;
            m_refreshToken = c.refreshToken;
            emit loggedInChanged();
            emit credentialsRestored();
        });
    m_wallet->load();
}

void AudiobookshelfApi::clearPersistedCredentials() {
    m_wallet->clear();
}

void AudiobookshelfApi::startOidcLogin() {
    if (m_serverUrl.isEmpty()) {
        emit loginError(QStringLiteral(
            "Server URL is not set"));
        return;
    }
}

void AudiobookshelfApi::completeOidcLogin(
    const QString &accessToken,
    const QString &refreshToken) {
    if (accessToken.isEmpty()) {
        emit loginError(QStringLiteral(
            "OIDC login failed: empty access token"));
        return;
    }
    m_token = accessToken;
    if (!refreshToken.isEmpty())
        m_refreshToken = refreshToken;
    m_username.clear();
    emit loggedInChanged();

    QNetworkReply *reply = m_nam->get(
        makeRequest(QStringLiteral("/api/me")));
    handleReply(reply,
        [this](const QJsonDocument &doc) {
            QJsonObject obj = doc.object();
            m_username = obj[QStringLiteral("username")]
                .toString();
            setUserProgress(obj[
                QStringLiteral("mediaProgress")].toArray());
            emit loggedInChanged();
            emit loginSuccess(m_token);
        },
        [this](const QString &) {
            emit loginSuccess(m_token);
        });
}

void AudiobookshelfApi::logout() {
    if (!m_refreshToken.isEmpty() && !m_serverUrl.isEmpty()) {
        QUrl url(m_serverUrl + QStringLiteral("/logout"));
        QNetworkRequest req(url);
        req.setHeader(
            QNetworkRequest::ContentTypeHeader,
            QStringLiteral("application/json"));
        req.setRawHeader(
            "x-refresh-token",
            m_refreshToken.toUtf8());
        QNetworkReply *reply = m_nam->post(
            req, QByteArray("{}"));
        connect(reply, &QNetworkReply::finished, reply,
            &QNetworkReply::deleteLater);
    }
    m_token.clear();
    m_refreshToken.clear();
    m_username.clear();
    m_trackInos.clear();
    m_mediaCache->setToken(QString());
    m_mediaCache->clearCache();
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
            setUserProgress(obj[
                QStringLiteral("mediaProgress")].toArray());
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
        emit librariesFetched(jsonArrayToVariantList(arr));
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
        m_currentLibraryItems = jsonArrayToVariantList(arr);
        emit libraryItemsFetched(m_currentLibraryItems);
    });
}

void AudiobookshelfApi::fetchItem(
    const QString &itemId) {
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
        QStringList audioInos;
        for (const QJsonValue &v : audioFiles) {
            audioInos.append(v.toObject().value(
                QStringLiteral("ino")).toString());
        }
        if (!audioInos.isEmpty())
            m_trackInos[itemId] = audioInos;

        QStringList ebookInos;
        QJsonArray ebookFilesArr = media.value(
            QStringLiteral("ebookFiles")).toArray();
        if (ebookFilesArr.isEmpty()) {
            QJsonObject ebookFileObj = media.value(
                QStringLiteral("ebookFile")).toObject();
            if (!ebookFileObj.isEmpty()) {
                QString ino = ebookFileObj.value(
                    QStringLiteral("ino")).toString();
                if (!ino.isEmpty())
                    ebookInos.append(ino);
            }
        } else {
            for (const QJsonValue &v : ebookFilesArr) {
                ebookInos.append(v.toObject().value(
                    QStringLiteral("ino")).toString());
            }
        }
        if (!ebookInos.isEmpty())
            m_ebookInos[itemId] = ebookInos;

        emit itemFetched(root.toVariantMap());
    });
}

void AudiobookshelfApi::fetchPersonalized(
    const QString &libraryId) {
    QString path = QStringLiteral(
        "/api/libraries/%1/personalized?minified=1"
        "&include=rssfeed,numEpisodesIncomplete")
        .arg(libraryId);
    QNetworkReply *reply = m_nam->get(makeRequest(path));
    handleReply(reply,
        [this](const QJsonDocument &doc) {
        QJsonArray arr = doc.array();
        emit personalizedFetched(
            jsonArrayToVariantList(arr));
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
        emit playlistsFetched(jsonArrayToVariantList(arr));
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
        emit collectionsFetched(jsonArrayToVariantList(arr));
    });
}

void AudiobookshelfApi::updateProgress(
    const QString &libraryItemId,
    double currentTime,
    double duration,
    double finished,
    int currentPage,
    int totalPages) {

    QJsonObject body;

    if (currentPage >= 0) {
        double ebookProgress = totalPages > 0
            ? static_cast<double>(currentPage)
                / static_cast<double>(totalPages)
            : 0.0;
        body[QStringLiteral("progress")] = ebookProgress;
        body[QStringLiteral("ebookLocation")] =
            QString::number(currentPage);
        body[QStringLiteral("ebookProgress")] = ebookProgress;
    } else {
        body[QStringLiteral("duration")] = duration;
        body[QStringLiteral("currentTime")] = currentTime;
        bool isFinished = finished >= 0
            ? finished > 0
            : (duration > 0 && currentTime >= duration - 5);
        body[QStringLiteral("isFinished")] = isFinished;
    }

    QString path = QStringLiteral(
        "/api/me/progress/%1").arg(libraryItemId);
    QByteArray requestBody = QJsonDocument(body).toJson(QJsonDocument::Compact);
    QNetworkRequest req = makeRequest(path);
    req.setHeader(QNetworkRequest::ContentLengthHeader,
                  requestBody.size());
    req.setRawHeader("Content-Type",
                     "application/json; charset=utf-8");
    QNetworkReply *reply = m_nam->sendCustomRequest(
        req, "PATCH", requestBody);

    handleReply(reply,
        [this, libraryItemId, currentPage, totalPages,
         currentTime, duration, finished](
            const QJsonDocument &json) {
        QJsonObject updated;
        if (json.isObject()) {
            QJsonObject obj = json.object();
            if (obj.contains(
                    QStringLiteral("userMediaProgress")))
                updated = obj.value(
                    QStringLiteral(
                        "userMediaProgress")).toObject();
            else
                updated = obj;
        }
        QVariantMap updatedMap;
        if (!updated.isEmpty())
            updatedMap = updated.toVariantMap();
        if (currentPage >= 0) {
            updatedMap[QStringLiteral("currentPage")]
                = currentPage;
            updatedMap[QStringLiteral("totalPages")]
                = totalPages;
            updatedMap[QStringLiteral("isFinished")]
                = finished >= 0 ? finished > 0 : false;
        } else {
            updatedMap[QStringLiteral("currentTime")] = currentTime;
            updatedMap[QStringLiteral("duration")] = duration;
            updatedMap[QStringLiteral("isFinished")]
                = finished >= 0 ? finished > 0 : false;
        }
        if (updatedMap.isEmpty() && currentPage >= 0) {
            updatedMap[QStringLiteral("libraryItemId")]
                = libraryItemId;
            updatedMap[QStringLiteral("currentPage")] = currentPage;
            updatedMap[QStringLiteral("totalPages")] = totalPages;
            updatedMap[QStringLiteral("isFinished")]
                = finished >= 0 ? finished > 0 : false;
        }
        if (!updatedMap.isEmpty()) {
            updatedMap[QStringLiteral("libraryItemId")]
                = libraryItemId;
            bool found = false;
            for (int i = 0; i < m_userProgress.size(); ++i) {
                QString id = m_userProgress[i].toMap()
                    .value(QStringLiteral("libraryItemId"))
                    .toString();
                if (id == libraryItemId) {
                    m_userProgress[i] = updatedMap;
                    found = true;
                    break;
                }
            }
            if (!found)
                m_userProgress.append(updatedMap);
        }
        emit userProgressData(m_userProgress);
    });
}

void AudiobookshelfApi::startSession(
    const QString &libraryItemId) {
    if (!isLoggedIn() || libraryItemId.isEmpty())
        return;
    if (!m_sessionId.isEmpty())
        closeSession();

    QJsonObject deviceInfo;
    deviceInfo[QStringLiteral("deviceId")] = deviceId();
    deviceInfo[QStringLiteral("clientName")] =
        QStringLiteral("Absigami");
    deviceInfo[QStringLiteral("manufacturer")] =
        QStringLiteral("Linux");
    deviceInfo[QStringLiteral("model")] =
        QHostInfo::localHostName();
    deviceInfo[QStringLiteral("clientVersion")] =
        aboutVersion();

    QJsonObject body;
    body[QStringLiteral("deviceInfo")] = deviceInfo;
    body[QStringLiteral("mediaPlayer")] =
        QStringLiteral("QtMultimedia");
    body[QStringLiteral("forceDirectPlay")] = true;

    QString path = QStringLiteral(
        "/api/items/%1/play").arg(libraryItemId);
    QNetworkReply *reply = m_nam->post(
        makeRequest(path),
        QJsonDocument(body).toJson(
            QJsonDocument::Compact));

    m_sessionItemId = libraryItemId;
    m_lastSyncTimeMs = QDateTime::currentMSecsSinceEpoch();

    handleReply(reply,
        [this](const QJsonDocument &doc) {
            QJsonObject obj = doc.object();
            QJsonObject session = obj[
                QStringLiteral("playbackSession")].toObject();
            m_sessionId = session[
                QStringLiteral("id")].toString();
            if (m_sessionId.isEmpty())
                m_sessionId = obj[
                    QStringLiteral("id")].toString();
            emit sessionStarted(m_sessionId);
        },
        [this](const QString &) {
            m_sessionId.clear();
            m_sessionItemId.clear();
        });
}

void AudiobookshelfApi::syncSession(
    double currentTime, double duration) {
    if (m_sessionId.isEmpty()) return;

    qint64 now = QDateTime::currentMSecsSinceEpoch();
    double timeListened =
        (now - m_lastSyncTimeMs) / 1000.0;
    if (timeListened < 0) timeListened = 0;
    m_lastSyncTimeMs = now;

    QJsonObject body;
    body[QStringLiteral("currentTime")] = currentTime;
    body[QStringLiteral("duration")] = duration;
    body[QStringLiteral("timeListened")] = timeListened;

    QString path = QStringLiteral(
        "/api/session/%1/sync").arg(m_sessionId);
    QNetworkReply *reply = m_nam->post(
        makeRequest(path),
        QJsonDocument(body).toJson(
            QJsonDocument::Compact));

    handleReply(reply,
        [](const QJsonDocument &) {},
        [](const QString &) {});
}

void AudiobookshelfApi::closeSession() {
    if (m_sessionId.isEmpty()) return;

    QString path = QStringLiteral(
        "/api/session/%1/close").arg(m_sessionId);
    QNetworkReply *reply = m_nam->post(
        makeRequest(path), QByteArray("{}"));

    QString sessionId = m_sessionId;
    m_sessionId.clear();
    m_sessionItemId.clear();

    handleReply(reply,
        [this, sessionId](const QJsonDocument &) {
            emit sessionClosed();
        },
        [this, sessionId](const QString &) {
            emit sessionClosed();
        });
}

bool AudiobookshelfApi::hasActiveSession() const {
    return !m_sessionId.isEmpty();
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

QVariantList AudiobookshelfApi::currentLibraryItems() const {
    return m_currentLibraryItems;
}

int AudiobookshelfApi::mediaCacheSize() const {
    return m_mediaCache->totalSize();
}

void AudiobookshelfApi::cacheItem(
    const QString &itemId, int trackCount) {
    m_mediaCache->setServerUrl(m_serverUrl);
    m_mediaCache->setToken(m_token);
    QStringList inos = m_trackInos.value(itemId);
    if (inos.isEmpty())
        inos = m_ebookInos.value(itemId);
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

QString AudiobookshelfApi::localEbookFileUrl(
    const QString &itemId, int fileIndex) const {
    return m_mediaCache->localUrl(itemId, fileIndex);
}

double AudiobookshelfApi::itemCacheProgress(
    const QString &itemId) const {
    return m_mediaCache->itemProgress(itemId);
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

QString AudiobookshelfApi::ebookFileUrl(
    const QString &itemId, int fileIndex) const {
    if (m_serverUrl.isEmpty() || itemId.isEmpty())
        return {};
    QStringList inos = m_ebookInos.value(itemId);
    if (fileIndex < 0 || fileIndex >= inos.size())
        return {};
    return m_serverUrl + QStringLiteral(
        "/api/items/%1/file/%2?token=%3")
        .arg(itemId, inos.at(fileIndex), m_token);
}

int AudiobookshelfApi::ebookFileCount(
    const QString &itemId) const {
    return m_ebookInos.value(itemId).size();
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

void AudiobookshelfApi::setBookServer(BookServer *server) {
    m_bookServer = server;
}

void AudiobookshelfApi::prepareEbookReader(
    const QString &itemId, int fileIndex) {
    QString remoteUrl = ebookFileUrl(itemId, fileIndex);
    if (remoteUrl.isEmpty() || !m_bookServer) {
        emit ebookReaderError(
            itemId, QStringLiteral("Cannot prepare ebook reader"));
        return;
    }

    QString tmpPath = QStandardPaths::writableLocation(
        QStandardPaths::TempLocation)
        + QStringLiteral("/absigami-%1.epub").arg(itemId);

    QUrl reqUrl(remoteUrl);
    QNetworkRequest req(reqUrl);
    QNetworkReply *reply = m_nam->get(req);
    reply->setProperty("itemId", itemId);
    reply->setProperty("tmpPath", tmpPath);

    connect(reply, &QNetworkReply::finished, this,
        [this, reply]() {
        QString itemId = reply->property("itemId").toString();
        QString tmpPath = reply->property("tmpPath").toString();
        reply->deleteLater();

        if (reply->error() != QNetworkReply::NoError) {
            emit ebookReaderError(itemId, reply->errorString());
            return;
        }

        QByteArray data = reply->readAll();
        QFile file(tmpPath);
        if (!file.open(QIODevice::WriteOnly)) {
            emit ebookReaderError(
                itemId, QStringLiteral("Cannot write temp file"));
            return;
        }
        file.write(data);
        file.close();

        QString bookUrl = m_bookServer->registerEbook(itemId, tmpPath);
        emit ebookReaderReady(itemId, bookUrl);
    });
}

void AudiobookshelfApi::unregisterEbookForReading(
    const QString &itemId) {
    if (m_bookServer)
        m_bookServer->unregisterEbook(itemId);

    QString tmpPath = QStandardPaths::writableLocation(
        QStandardPaths::TempLocation)
        + QStringLiteral("/absigami-%1.epub").arg(itemId);
    QFile::remove(tmpPath);
}


