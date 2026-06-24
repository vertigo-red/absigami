// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QJsonArray>
#include <QJsonDocument>
#include <QMap>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QObject>
#include <QStringList>

class BookServer;
class JsonCache;
class MediaCache;
class QTimer;
class CredentialStore;

class AudiobookshelfApi : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool loggedIn READ isLoggedIn NOTIFY loggedInChanged)
    Q_PROPERTY(int progressInterval READ progressInterval
               WRITE setProgressInterval NOTIFY progressIntervalChanged)
    Q_PROPERTY(bool playerLocked READ playerLocked
               WRITE setPlayerLocked NOTIFY playerLockedChanged)
    Q_PROPERTY(QString serverUrl READ serverUrl NOTIFY serverUrlChanged)
    Q_PROPERTY(QString webPath READ webPath NOTIFY webPathChanged)
    Q_PROPERTY(QString username READ username NOTIFY loggedInChanged)
    Q_PROPERTY(bool oidcAvailable READ oidcAvailable
               NOTIFY oidcAvailableChanged)

 public:
    explicit AudiobookshelfApi(QObject *parent = nullptr);

    bool isLoggedIn() const;
    bool oidcAvailable() const { return m_oidcAvailable; }
    QString username() const { return m_username; }

    QString serverUrl() const { return m_serverUrl; }
    QString webPath() const { return m_webPath; }

    Q_INVOKABLE void setServerUrl(const QString &url);
    Q_INVOKABLE void setWebPath(const QString &path);
    Q_INVOKABLE void setToken(const QString &token);
    Q_INVOKABLE void setRefreshToken(const QString &token);

    Q_PROPERTY(QObject* playerEngine READ playerEngine
               WRITE setPlayerEngine NOTIFY playerEngineChanged)
    void setPlayerEngine(QObject *engine);
    QObject* playerEngine() const;

    Q_INVOKABLE void login(
        const QString &serverUrl, const QString &username,
        const QString &password);
    Q_INVOKABLE void pingServer();
    Q_INVOKABLE void fetchServerStatus(
        const QString &serverUrl);
    Q_INVOKABLE void refreshToken();
    Q_INVOKABLE void logout();
    Q_INVOKABLE void startOidcLogin();
    Q_INVOKABLE void completeOidcLogin(
        const QString &accessToken,
        const QString &refreshToken = QString());
    Q_INVOKABLE void fetchLibraries();
    Q_INVOKABLE void fetchLibraryItems(
        const QString &libraryId);
    Q_INVOKABLE void fetchItem(
        const QString &itemId);
    Q_INVOKABLE void fetchPersonalized(
        const QString &libraryId);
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
        double finished = -1,
        int currentPage = -1, int totalPages = -1);
    Q_INVOKABLE void startSession(
        const QString &libraryItemId);
    Q_INVOKABLE void syncSession(
        double currentTime, double duration);
    Q_INVOKABLE void closeSession();
    Q_INVOKABLE bool hasActiveSession() const;
    Q_INVOKABLE QString coverUrl(
        const QString &itemId) const;
    Q_INVOKABLE QString streamUrl(
        const QString &itemId, int trackIndex) const;
    Q_INVOKABLE QString playbackUrl(
        const QString &itemId, int trackIndex) const;
    Q_INVOKABLE QString ebookFileUrl(
        const QString &itemId, int fileIndex) const;
    Q_INVOKABLE int ebookFileCount(
        const QString &itemId) const;

    // Media cache support
    Q_INVOKABLE void cacheItem(
        const QString &itemId, int trackCount);
    Q_INVOKABLE bool isTrackCached(
        const QString &itemId, int trackIndex) const;
    Q_INVOKABLE QString localTrackUrl(
        const QString &itemId, int trackIndex) const;
    Q_INVOKABLE QString localEbookFileUrl(
        const QString &itemId, int fileIndex) const;
    Q_INVOKABLE double itemCacheProgress(
        const QString &itemId) const;
    Q_INVOKABLE void removeCachedItem(
        const QString &itemId);
    Q_INVOKABLE void clearMediaCache();
    Q_INVOKABLE void clearFinishedMediaCache();
    Q_PROPERTY(int mediaCacheSize READ mediaCacheSize
               NOTIFY mediaCacheSizeChanged)
    int mediaCacheSize() const;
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

    // Ebook reader support
    void setBookServer(BookServer *server);
    Q_INVOKABLE void prepareEbookReader(
        const QString &itemId, int fileIndex);
    Q_INVOKABLE void unregisterEbookForReading(
        const QString &itemId);

 signals:
    void loginSuccess(const QString &token);
    void loginError(const QString &message);
    void authorizeSuccess();
    void authorizeError(const QString &message);
    void pingSuccess();
    void pingError(const QString &message);
    void serverStatusFetched(const QVariantMap &statusData);
    void serverStatusError(const QString &message);
    void tokenRefreshed();
    void librariesFetched(const QVariantList &libraries);
    void libraryItemsFetched(const QVariantList &items);
    void itemFetched(const QVariantMap &item);
    void personalizedFetched(
        const QVariantList &categories);
    void playlistsFetched(const QVariantList &playlists);
    void collectionsFetched(
        const QVariantList &collections);
    void userProgressData(const QVariantList &progressData);
    void requestError(const QString &message);
    void loggedInChanged();
    void progressIntervalChanged();
    void playerEngineChanged();
    void playerLockedChanged();
    void serverUrlChanged();
    void webPathChanged();
    void credentialsRestored();
    void oidcAvailableChanged();
    void sessionStarted(const QString &sessionId);
    void sessionClosed();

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

    // Ebook reader signals
    void ebookReaderReady(
        const QString &itemId, const QString &bookUrl);
    void ebookReaderError(
        const QString &itemId, const QString &error);

 private:
    QNetworkRequest makeRequest(const QString &path) const;
    void handleReply(QNetworkReply *reply,
        std::function<void(const QJsonDocument &)> onSuccess,
        std::function<void(const QString &)> onError
            = nullptr);

    QVariantList jsonArrayToVariantList(
        const QJsonArray &arr) const;
    void setUserProgress(const QJsonArray &arr);
    QString deviceId() const;

    QString cacheKey(const QString &path) const;

    QNetworkAccessManager *m_nam;
    JsonCache *m_cache;
    MediaCache *m_mediaCache;
    QObject *m_playerEngine = nullptr;
    QTimer *m_syncTimer;
    QString m_serverUrl;
    QString m_webPath;
    QString m_token;
    QString m_refreshToken;
    QString m_username;
    QString m_currentLibraryId;
    int m_syncInterval;
    int m_progressInterval;
    bool m_playerLocked;
    QMap<QString, QStringList> m_trackInos;
    QMap<QString, QStringList> m_ebookInos;
    QVariantList m_userProgress;
    QVariantList m_currentLibraryItems;
    CredentialStore *m_credentialStore;
    BookServer *m_bookServer = nullptr;
    bool m_oidcAvailable = false;
    QString m_sessionId;
    QString m_sessionItemId;
    qint64 m_lastSyncTimeMs = 0;
};
