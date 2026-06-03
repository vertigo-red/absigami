#pragma once

#include <QObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonArray>

class AudiobookshelfApi : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool loggedIn READ isLoggedIn NOTIFY loggedInChanged)
    Q_PROPERTY(QString username READ username NOTIFY usernameChanged)
    Q_PROPERTY(QString serverUrl READ serverUrl WRITE setServerUrl NOTIFY serverUrlChanged)

public:
    explicit AudiobookshelfApi(QObject *parent = nullptr);

    bool isLoggedIn() const;
    QString username() const;
    QString serverUrl() const;

    Q_INVOKABLE void setServerUrl(const QString &url);
    Q_INVOKABLE void setToken(const QString &token);
    QString token() const;

    Q_INVOKABLE void login(const QString &serverUrl, const QString &username, const QString &password);
    Q_INVOKABLE void logout();
    Q_INVOKABLE void fetchLibraries();
    Q_INVOKABLE void fetchLibraryItems(const QString &libraryId);
    Q_INVOKABLE void fetchItem(const QString &itemId);
    Q_INVOKABLE void fetchPlaylists();
    Q_INVOKABLE void fetchCollections(const QString &libraryId);
    Q_INVOKABLE void authorize();
    Q_INVOKABLE void persistCredentials();
    Q_INVOKABLE void restoreCredentials();
    Q_INVOKABLE void clearPersistedCredentials();
    Q_INVOKABLE void updateProgress(const QString &libraryItemId, double currentTime, double duration);
    Q_INVOKABLE QString coverUrl(const QString &itemId) const;
    Q_INVOKABLE QString streamUrl(const QString &itemId, int trackIndex) const;

signals:
    void loginSuccess(const QString &token);
    void loginError(const QString &message);
    void authorizeSuccess();
    void authorizeError(const QString &message);
    void librariesFetched(const QVariantList &libraries);
    void libraryItemsFetched(const QVariantList &items);
    void itemFetched(const QVariantMap &item);
    void playlistsFetched(const QVariantList &playlists);
    void collectionsFetched(const QVariantList &collections);
    void progressUpdated();
    void requestError(const QString &message);
    void loggedInChanged();
    void usernameChanged();
    void serverUrlChanged();

private:
    QNetworkRequest makeRequest(const QString &path) const;
    void handleReply(QNetworkReply *reply, std::function<void(const QJsonDocument &)> onSuccess, std::function<void(const QString &)> onError = nullptr);

    QNetworkAccessManager *m_nam;
    QString m_serverUrl;
    QString m_token;
    QString m_username;
};
