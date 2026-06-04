// Copyright 2026 Markov Dmitry Mikhailovich

#include "mediacache.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSslError>
#include <QStandardPaths>

#include <algorithm>

MediaCache::MediaCache(QObject *parent) : QObject(parent) {
    QDir dir(cacheBasePath());
    if (!dir.exists())
        dir.mkpath(QStringLiteral("."));

    loadManifest();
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

void MediaCache::loadManifest() {
    m_manifest.clear();
    m_totalSize = 0;

    QFile file(manifestFilePath());
    if (!file.open(QIODevice::ReadOnly))
        return;

    QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
    file.close();

    if (!doc.isObject())
        return;

    QJsonObject root = doc.object();
    for (auto it = root.begin(); it != root.end(); ++it) {
        const QString &itemId = it.key();
        QJsonObject entry = it.value().toObject();

        ItemCacheState state;
        state.totalTracks = entry.value(
            QStringLiteral("totalTracks")).toInt();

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
                m_totalSize += size;
            }
        }

        m_manifest.insert(itemId, state);
    }
}

void MediaCache::saveManifest() {
    QJsonObject root;
    for (auto it = m_manifest.begin(); it != m_manifest.end();
         ++it) {
        QJsonObject entry;
        entry[QStringLiteral("totalTracks")]
            = it.value().totalTracks;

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

        root[it.key()] = entry;
    }

    QFile file(manifestFilePath());
    if (file.open(QIODevice::WriteOnly))
        file.write(
            QJsonDocument(root).toJson(QJsonDocument::Compact));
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

    ItemCacheState &state = m_manifest[itemId];
    state.totalTracks = trackCount;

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

    if (!m_downloading)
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

QString MediaCache::tryGetLocalUrl(
    const QString &itemId, int trackIndex) const {
    return localUrl(itemId, trackIndex);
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

void MediaCache::removeItem(const QString &itemId) {
    QDir dir(itemDirPath(itemId));
    if (dir.exists())
        dir.removeRecursively();

    auto it = m_manifest.find(itemId);
    if (it != m_manifest.end()) {
        for (auto sizeIt = it.value().trackSizes.begin();
             sizeIt != it.value().trackSizes.end(); ++sizeIt) {
            m_totalSize -= sizeIt.value();
        }
        m_manifest.erase(it);
    }

    saveManifest();
    emit totalSizeChanged();
}

void MediaCache::clearCache() {
    cancelDownload(m_downloadingItemId);

    m_downloadQueue.clear();

    QDir dir(cacheBasePath());
    if (dir.exists())
        dir.removeRecursively();
    if (!dir.exists())
        dir.mkpath(QStringLiteral("."));

    m_manifest.clear();
    m_totalSize = 0;

    saveManifest();
    emit cacheCleared();
    emit totalSizeChanged();
}

void MediaCache::cancelDownload(const QString &itemId) {
    m_downloadQueue.erase(
        std::remove_if(m_downloadQueue.begin(),
            m_downloadQueue.end(),
            [&](const PendingDownload &pd) {
                return pd.itemId == itemId;
            }),
        m_downloadQueue.end());

    if (m_downloading && m_downloadingItemId == itemId) {
        if (m_downloadReply) {
            m_downloadReply->abort();
            m_downloadReply->deleteLater();
            m_downloadReply = nullptr;
        }
        if (m_downloadFile) {
            m_downloadFile->remove();
            delete m_downloadFile;
            m_downloadFile = nullptr;
        }
        m_downloading = false;
        m_downloadingItemId.clear();
        m_downloadingTrackIndex = -1;
    }
}

int MediaCache::totalSize() const {
    return static_cast<int>(m_totalSize);
}

void MediaCache::downloadNextTrack() {
    if (m_downloadQueue.isEmpty()) {
        m_downloading = false;
        return;
    }

    m_downloading = true;
    PendingDownload next = m_downloadQueue.takeFirst();
    m_downloadingItemId = next.itemId;
    m_downloadingTrackIndex = next.trackIndex;

    QString path = trackFilePath(next.itemId, next.trackIndex);
    QDir dir(itemDirPath(next.itemId));
    if (!dir.exists())
        dir.mkpath(QStringLiteral("."));

    m_downloadFile = new QFile(path, this);
    if (!m_downloadFile->open(QIODevice::WriteOnly)) {
        emit downloadError(next.itemId, next.trackIndex,
            QStringLiteral(
                "Cannot open file for writing: %1")
                .arg(path));
        delete m_downloadFile;
        m_downloadFile = nullptr;
        downloadNextTrack();
        return;
    }

    QString ino = next.trackIno;
    if (ino.isEmpty()) {
        QStringList inos = m_trackInos.value(next.itemId);
        if (next.trackIndex >= 0
            && next.trackIndex < inos.size())
            ino = inos.at(next.trackIndex);
    }
    QString urlStr = m_serverUrl + QStringLiteral(
        "/api/items/%1/file/%2?token=%3")
        .arg(next.itemId, ino, m_token);

    QUrl reqUrl(urlStr);
    QNetworkRequest req(reqUrl);
    req.setRawHeader("Authorization",
        ("Bearer " + m_token).toUtf8());

    m_downloadReply = m_nam->get(req);

    connect(m_downloadReply, &QNetworkReply::sslErrors, this,
        [this](const QList<QSslError> &) {
            m_downloadReply->ignoreSslErrors();
        });

    connect(m_downloadReply, &QNetworkReply::readyRead, this,
        [this]() {
            if (m_downloadFile && m_downloadReply)
                m_downloadFile->write(
                    m_downloadReply->readAll());
        });

    connect(m_downloadReply, &QNetworkReply::finished, this,
        [this]() {
            QString itemId = m_downloadingItemId;
            int trackIndex = m_downloadingTrackIndex;

            if (m_downloadFile)
                m_downloadFile->close();

            bool success = false;
            if (m_downloadReply
                && m_downloadReply->error()
                    == QNetworkReply::NoError) {
                success = true;
            }

            if (m_downloadReply) {
                m_downloadReply->deleteLater();
                m_downloadReply = nullptr;
            }

            if (m_downloadFile) {
                if (!success)
                    m_downloadFile->remove();
                delete m_downloadFile;
                m_downloadFile = nullptr;
            }

            if (success) {
                ItemCacheState &state = m_manifest[itemId];
                state.cachedTracks.insert(trackIndex);

                QFileInfo fi(
                    trackFilePath(itemId, trackIndex));
                qint64 fileSize = fi.size();
                state.trackSizes[trackIndex] = fileSize;
                m_totalSize += fileSize;

                saveManifest();

                emit trackCached(itemId, trackIndex);
                emit itemCacheProgress(
                    itemId, itemProgress(itemId));
                emit totalSizeChanged();

                if (itemProgress(itemId) >= 1.0)
                    emit itemCached(itemId);
            } else {
                QString errMsg = m_downloadReply
                    ? m_downloadReply->errorString()
                    : QStringLiteral("Unknown error");
                emit downloadError(
                    itemId, trackIndex, errMsg);
            }

            m_downloadingItemId.clear();
            m_downloadingTrackIndex = -1;
            downloadNextTrack();
        });
}

void MediaCache::refreshTotalSize() {
    m_totalSize = 0;
    for (auto it = m_manifest.begin(); it != m_manifest.end();
         ++it) {
        for (auto sizeIt = it.value().trackSizes.begin();
             sizeIt != it.value().trackSizes.end();
             ++sizeIt) {
            m_totalSize += sizeIt.value();
        }
    }
    emit totalSizeChanged();
}
