// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QDBusAbstractAdaptor>
#include <QDBusObjectPath>
#include <QObject>
#include <QVariantMap>

class MprisPlayer;

class MprisRoot : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2")
    Q_PROPERTY(bool CanQuit READ CanQuit CONSTANT)
    Q_PROPERTY(bool CanRaise READ CanRaise CONSTANT)
    Q_PROPERTY(bool HasTrackList READ HasTrackList CONSTANT)
    Q_PROPERTY(QString Identity READ Identity CONSTANT)
    Q_PROPERTY(QString DesktopEntry READ DesktopEntry CONSTANT)
    Q_PROPERTY(QStringList SupportedUriSchemes
               READ SupportedUriSchemes CONSTANT)
    Q_PROPERTY(QStringList SupportedMimeTypes
               READ SupportedMimeTypes CONSTANT)

 public:
    explicit MprisRoot(MprisPlayer *parent);

    bool CanQuit() const;
    bool CanRaise() const;
    bool HasTrackList() const;
    QString Identity() const;
    QString DesktopEntry() const;
    QStringList SupportedUriSchemes() const;
    QStringList SupportedMimeTypes() const;

 public slots:
    void Quit();
    void Raise();
};

class MprisPlayerInterface : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2.Player")
    Q_PROPERTY(QString PlaybackStatus READ PlaybackStatus
               NOTIFY playbackStatusChanged)
    Q_PROPERTY(QVariantMap Metadata READ Metadata NOTIFY metadataChanged)
    Q_PROPERTY(double Volume READ Volume WRITE setVolume
               NOTIFY volumeChanged)
    Q_PROPERTY(qint64 Position READ Position)
    Q_PROPERTY(double MinimumRate READ MinimumRate CONSTANT)
    Q_PROPERTY(double MaximumRate READ MaximumRate CONSTANT)
    Q_PROPERTY(double Rate READ Rate WRITE setRate NOTIFY rateChanged)
    Q_PROPERTY(bool CanGoNext READ CanGoNext NOTIFY canGoNextChanged)
    Q_PROPERTY(bool CanGoPrevious READ CanGoPrevious
               NOTIFY canGoPreviousChanged)
    Q_PROPERTY(bool CanPlay READ CanPlay NOTIFY canPlayChanged)
    Q_PROPERTY(bool CanPause READ CanPause NOTIFY canPauseChanged)
    Q_PROPERTY(bool CanSeek READ CanSeek NOTIFY canSeekChanged)
    Q_PROPERTY(bool CanControl READ CanControl CONSTANT)
    Q_PROPERTY(QString LoopStatus READ LoopStatus WRITE setLoopStatus
               NOTIFY loopStatusChanged)
    Q_PROPERTY(bool Shuffle READ Shuffle WRITE setShuffle
               NOTIFY shuffleChanged)

 public:
    explicit MprisPlayerInterface(MprisPlayer *parent);

    QString PlaybackStatus() const;
    QVariantMap Metadata() const;
    double Volume() const;
    qint64 Position() const;
    double MinimumRate() const;
    double MaximumRate() const;
    double Rate() const;
    bool CanGoNext() const;
    bool CanGoPrevious() const;
    bool CanPlay() const;
    bool CanPause() const;
    bool CanSeek() const;
    bool CanControl() const;
    QString LoopStatus() const;
    bool Shuffle() const;

    void setVolume(double vol);
    void setRate(double rate);
    void setLoopStatus(const QString &status);
    void setShuffle(bool shuffle);

 public slots:
    void Next();
    void Previous();
    void Pause();
    void PlayPause();
    void Stop();
    void Play();
    void Seek(qint64 Offset);
    void SetPosition(const QDBusObjectPath &TrackId, qint64 Position);
    void OpenUri(const QString &Uri);

 signals:
    void playbackStatusChanged();
    void metadataChanged();
    void volumeChanged();
    void rateChanged();
    void canGoNextChanged();
    void canGoPreviousChanged();
    void canPlayChanged();
    void canPauseChanged();
    void canSeekChanged();
    void loopStatusChanged();
    void shuffleChanged();
    void Seeked(qint64 Position);

 private:
    friend class MprisPlayer;
    MprisPlayer *m_p;
    double m_volume = 1.0;
    double m_rate = 1.0;
    QString m_loopStatus = QStringLiteral("None");
    bool m_shuffle = false;
};

class MprisPlayer : public QObject {
    Q_OBJECT

 public:
    explicit MprisPlayer(QObject *parent = nullptr);
    ~MprisPlayer();

    Q_INVOKABLE void setPlaybackStatus(const QString &status);
    Q_INVOKABLE void setTitle(const QString &title);
    Q_INVOKABLE void setArtist(const QString &artist);
    Q_INVOKABLE void setAlbum(const QString &album);
    Q_INVOKABLE void setArtUrl(const QString &url);
    Q_INVOKABLE void setPosition(qint64 posMs);
    Q_INVOKABLE void setDuration(qint64 durMs);
    Q_INVOKABLE void setCanGoNext(bool v);
    Q_INVOKABLE void setCanGoPrevious(bool v);
    Q_INVOKABLE void setCanPlay(bool v);
    Q_INVOKABLE void setCanPause(bool v);
    Q_INVOKABLE void setCanSeek(bool v);
    Q_INVOKABLE void notifySeeked();

    QString playbackStatus() const { return m_playbackStatus; }
    QVariantMap metadata() const { return m_metadata; }
    qint64 positionUs() const { return m_positionUs; }
    bool canGoNext() const { return m_canGoNext; }
    bool canGoPrevious() const { return m_canGoPrevious; }
    bool canPlay() const { return m_canPlay; }
    bool canPause() const { return m_canPause; }
    bool canSeek() const { return m_canSeek; }

 signals:
    void playRequested();
    void pauseRequested();
    void playPauseRequested();
    void stopRequested();
    void nextRequested();
    void previousRequested();
    void seekRequested(qint64 offsetUs);
    void raiseRequested();
    void quitRequested();

 private:
    friend class MprisRoot;
    friend class MprisPlayerInterface;
    void rebuildMetadata();
    void emitPropertiesChanged(
        const QString &property, const QVariant &value);

    MprisRoot *m_root;
    MprisPlayerInterface *m_playerIface;

    QString m_playbackStatus = QStringLiteral("Stopped");
    QVariantMap m_metadata;
    QString m_title;
    QString m_artist;
    QString m_album;
    QString m_artUrl;
    qint64 m_positionUs = 0;
    qint64 m_durationUs = 0;
    bool m_canGoNext = false;
    bool m_canGoPrevious = false;
    bool m_canPlay = true;
    bool m_canPause = true;
    bool m_canSeek = true;
    int m_trackCounter = 0;
};
