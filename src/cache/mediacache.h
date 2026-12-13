// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QFile>
#include <QHash>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QObject>
#include <QSet>
#include <QTimer>

class QSslError;
class Settings;

class MediaCache : public QObject {
    Q_OBJECT
    Q_PROPERTY(qint64 totalSize READ totalSize NOTIFY totalSizeChanged)

 public:
    explicit MediaCache(QObject *parent = nullptr);

    void setNetworkAccessManager(QNetworkAccessManager *nam);
    void setServerUrl(const QString &url);
    void setToken(const QString &token);
    void setSettings(Settings *settings);
    void addTrustedHost(const QString &host);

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
    Q_INVOKABLE void resumePendingDownloads();
    Q_INVOKABLE void touchItem(const QString &itemId);
    qint64 itemLastAccessMs(const QString &itemId) const;
    Q_INVOKABLE void cacheCover(const QString &itemId);
    Q_INVOKABLE QString localCoverUrl(
        const QString &itemId) const;
    qint64 totalSize() const;

    double downloadQueueProgress() const;
    int downloadQueueTotal() const;
    int downloadQueueCompleted() const;
    bool downloadQueueActive() const;
    double downloadSpeed() const;

 signals:
    void trackCached(const QString &itemId, int trackIndex);
    void itemCached(const QString &itemId);
    void itemCacheProgress(const QString &itemId, double progress);
    void totalSizeChanged();
    void cacheCleared();
    void downloadError(
        const QString &itemId, int trackIndex,
        const QString &error);
    void downloadQueueProgressChanged();
    void downloadSpeedChanged();
    void coverCached(const QString &itemId);

 private:
    void cancelDownload(const QString &itemId);
    void loadManifest();
    void recalculateTotalSize();
    void saveManifest();
    QString manifestFilePath() const;
    QString itemDirPath(const QString &itemId) const;
    QString trackFilePath(
        const QString &itemId, int trackIndex) const;
    QString coverFilePath(const QString &itemId) const;
    void downloadNextTrack();
    void updateDownloadSpeed();
    QString cacheBasePath() const;
    bool isSslTrusted(
        const QString &hostname,
        const QList<QSslError> &errors) const;

    QNetworkAccessManager *m_nam = nullptr;
    QString m_serverUrl;
    QString m_token;
    Settings *m_settings = nullptr;
    QSet<QString> m_trustedHosts;
    QHash<QString, QStringList> m_trackInos;
    QSet<QString> m_activeDownloadItems;

    struct ItemCacheState {
        int totalTracks = 0;
        QSet<int> cachedTracks;
        QHash<int, qint64> trackSizes;
        qint64 coverSize = 0;
        qint64 lastAccessMs = 0;
    };
    QHash<QString, ItemCacheState> m_manifest;

    qint64 m_totalSize = 0;

    struct PendingDownload {
        QString itemId;
        int trackIndex;
        QString trackIno;
    };
    QList<PendingDownload> m_downloadQueue;

    struct ActiveDownload {
        QString itemId;
        int trackIndex;
        QFile *file = nullptr;
        QNetworkReply *reply = nullptr;
    };
    QList<ActiveDownload> m_activeDownloads;
    QHash<QString, QNetworkReply *> m_coverDownloads;
    static constexpr int MAX_CONCURRENT_DOWNLOADS = 2;

    qint64 m_totalBytesDownloaded = 0;
    qint64 m_lastSpeedSample = 0;
    double m_downloadSpeed = 0.0;
    QTimer *m_speedTimer = nullptr;

    // Suppress auto-starting new downloads while the cache is being
    // cleared, so aborting replies cannot refill the queue mid-clear.
    bool m_suppressAutoDownload = false;
};
