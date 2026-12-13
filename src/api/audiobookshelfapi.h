// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QList>
#include <QMap>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QObject>
#include <QSet>
#include <QSslError>
#include <QStringList>
#include <QVariantMap>
#include <functional>

class JsonCache;
class MediaCache;
class QTimer;
class CredentialStore;
class Settings;

class AudiobookshelfApi : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool loggedIn READ isLoggedIn NOTIFY loggedInChanged)
    Q_PROPERTY(QString username READ username NOTIFY loggedInChanged)
    Q_PROPERTY(bool canDownload READ canDownload
               NOTIFY canDownloadChanged)
    Q_PROPERTY(bool offlineMode READ offlineMode
               NOTIFY offlineModeChanged)
    Q_PROPERTY(bool offlineAvailable READ offlineAvailable
               NOTIFY offlineAvailableChanged)
    Q_PROPERTY(bool restoringCredentials
               READ restoringCredentials
               NOTIFY restoringCredentialsChanged)
    Q_PROPERTY(QString serverUrl READ serverUrl
               NOTIFY serverUrlChanged)

 public:
    explicit AudiobookshelfApi(Settings *settings,
                              QObject *parent = nullptr);

    bool isLoggedIn() const;
    bool restoringCredentials() const {
        return m_restoringCredentials;
    }
    QString serverUrl() const { return m_serverUrl; }
    QString username() const { return m_username; }
    bool canDownload() const { return m_canDownload; }
    bool offlineMode() const { return m_offlineMode; }
    bool offlineAvailable() const;

    Q_INVOKABLE void setServerUrl(const QString &url);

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
    Q_INVOKABLE void completeOidcLogin(
        const QString &accessToken,
        const QString &refreshToken = QString());
    Q_INVOKABLE void startOidcLogin();
    Q_INVOKABLE void cancelOidcLogin();
    Q_INVOKABLE void handleOidcCallbackUrl(
        const QString &url);
    Q_INVOKABLE void copyToClipboard(
        const QString &text);
    Q_PROPERTY(bool oidcLoginActive READ oidcLoginActive
               NOTIFY oidcLoginStateChanged)
    bool oidcLoginActive() const { return m_oidcLoginActive; }
    Q_PROPERTY(QString oidcAuthUrl READ oidcAuthUrl
               NOTIFY oidcLoginStateChanged)
    QString oidcAuthUrl() const { return m_oidcAuthUrl; }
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
    Q_INVOKABLE void authorizeStartup();
    Q_INVOKABLE void persistCredentials();
    Q_INVOKABLE void restoreCredentials();
    Q_INVOKABLE void clearPersistedCredentials();
    Q_INVOKABLE void enterOfflineMode();
    Q_INVOKABLE void exitOfflineMode();
    Q_INVOKABLE bool hasCachedItems() const;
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

    // Media cache support
    Q_INVOKABLE void cacheItem(
        const QString &itemId, int trackCount);
    Q_INVOKABLE bool isTrackCached(
        const QString &itemId, int trackIndex) const;
    Q_INVOKABLE QString localTrackUrl(
        const QString &itemId, int trackIndex) const;
    Q_INVOKABLE double itemCacheProgress(
        const QString &itemId) const;
    Q_INVOKABLE void removeCachedItem(
        const QString &itemId);
    Q_INVOKABLE void touchCachedItem(
        const QString &itemId);
    Q_INVOKABLE void clearMediaCache();
    Q_INVOKABLE void clearFinishedMediaCache();
    Q_INVOKABLE void ensureCachedCovers();
    Q_PROPERTY(qint64 mediaCacheSize READ mediaCacheSize
               NOTIFY mediaCacheSizeChanged)
    qint64 mediaCacheSize() const;

    Q_PROPERTY(double downloadQueueProgress READ downloadQueueProgress
               NOTIFY downloadQueueProgressChanged)
    Q_PROPERTY(int downloadQueueTotal READ downloadQueueTotal
               NOTIFY downloadQueueProgressChanged)
    Q_PROPERTY(int downloadQueueCompleted READ downloadQueueCompleted
               NOTIFY downloadQueueProgressChanged)
    Q_PROPERTY(bool downloadQueueActive READ downloadQueueActive
               NOTIFY downloadQueueProgressChanged)
    Q_PROPERTY(double downloadSpeed READ downloadSpeed
               NOTIFY downloadSpeedChanged)
    double downloadQueueProgress() const;
    int downloadQueueTotal() const;
    double downloadSpeed() const;
    int downloadQueueCompleted() const;
    bool downloadQueueActive() const;

    Q_INVOKABLE void setCurrentLibraryId(
        const QString &id);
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
    Q_INVOKABLE void prepareEbookReader(
        const QString &itemId, int fileIndex);
    Q_INVOKABLE void unregisterEbookForReading(
        const QString &itemId);

    // Export file to a user-chosen destination
    Q_INVOKABLE void exportItemFile(
        const QString &itemId, int fileIndex,
        const QString &destPath);

    // SSL certificate trust decisions
    Q_INVOKABLE void resolveSslDecision(int decisionId, int decision);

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
    void canDownloadChanged();
    void playerEngineChanged();
    void credentialsRestored();
    void restoringCredentialsChanged();
    void serverUrlChanged();
    void offlineModeChanged();
    void offlineAvailableChanged();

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
    void mediaCacheCoverCached(const QString &itemId);
    void downloadQueueProgressChanged();
    void downloadSpeedChanged();

    // Ebook reader signals
    void ebookReaderReady(
        const QString &itemId, const QString &bookUrl);
    void ebookReaderError(
        const QString &itemId, const QString &error);

    // Export signals
    void itemFileExported(
        const QString &itemId, int fileIndex,
        const QString &destPath, bool ok,
        const QString &error);
    void itemFileExportProgress(
        const QString &itemId, int fileIndex,
        qint64 bytesReceived, qint64 totalBytes);

    // SSL certificate trust signals
    void sslErrorRequested(int decisionId,
        const QString &hostname, const QString &errorMessage);

    // OIDC login signals
    void oidcLoginFailed(const QString &message);
    void oidcLoginStateChanged();

 private:
    struct SslPendingDecision {
        QNetworkReply *reply = nullptr;
        QString hostname;
        QList<QSslError> errors;
        std::function<void()> retry;
    };

    struct AuthRetryContext {
        QString path;
        std::function<void(const QJsonDocument &)> onSuccess;
        std::function<void(const QString &)> onError;
        bool allowAuthRetry = true;
    };

    void makeGetRequest(const QString &path,
        std::function<void(const QJsonDocument &)> onSuccess,
        std::function<void(const QString &)> onError,
        int retriesLeft = 3, bool allowAuthRetry = true,
        int timeoutMs = 0);
    void authorizeInternal(int retriesLeft, int timeoutMs);
    void maybeEnterOfflineAfterNetworkError(bool confirmed);
    void connectSslErrorHandling(QNetworkReply *reply,
        const QString &itemId, int trackIndex,
        std::function<void()> onTrusted);
    QString fileIno(
        const QString &itemId, int fileIndex) const;
    QNetworkRequest makeRequest(const QString &path) const;
    void handleReply(QNetworkReply *reply,
        std::function<void(const QJsonDocument &)> onSuccess,
        std::function<void(const QString &)> onError
            = nullptr);

    bool emitCached(const QString &path,
        std::function<void(const QJsonDocument &)> onCached);
    void emitLibraries(const QJsonDocument &doc);
    void emitLibraryItems(const QJsonDocument &doc);
    void emitPlaylists(const QJsonDocument &doc);
    void emitCollections(const QJsonDocument &doc);
    void emitItem(const QString &itemId, const QJsonDocument &doc);
    void fetchEbookInos(const QString &itemId);

    QVariantList jsonArrayToVariantList(
        const QJsonArray &arr) const;
    void setUserProgress(const QJsonArray &arr);
    void applyUserData(const QJsonObject &user);
    void restoreUserProgressCache();
    void saveUserProgressCache();
    void restorePendingProgressCache();
    void savePendingProgressCache();
    void applyLocalProgress(const QVariantMap &progress);
    void sendProgressUpdate(const QVariantMap &progress);
    void flushPendingProgress();
    void failPendingAuthRetries(const QString &message);

    bool isItemFinished(const QString &itemId) const;
    void scheduleFinishCleanup(const QString &itemId);
    void runCacheMaintenance();

    QString cacheKey(const QString &path) const;

    Settings *m_settings;
    QNetworkAccessManager *m_nam;
    JsonCache *m_cache;
    MediaCache *m_mediaCache;
    QObject *m_playerEngine = nullptr;
    QTimer *m_syncTimer;
    QTimer *m_offlineTimer;
    QTimer *m_cleanupTimer;
    QString m_serverUrl;
    QString m_webPath;
    QString m_token;
    QString m_refreshToken;
    QString m_username;
    bool m_canDownload = false;
    QString m_currentLibraryId;
    QMap<QString, QStringList> m_trackInos;
    QMap<QString, QStringList> m_ebookInos;
    QMap<QString, QString> m_tmpEbookPaths;
    QMap<QString, int> m_pendingEbookOpen;
    QVariantList m_userProgress;
    QVariantList m_currentLibraryItems;
    QHash<QString, QVariantMap> m_pendingProgress;
    CredentialStore *m_credentialStore;
    QString m_sessionId;
    qint64 m_lastSyncTimeMs = 0;

    // SSL decision pending
    int m_nextDecisionId = 0;
    QMap<int, SslPendingDecision> m_pendingSslDecisions;
    QSet<QString> m_sessionTrustedHosts;
    QSet<QString> m_pendingFinishCleanup;

    // Auth retry on 401
    QList<AuthRetryContext> m_pendingAuthRetries;
    bool m_retryingAuth = false;
    bool m_restoringCredentials = true;

    // Offline mode
    bool m_offlineMode = false;
    bool m_lastErrorWasNetwork = false;
    int m_consecutiveNetworkErrors = 0;
    static constexpr int kOfflineNetworkErrorThreshold = 3;

    // OIDC login state
    QString m_oidcState;
    QString m_oidcVerifier;
    QString m_oidcChallenge;
    QString m_oidcAuthUrl;
    bool m_oidcLoginActive = false;

    void resetOidcState();
};
