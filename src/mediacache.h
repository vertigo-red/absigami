// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QDir>
#include <QFile>
#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QObject>
#include <QSet>
#include <QUrl>

class MediaCache : public QObject {
    Q_OBJECT
    Q_PROPERTY(int totalSize READ totalSize NOTIFY totalSizeChanged)

 public:
    explicit MediaCache(QObject *parent = nullptr);

    void setNetworkAccessManager(QNetworkAccessManager *nam);
    void setServerUrl(const QString &url);
    void setToken(const QString &token);

    Q_INVOKABLE void cacheItem(
        const QString &itemId, int trackCount,
        const QStringList &trackInos = {});
    Q_INVOKABLE bool isTrackCached(
        const QString &itemId, int trackIndex) const;
    Q_INVOKABLE QString localUrl(
        const QString &itemId, int trackIndex) const;
    Q_INVOKABLE double itemProgress(
        const QString &itemId) const;
    Q_INVOKABLE QStringList cachedItems() const;
    Q_INVOKABLE void removeItem(const QString &itemId);
    Q_INVOKABLE void clearCache();
    Q_INVOKABLE void cancelDownload(const QString &itemId);

    int totalSize() const;
    QString tryGetLocalUrl(
        const QString &itemId, int trackIndex) const;

 signals:
    void trackCached(const QString &itemId, int trackIndex);
    void itemCached(const QString &itemId);
    void itemCacheProgress(const QString &itemId, double progress);
    void totalSizeChanged();
    void cacheCleared();
    void downloadError(
        const QString &itemId, int trackIndex,
        const QString &error);

 private:
    void loadManifest();
    void saveManifest();
    QString manifestFilePath() const;
    QString itemDirPath(const QString &itemId) const;
    QString trackFilePath(
        const QString &itemId, int trackIndex) const;
    void downloadNextTrack();
    void refreshTotalSize();
    QString cacheBasePath() const;

    QNetworkAccessManager *m_nam = nullptr;
    QString m_serverUrl;
    QString m_token;
    QHash<QString, QStringList> m_trackInos;

    struct ItemCacheState {
        int totalTracks = 0;
        QSet<int> cachedTracks;
        QHash<int, qint64> trackSizes;
    };
    QHash<QString, ItemCacheState> m_manifest;

    qint64 m_totalSize = 0;

    struct PendingDownload {
        QString itemId;
        int trackIndex;
        QString trackIno;
    };
    QList<PendingDownload> m_downloadQueue;
    bool m_downloading = false;
    QString m_downloadingItemId;
    int m_downloadingTrackIndex = -1;
    QFile *m_downloadFile = nullptr;
    QNetworkReply *m_downloadReply = nullptr;
};
