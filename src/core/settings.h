// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QMap>
#include <QObject>
#include <QString>

class QSettings;

class Settings : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString serverUrl READ serverUrl
               WRITE setServerUrl NOTIFY serverUrlChanged)
    Q_PROPERTY(QString username READ username
               WRITE setUsername NOTIFY usernameChanged)
    Q_PROPERTY(QString webPath READ webPath)
    Q_PROPERTY(int syncInterval READ syncInterval
               WRITE setSyncInterval NOTIFY syncIntervalChanged)
    Q_PROPERTY(int progressInterval READ progressInterval
               WRITE setProgressInterval NOTIFY progressIntervalChanged)
    Q_PROPERTY(bool playerLocked READ playerLocked
               WRITE setPlayerLocked NOTIFY playerLockedChanged)
    Q_PROPERTY(int seekStepSeconds READ seekStepSeconds
               WRITE setSeekStepSeconds NOTIFY seekStepSecondsChanged)
    Q_PROPERTY(bool sleepTimerEnabled READ sleepTimerEnabled
               WRITE setSleepTimerEnabled NOTIFY sleepTimerEnabledChanged)
    Q_PROPERTY(int sleepTimerMinutes READ sleepTimerMinutes
               WRITE setSleepTimerMinutes NOTIFY sleepTimerMinutesChanged)
    Q_PROPERTY(bool sleepTimerTrackActivity READ sleepTimerTrackActivity
               WRITE setSleepTimerTrackActivity
               NOTIFY sleepTimerTrackActivityChanged)
    Q_PROPERTY(int readerPageTheme READ readerPageTheme
               WRITE setReaderPageTheme NOTIFY readerPageThemeChanged)
    Q_PROPERTY(int autoCacheMode READ autoCacheMode
               WRITE setAutoCacheMode NOTIFY autoCacheModeChanged)
    Q_PROPERTY(QString deviceId READ deviceId CONSTANT)

 public:
    enum AutoCacheMode {
        AutoCacheOff = 0,
        AutoCacheAll = 1,
        AutoCacheTextOnly = 2,
        AutoCacheAudioOnly = 3
    };
    Q_ENUM(AutoCacheMode)
    explicit Settings(QObject *parent = nullptr);

    // Account — auto-save
    QString serverUrl() const;
    void setServerUrl(const QString &url);
    QString username() const;
    void setUsername(const QString &username);
    QString webPath() const;

    // General & Player — manual save
    int syncInterval() const;
    void setSyncInterval(int sec);
    int progressInterval() const;
    void setProgressInterval(int sec);
    bool playerLocked() const;
    void setPlayerLocked(bool locked);
    int seekStepSeconds() const;
    void setSeekStepSeconds(int seconds);
    bool sleepTimerEnabled() const;
    void setSleepTimerEnabled(bool enabled);
    int sleepTimerMinutes() const;
    void setSleepTimerMinutes(int minutes);
    bool sleepTimerTrackActivity() const;
    void setSleepTimerTrackActivity(bool track);

    // Reader
    int readerPageTheme() const;
    void setReaderPageTheme(int theme);

    // Cache
    int autoCacheMode() const;
    void setAutoCacheMode(int mode);
    Q_INVOKABLE bool autoCacheAudioEnabled() const;
    Q_INVOKABLE bool autoCacheEbookEnabled() const;

    // Device ID — auto-generated, read-only
    QString deviceId() const;

    // Persist / reset manual-save values
    Q_INVOKABLE int savedSyncInterval() const;
    Q_INVOKABLE void saveSyncInterval();
    Q_INVOKABLE void resetSyncInterval();

    Q_INVOKABLE int savedProgressInterval() const;
    Q_INVOKABLE void saveProgressInterval();
    Q_INVOKABLE void resetProgressInterval();

    Q_INVOKABLE bool savedPlayerLocked() const;
    Q_INVOKABLE void savePlayerLocked();
    Q_INVOKABLE void resetPlayerLocked();

    Q_INVOKABLE int savedSeekStepSeconds() const;
    Q_INVOKABLE void saveSeekStepSeconds();
    Q_INVOKABLE void resetSeekStepSeconds();

    Q_INVOKABLE bool savedSleepTimerEnabled() const;
    Q_INVOKABLE void saveSleepTimerEnabled();
    Q_INVOKABLE void resetSleepTimerEnabled();

    Q_INVOKABLE int savedSleepTimerMinutes() const;
    Q_INVOKABLE void saveSleepTimerMinutes();
    Q_INVOKABLE void resetSleepTimerMinutes();

    Q_INVOKABLE bool savedSleepTimerTrackActivity() const;
    Q_INVOKABLE void saveSleepTimerTrackActivity();
    Q_INVOKABLE void resetSleepTimerTrackActivity();

    Q_INVOKABLE int savedReaderPageTheme() const;
    Q_INVOKABLE void saveReaderPageTheme();
    Q_INVOKABLE void resetReaderPageTheme();

    Q_INVOKABLE int savedAutoCacheMode() const;
    Q_INVOKABLE void saveAutoCacheMode();
    Q_INVOKABLE void resetAutoCacheMode();

    // SSL pinned certificates
    Q_INVOKABLE void pinSslFingerprint(
        const QString &host, const QString &fingerprint);
    Q_INVOKABLE bool isSslPinned(
        const QString &host, const QString &fingerprint) const;
    Q_INVOKABLE void clearSslPins();

 signals:
    void serverUrlChanged();
    void usernameChanged();
    void syncIntervalChanged();
    void progressIntervalChanged();
    void playerLockedChanged();
    void seekStepSecondsChanged();
    void sleepTimerEnabledChanged();
    void sleepTimerMinutesChanged();
    void sleepTimerTrackActivityChanged();
    void readerPageThemeChanged();
    void autoCacheModeChanged();

 private:
    void saveValue(const QString &key, const QVariant &value);
    QVariant loadValue(const QString &key,
                       const QVariant &defaultValue) const;
    void removeValue(const QString &key);

    template <typename T>
    T storedValue(const QString &key, const T &def) const;
    template <typename T>
    void storeValue(const QString &key, const T &value);
    template <typename T, typename Notify>
    void resetStoredValue(const QString &key, T &member, const T &def,
                          Notify &&notify);

    void loadSslPins();
    void saveSslPins();

    QSettings *m_settings;
    QString m_serverUrl;
    QString m_username;
    QString m_webPath;
    int m_syncInterval = 60;
    int m_progressInterval = 30;
    bool m_playerLocked = false;
    int m_seekStepSeconds = 10;
    bool m_sleepTimerEnabled = false;
    int m_sleepTimerMinutes = 30;
    bool m_sleepTimerTrackActivity = true;
    int m_readerPageTheme = 0;
    int m_autoCacheMode = AutoCacheAll;
    QString m_deviceId;
    QMap<QString, QString> m_sslPins;
};
