// Copyright 2026 Markov Dmitry Mikhailovich

#include "mediacache.h"
#include "settings.h"
#include "sslfingerprint.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QSslError>
#include <QStandardPaths>
#include <QUrl>

#include <algorithm>

MediaCache::MediaCache(QObject *parent) : QObject(parent) {
    QDir().mkpath(cacheBasePath());

    loadManifest();

    m_speedTimer = new QTimer(this);
    m_speedTimer->setInterval(2000);
    connect(m_speedTimer, &QTimer::timeout,
        this, &MediaCache::updateDownloadSpeed);
}

void MediaCache::setNetworkAccessManager(
    QNetworkAccessManager *nam) {
    m_nam = nam;
}

void MediaCache::setServerUrl(const QString &url) {
    m_serverUrl = url;
}

void MediaCache::setToken(const QString &token) {
    m_token = token;
}

void MediaCache::setSettings(Settings *settings) {
    m_settings = settings;
}

void MediaCache::addTrustedHost(const QString &host) {
    m_trustedHosts.insert(host);
}

bool MediaCache::isSslTrusted(
    const QString &hostname, const QList<QSslError> &errors) const {
    if (m_trustedHosts.contains(hostname))
        return true;
    if (!m_settings)
        return false;
    for (const auto &e : errors) {
        if (m_settings->isSslPinned(hostname, certFingerprint(e)))
            return true;
    }
    return false;
}

QString MediaCache::cacheBasePath() const {
    return QStandardPaths::writableLocation(
        QStandardPaths::CacheLocation) + QStringLiteral("/media");
}

QString MediaCache::manifestFilePath() const {
    return cacheBasePath() + QStringLiteral("/manifest.json");
}

QString MediaCache::itemDirPath(const QString &itemId) const {
    return cacheBasePath() + QStringLiteral("/") + itemId;
}

QString MediaCache::trackFilePath(
    const QString &itemId, int trackIndex) const {
    return itemDirPath(itemId) + QStringLiteral("/")
        + QString::number(trackIndex);
}

QString MediaCache::coverFilePath(
    const QString &itemId) const {
    return itemDirPath(itemId) + QStringLiteral("/cover");
}

void MediaCache::loadManifest() {
    m_manifest.clear();
    m_totalSize = 0;

    QFile file(manifestFilePath());
    if (!file.open(QIODevice::ReadOnly)) {
        recalculateTotalSize();
        return;
    }

    QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
    file.close();

    if (!doc.isObject()) {
        recalculateTotalSize();
        return;
    }

    QJsonObject root = doc.object();
    for (auto it = root.begin(); it != root.end(); ++it) {
        const QString &itemId = it.key();
        QJsonObject entry = it.value().toObject();

        ItemCacheState state;
        state.totalTracks = entry.value(
            QStringLiteral("totalTracks")).toInt();
        state.coverSize = entry.value(
            QStringLiteral("coverSize")).toVariant().toLongLong();
        state.lastAccessMs = entry.value(
            QStringLiteral("lastAccessMs")).toVariant().toLongLong();
        if (state.lastAccessMs <= 0) {
            // Manifests written by older versions have no access
            // timestamp; use the item directory's modification time.
            state.lastAccessMs = QFileInfo(
                itemDirPath(itemId)).lastModified().toMSecsSinceEpoch();
        }

        QJsonArray cached = entry.value(
            QStringLiteral("cachedTracks")).toArray();
        QJsonObject sizes = entry.value(
            QStringLiteral("trackSizes")).toObject();

        for (const QJsonValue &v : cached) {
            int idx = v.toInt();
            state.cachedTracks.insert(idx);
            qint64 size = sizes.value(
                QString::number(idx)).toVariant().toLongLong();
            if (size > 0) {
                state.trackSizes[idx] = size;
            }
        }

        QJsonArray trackInosArr = entry.value(
            QStringLiteral("trackInos")).toArray();
        QStringList inos;
        for (const QJsonValue &v : trackInosArr)
            inos.append(v.toString());
        if (!inos.isEmpty())
            m_trackInos[itemId] = inos;

        if (state.cachedTracks.size() < state.totalTracks) {
            m_activeDownloadItems.insert(itemId);
            for (int i = 0; i < state.totalTracks; ++i) {
                if (!state.cachedTracks.contains(i)) {
                    QString ino;
                    if (i < inos.size())
                        ino = inos.at(i);
                    m_downloadQueue.append({itemId, i, ino});
                }
            }
        }

        m_manifest.insert(itemId, state);
    }

    recalculateTotalSize();
    emit downloadQueueProgressChanged();
}

void MediaCache::saveManifest() {
    QJsonObject root;
    for (auto it = m_manifest.begin(); it != m_manifest.end();
         ++it) {
        QJsonObject entry;
        entry[QStringLiteral("totalTracks")]
            = it.value().totalTracks;
        if (it.value().coverSize > 0)
            entry[QStringLiteral("coverSize")]
                = it.value().coverSize;
        if (it.value().lastAccessMs > 0)
            entry[QStringLiteral("lastAccessMs")]
                = it.value().lastAccessMs;

        QJsonArray cached;
        QJsonObject sizes;
        QList<int> tracks = it.value().cachedTracks.values();
        std::sort(tracks.begin(), tracks.end());
        for (int idx : tracks) {
            cached.append(idx);
            qint64 size = it.value().trackSizes.value(idx, 0);
            if (size > 0)
                sizes[QString::number(idx)] = size;
        }
        entry[QStringLiteral("cachedTracks")] = cached;
        entry[QStringLiteral("trackSizes")] = sizes;

        QStringList inos = m_trackInos.value(it.key());
        QJsonArray trackInosArr;
        for (const QString &ino : inos)
            trackInosArr.append(ino);
        entry[QStringLiteral("trackInos")] = trackInosArr;

        root[it.key()] = entry;
    }

    QSaveFile file(manifestFilePath());
    if (file.open(QIODevice::WriteOnly)) {
        file.write(
            QJsonDocument(root).toJson(QJsonDocument::Compact));
        file.commit();
    }
}

void MediaCache::cacheItem(
    const QString &itemId, int trackCount,
    const QStringList &trackInos) {
    if (!m_nam || m_serverUrl.isEmpty() || m_token.isEmpty()) {
        emit downloadError(itemId, -1,
            QStringLiteral(
                "MediaCache not properly configured"));
        return;
    }

    if (!trackInos.isEmpty())
        m_trackInos[itemId] = trackInos;

    // Nothing to download (e.g. item without audio/ebook files).
    // Do not leave the item marked as an active download, otherwise
    // the download indicator would stay visible forever.
    if (trackCount <= 0) {
        cacheCover(itemId);
        return;
    }

    m_activeDownloadItems.insert(itemId);
    ItemCacheState &state = m_manifest[itemId];
    state.totalTracks = trackCount;
    state.lastAccessMs = QDateTime::currentMSecsSinceEpoch();

    for (int i = 0; i < trackCount; ++i) {
        if (!state.cachedTracks.contains(i)) {
            bool alreadyQueued = false;
            for (const auto &pd : m_downloadQueue) {
                if (pd.itemId == itemId
                    && pd.trackIndex == i) {
                    alreadyQueued = true;
                    break;
                }
            }
            if (!alreadyQueued) {
                QString ino;
                if (i < m_trackInos.value(itemId).size())
                    ino = m_trackInos.value(itemId).at(i);
                m_downloadQueue.append({itemId, i, ino});
            }
        }
    }

    saveManifest();
    emit itemCacheProgress(itemId, itemProgress(itemId));
    emit downloadQueueProgressChanged();

    cacheCover(itemId);
    downloadNextTrack();
}

bool MediaCache::isTrackCached(
    const QString &itemId, int trackIndex) const {
    auto it = m_manifest.find(itemId);
    if (it == m_manifest.end())
        return false;
    return it.value().cachedTracks.contains(trackIndex);
}

QString MediaCache::localUrl(
    const QString &itemId, int trackIndex) const {
    QString path = trackFilePath(itemId, trackIndex);
    if (QFile::exists(path))
        return QUrl::fromLocalFile(path).toString();
    return {};
}

QString MediaCache::localCoverUrl(
    const QString &itemId) const {
    QString path = coverFilePath(itemId);
    if (QFile::exists(path))
        return QUrl::fromLocalFile(path).toString();
    return {};
}

void MediaCache::cacheCover(const QString &itemId) {
    if (itemId.isEmpty() || !m_nam
        || m_serverUrl.isEmpty() || m_token.isEmpty())
        return;
    if (m_coverDownloads.contains(itemId))
        return;
    QString path = coverFilePath(itemId);
    if (QFile::exists(path))
        return;

    QString urlStr = m_serverUrl + QStringLiteral(
        "/api/items/%1/cover?width=600").arg(itemId);
    QUrl reqUrl(urlStr);
    QNetworkRequest req(reqUrl);
    req.setRawHeader("Authorization",
        ("Bearer " + m_token).toUtf8());

    QNetworkReply *reply = m_nam->get(req);
    m_coverDownloads.insert(itemId, reply);

    connect(reply, &QNetworkReply::sslErrors, this,
        [this, reply, itemId](
            const QList<QSslError> &errors) {
        QString hostname = reply->url().host();
        if (isSslTrusted(hostname, errors)) {
            reply->ignoreSslErrors();
        } else {
            m_coverDownloads.remove(itemId);
            reply->abort();
            reply->deleteLater();
        }
    });

    connect(reply, &QNetworkReply::finished, this,
        [this, reply, itemId, path]() {
        m_coverDownloads.remove(itemId);
        reply->deleteLater();

        if (reply->error() != QNetworkReply::NoError)
            return;

        QByteArray data = reply->readAll();
        if (data.isEmpty())
            return;

        QDir().mkpath(itemDirPath(itemId));
        QFile file(path);
        if (!file.open(QIODevice::WriteOnly))
            return;
        file.write(data);
        file.close();

        ItemCacheState &state = m_manifest[itemId];
        state.coverSize = data.size();
        saveManifest();
        recalculateTotalSize();
        emit coverCached(itemId);
    });
}

double MediaCache::itemProgress(const QString &itemId) const {
    auto it = m_manifest.find(itemId);
    if (it == m_manifest.end())
        return 0.0;
    if (it.value().totalTracks == 0)
        return 0.0;
    return static_cast<double>(it.value().cachedTracks.size())
        / static_cast<double>(it.value().totalTracks);
}

QStringList MediaCache::cachedItems() const {
    QStringList result;
    for (auto it = m_manifest.begin(); it != m_manifest.end();
         ++it) {
        if (!it.value().cachedTracks.isEmpty())
            result.append(it.key());
    }
    return result;
}

void MediaCache::touchItem(const QString &itemId) {
    auto it = m_manifest.find(itemId);
    if (it == m_manifest.end())
        return;
    it.value().lastAccessMs = QDateTime::currentMSecsSinceEpoch();
    saveManifest();
}

qint64 MediaCache::itemLastAccessMs(const QString &itemId) const {
    auto it = m_manifest.find(itemId);
    if (it == m_manifest.end())
        return 0;
    return it.value().lastAccessMs;
}

void MediaCache::removeItem(const QString &itemId) {
    cancelDownload(itemId);

    QDir dir(itemDirPath(itemId));
    if (dir.exists())
        dir.removeRecursively();

    if (auto it = m_coverDownloads.find(itemId);
        it != m_coverDownloads.end()) {
        QNetworkReply *reply = it.value();
        m_coverDownloads.erase(it);
        if (reply) {
            reply->abort();
            reply->deleteLater();
        }
    }

    m_trackInos.remove(itemId);
    m_activeDownloadItems.remove(itemId);

    m_manifest.remove(itemId);

    saveManifest();
    recalculateTotalSize();
    emit downloadQueueProgressChanged();
}

void MediaCache::clearCache() {
    // Aborting a reply can run its finished handler synchronously,
    // which would otherwise refill the download queue mid-clear.
    m_suppressAutoDownload = true;

    QStringList itemIds;
    for (const auto &ad : m_activeDownloads) {
        if (!itemIds.contains(ad.itemId))
            itemIds.append(ad.itemId);
    }
    for (const QString &itemId : itemIds)
        cancelDownload(itemId);

    // Detach the cover replies from the map before aborting them:
    // their finished handlers erase from m_coverDownloads, which would
    // invalidate an iterator held over the map.
    const QList<QNetworkReply *> coverReplies = m_coverDownloads.values();
    m_coverDownloads.clear();
    for (QNetworkReply *reply : coverReplies) {
        if (reply) {
            reply->abort();
            reply->deleteLater();
        }
    }

    m_downloadQueue.clear();
    m_trackInos.clear();
    m_activeDownloadItems.clear();

    m_totalBytesDownloaded = 0;
    m_lastSpeedSample = 0;
    m_downloadSpeed = 0.0;
    if (m_speedTimer->isActive())
        m_speedTimer->stop();
    emit downloadSpeedChanged();

    QDir dir(cacheBasePath());
    if (dir.exists())
        dir.removeRecursively();
    QDir().mkpath(cacheBasePath());

    m_manifest.clear();

    saveManifest();
    recalculateTotalSize();
    emit cacheCleared();
    emit downloadQueueProgressChanged();

    m_suppressAutoDownload = false;
}

void MediaCache::resumePendingDownloads() {
    if (m_serverUrl.isEmpty() || m_token.isEmpty())
        return;
    downloadNextTrack();
}

void MediaCache::cancelDownload(const QString &itemId) {
    m_downloadQueue.erase(
        std::remove_if(m_downloadQueue.begin(),
            m_downloadQueue.end(),
            [&](const PendingDownload &pd) {
                return pd.itemId == itemId;
            }),
        m_downloadQueue.end());

    // The QFile is owned by the reply's finished handler. Mark the
    // replies as cancelled and abort them only after the active list
    // has been updated, otherwise the handler may use an already
    // deleted QFile (use-after-free).
    QList<QNetworkReply *> replies;
    for (int i = m_activeDownloads.size() - 1; i >= 0; --i) {
        auto &ad = m_activeDownloads[i];
        if (ad.itemId != itemId)
            continue;
        if (ad.reply) {
            ad.reply->setProperty("absigamiCancelled", true);
            replies.append(ad.reply);
        } else {
            if (ad.file) {
                ad.file->remove();
                delete ad.file;
            }
            m_activeDownloads.removeAt(i);
        }
    }

    m_activeDownloadItems.remove(itemId);
    saveManifest();
    emit downloadQueueProgressChanged();

    for (QNetworkReply *reply : replies)
        reply->abort();
}

qint64 MediaCache::totalSize() const {
    return m_totalSize;
}

void MediaCache::recalculateTotalSize() {
    qint64 total = 0;
    for (auto it = m_manifest.begin(); it != m_manifest.end();) {
        auto &state = it.value();
        QSet<int> toRemove;
        for (int idx : state.cachedTracks) {
            QFileInfo fi(trackFilePath(it.key(), idx));
            if (fi.exists() && fi.size() > 0) {
                state.trackSizes[idx] = fi.size();
                total += fi.size();
            } else {
                toRemove.insert(idx);
                state.trackSizes.remove(idx);
            }
        }
        if (!toRemove.isEmpty()) {
            state.cachedTracks -= toRemove;
            m_activeDownloadItems.remove(it.key());
        }

        QFileInfo coverFi(coverFilePath(it.key()));
        if (coverFi.exists() && coverFi.size() > 0) {
            state.coverSize = coverFi.size();
            total += coverFi.size();
        } else {
            state.coverSize = 0;
        }

        if (state.cachedTracks.isEmpty() && state.totalTracks == 0) {
            it = m_manifest.erase(it);
        } else {
            ++it;
        }
    }
    if (m_totalSize != total) {
        m_totalSize = total;
        emit totalSizeChanged();
    }
}

double MediaCache::downloadQueueProgress() const {
    int total = 0, completed = 0;
    for (const QString &id : m_activeDownloadItems) {
        auto it = m_manifest.find(id);
        if (it != m_manifest.end()) {
            total += it.value().totalTracks;
            completed += it.value().cachedTracks.size();
        }
    }
    return total > 0 ? static_cast<double>(completed) / total : 1.0;
}

int MediaCache::downloadQueueTotal() const {
    int total = 0;
    for (const QString &id : m_activeDownloadItems) {
        auto it = m_manifest.find(id);
        if (it != m_manifest.end())
            total += it.value().totalTracks;
    }
    return total;
}

int MediaCache::downloadQueueCompleted() const {
    int completed = 0;
    for (const QString &id : m_activeDownloadItems) {
        auto it = m_manifest.find(id);
        if (it != m_manifest.end())
            completed += it.value().cachedTracks.size();
    }
    return completed;
}

bool MediaCache::downloadQueueActive() const {
    return !m_activeDownloadItems.isEmpty();
}

double MediaCache::downloadSpeed() const {
    return m_downloadSpeed;
}

void MediaCache::updateDownloadSpeed() {
    if (m_activeDownloads.isEmpty()) {
        if (m_downloadSpeed != 0.0) {
            m_downloadSpeed = 0.0;
            emit downloadSpeedChanged();
        }
        return;
    }

    qint64 now = m_totalBytesDownloaded;
    double speed = static_cast<double>(now - m_lastSpeedSample) / 2.0;
    m_lastSpeedSample = now;
    if (qAbs(speed - m_downloadSpeed) >= 1.0) {
        m_downloadSpeed = speed;
        emit downloadSpeedChanged();
    }
}

void MediaCache::downloadNextTrack() {
    if (m_suppressAutoDownload)
        return;
    if (m_downloadQueue.isEmpty()) {
        if (m_activeDownloads.isEmpty()) {
            if (m_speedTimer->isActive())
                m_speedTimer->stop();
            if (m_downloadSpeed != 0.0) {
                m_downloadSpeed = 0.0;
                emit downloadSpeedChanged();
            }
        }
        return;
    }

    while (m_activeDownloads.size() < MAX_CONCURRENT_DOWNLOADS
           && !m_downloadQueue.isEmpty()) {
        PendingDownload next = m_downloadQueue.takeFirst();

        QString path = trackFilePath(next.itemId, next.trackIndex);
        QDir().mkpath(itemDirPath(next.itemId));

        auto *file = new QFile(path, this);
        if (!file->open(QIODevice::WriteOnly)) {
            emit downloadError(next.itemId, next.trackIndex,
                QStringLiteral(
                    "Cannot open file for writing: %1")
                    .arg(path));
            delete file;
            continue;
        }

        QString ino = next.trackIno;
        if (ino.isEmpty()) {
            QStringList inos = m_trackInos.value(next.itemId);
            if (next.trackIndex >= 0
                && next.trackIndex < inos.size())
                ino = inos.at(next.trackIndex);
        }
        QString urlStr = m_serverUrl + QStringLiteral(
            "/api/items/%1/file/%2")
            .arg(next.itemId, ino);

        QUrl reqUrl(urlStr);
        QNetworkRequest req(reqUrl);
        req.setRawHeader("Authorization",
            ("Bearer " + m_token).toUtf8());

        QNetworkReply *reply = m_nam->get(req);

        m_activeDownloads.append({next.itemId, next.trackIndex, file, reply});

        if (!m_speedTimer->isActive()) {
            m_lastSpeedSample = m_totalBytesDownloaded;
            m_speedTimer->start();
        }

        connect(reply, &QNetworkReply::sslErrors, this,
            [this, reply, next](const QList<QSslError> &errors) {
            QString hostname = reply->url().host();
            if (isSslTrusted(hostname, errors)) {
                reply->ignoreSslErrors();
            } else {
                emit downloadError(next.itemId, next.trackIndex,
                    QStringLiteral(
                        "SSL error: untrusted certificate"));
                reply->abort();
                reply->deleteLater();
            }
        });

        connect(reply, &QNetworkReply::readyRead, this,
            [this, reply, file]() {
                if (file && reply) {
                    QByteArray data = reply->readAll();
                    m_totalBytesDownloaded += data.size();
                    file->write(data);
                }
            });

        connect(reply, &QNetworkReply::finished, this,
            [this, next, file, reply]() {
                const bool cancelled = reply->property(
                    "absigamiCancelled").toBool();

                file->close();

                bool success = !cancelled
                    && reply->error() == QNetworkReply::NoError;

                reply->deleteLater();

                if (!success)
                    file->remove();
                delete file;

                for (int i = 0; i < m_activeDownloads.size(); ++i) {
                    if (m_activeDownloads[i].reply == reply) {
                        m_activeDownloads.removeAt(i);
                        break;
                    }
                }

                if (cancelled) {
                    // User cancellation: no error, no manifest change.
                    emit downloadQueueProgressChanged();
                    downloadNextTrack();
                    return;
                }

                if (success) {
                    ItemCacheState &state = m_manifest[next.itemId];
                    state.cachedTracks.insert(next.trackIndex);

                    saveManifest();

                    emit trackCached(next.itemId, next.trackIndex);
                    emit itemCacheProgress(
                        next.itemId, itemProgress(next.itemId));
                    recalculateTotalSize();

                    if (itemProgress(next.itemId) >= 1.0) {
                        m_activeDownloadItems.remove(next.itemId);
                        emit itemCached(next.itemId);
                    }
                } else {
                    emit downloadError(
                        next.itemId, next.trackIndex,
                        reply->errorString());
                }

                emit downloadQueueProgressChanged();

                downloadNextTrack();
            });
    }
}


