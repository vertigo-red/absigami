// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMap>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QObject>
#include <QStringList>

class JsonCache;
class MediaCache;
class QTimer;
class Wallet;

class AudiobookshelfApi : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool loggedIn READ isLoggedIn NOTIFY loggedInChanged)
    Q_PROPERTY(QString username READ username NOTIFY usernameChanged)
    Q_PROPERTY(QString serverUrl READ serverUrl
               WRITE setServerUrl NOTIFY serverUrlChanged)
    Q_PROPERTY(int syncInterval READ syncInterval
               WRITE setSyncInterval NOTIFY syncIntervalChanged)
    Q_PROPERTY(int progressInterval READ progressInterval
               WRITE setProgressInterval NOTIFY progressIntervalChanged)
    Q_PROPERTY(bool playerLocked READ playerLocked
               WRITE setPlayerLocked NOTIFY playerLockedChanged)

 public:
    explicit AudiobookshelfApi(QObject *parent = nullptr);

    bool isLoggedIn() const;
    QString username() const;
    QString serverUrl() const;

    Q_INVOKABLE void setServerUrl(const QString &url);
    Q_INVOKABLE void setToken(const QString &token);
    QString token() const;

    Q_PROPERTY(QObject* playerEngine READ playerEngine
               WRITE setPlayerEngine NOTIFY playerEngineChanged)
    void setPlayerEngine(QObject *engine);
    QObject* playerEngine() const;

    Q_INVOKABLE void login(
        const QString &serverUrl, const QString &username,
        const QString &password);
    Q_INVOKABLE void logout();
    Q_INVOKABLE void fetchLibraries();
    Q_INVOKABLE void fetchLibraryItems(
        const QString &libraryId);
    Q_INVOKABLE void fetchItem(
        const QString &itemId,
        const QString &libraryId = QString());
    Q_INVOKABLE void fetchPlaylists();
    Q_INVOKABLE void fetchCollections(
        const QString &libraryId);
    Q_INVOKABLE void authorize();
    Q_INVOKABLE void persistCredentials();
    Q_INVOKABLE void restoreCredentials();
    Q_INVOKABLE void clearPersistedCredentials();
    Q_INVOKABLE void updateProgress(
        const QString &libraryItemId,
        double currentTime, double duration,
        double finished = -1);
    Q_INVOKABLE QString coverUrl(
        const QString &itemId) const;
    Q_INVOKABLE QString streamUrl(
        const QString &itemId, int trackIndex) const;
    Q_INVOKABLE QString playbackUrl(
        const QString &itemId, int trackIndex) const;
    Q_INVOKABLE QStringList trackInos(
        const QString &itemId) const;

    // Media cache support
    Q_INVOKABLE void cacheItem(
        const QString &itemId, int trackCount);
    Q_INVOKABLE bool isTrackCached(
        const QString &itemId, int trackIndex) const;
    Q_INVOKABLE QString localTrackUrl(
        const QString &itemId, int trackIndex) const;
    Q_INVOKABLE double itemCacheProgress(
        const QString &itemId) const;
    Q_INVOKABLE QStringList cachedMediaItems() const;
    Q_INVOKABLE void removeCachedItem(
        const QString &itemId);
    Q_INVOKABLE void clearMediaCache();
    Q_INVOKABLE void clearFinishedMediaCache();
    Q_INVOKABLE void cancelItemDownload(
        const QString &itemId);
    Q_PROPERTY(int mediaCacheSize READ mediaCacheSize
               NOTIFY mediaCacheSizeChanged)
    int mediaCacheSize() const;
    int syncInterval() const;
    Q_INVOKABLE int savedSyncInterval() const;
    int progressInterval() const;
    Q_INVOKABLE int savedProgressInterval() const;

    Q_INVOKABLE void setCurrentLibraryId(
        const QString &id);
    Q_INVOKABLE void setSyncInterval(int seconds);
    Q_INVOKABLE void saveSyncInterval();
    Q_INVOKABLE void resetSyncInterval();
    Q_INVOKABLE void setProgressInterval(int seconds);
    Q_INVOKABLE void saveProgressInterval();
    Q_INVOKABLE void resetProgressInterval();
    Q_INVOKABLE void setPlayerLocked(bool locked);
    bool playerLocked() const;
    Q_INVOKABLE bool savedPlayerLocked() const;
    Q_INVOKABLE void savePlayerLocked();
    Q_INVOKABLE void resetPlayerLocked();
    Q_INVOKABLE void startAutoSync();
    Q_INVOKABLE void stopAutoSync();
    Q_INVOKABLE void refreshUserProgress();

    Q_INVOKABLE bool emitCachedLibraries();
    Q_INVOKABLE bool emitCachedLibraryItems(
        const QString &libraryId);
    Q_INVOKABLE bool emitCachedPlaylists();
    Q_INVOKABLE bool emitCachedCollections(
        const QString &libraryId);
    Q_INVOKABLE bool emitCachedItem(
        const QString &itemId);
    Q_INVOKABLE QVariantList userProgress() const;
    Q_INVOKABLE QVariantList currentLibraryItems() const;

 signals:
    void loginSuccess(const QString &token);
    void loginError(const QString &message);
    void authorizeSuccess();
    void authorizeError(const QString &message);
    void librariesFetched(const QVariantList &libraries);
    void libraryItemsFetched(const QVariantList &items);
    void itemFetched(const QVariantMap &item);
    void playlistsFetched(const QVariantList &playlists);
    void collectionsFetched(
        const QVariantList &collections);
    void progressUpdated();
    void userProgressData(const QVariantList &progressData);
    void requestError(const QString &message);
    void loggedInChanged();
    void usernameChanged();
    void serverUrlChanged();
    void syncIntervalChanged();
    void progressIntervalChanged();
    void playerEngineChanged();
    void playerLockedChanged();
    void credentialsRestored();

    // Media cache signals
    void mediaCacheTrackCached(
        const QString &itemId, int trackIndex);
    void mediaCacheItemCached(const QString &itemId);
    void mediaCacheItemProgress(
        const QString &itemId, double progress);
    void mediaCacheSizeChanged();
    void mediaCacheCleared();
    void mediaCacheDownloadError(
        const QString &itemId, int trackIndex,
        const QString &error);

 private:
    QNetworkRequest makeRequest(const QString &path) const;
    void handleReply(QNetworkReply *reply,
        std::function<void(const QJsonDocument &)> onSuccess,
        std::function<void(const QString &)> onError
            = nullptr);

    QVariantList jsonArrayToVariantList(
        const QJsonArray &arr) const;
    void setUserProgress(const QJsonArray &arr);

    QString cacheKey(const QString &path) const;

    QNetworkAccessManager *m_nam;
    JsonCache *m_cache;
    MediaCache *m_mediaCache;
    QObject *m_playerEngine = nullptr;
    QTimer *m_syncTimer;
    QString m_serverUrl;
    QString m_token;
    QString m_username;
    QString m_currentLibraryId;
    int m_syncInterval;
    int m_progressInterval;
    bool m_playerLocked;
    QMap<QString, QStringList> m_trackInos;
    QVariantList m_userProgress;
    QVariantList m_currentLibraryItems;
    Wallet *m_wallet;
};
