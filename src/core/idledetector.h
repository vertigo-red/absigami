// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QElapsedTimer>
#include <QObject>

class QTimer;

class IdleDetector : public QObject {
    Q_OBJECT
    Q_PROPERTY(int systemIdleTimeMs READ systemIdleTimeMs
               NOTIFY systemIdleTimeMsChanged)
    Q_PROPERTY(bool trackActivity READ trackActivity
               WRITE setTrackActivity NOTIFY trackActivityChanged)

 public:
    explicit IdleDetector(QObject *parent = nullptr);

    int systemIdleTimeMs() const;
    bool trackActivity() const;
    void setTrackActivity(bool v);

    Q_INVOKABLE void setTimeout(int msec);
    Q_INVOKABLE void clearTimeout();
    Q_INVOKABLE void resetIdleTimer();

 signals:
    void systemIdleTimeMsChanged();
    void trackActivityChanged();
    void timeoutReached();
    void resumingFromIdle();

 private:
#ifdef Q_OS_ANDROID
    bool eventFilter(QObject *, QEvent *) override;
#else
    void onTimeout(int id, int msec);
    void onWatchdog(int id, int msec);
    void onResume();
    void scheduleWatchdog();
#endif

    QTimer *m_displayTimer = nullptr;
    QElapsedTimer m_elapsed;
    QElapsedTimer m_lastWatchdogFire;
    int m_systemIdleTimeMs = -1;
    int m_timeoutMs = 0;
    int m_kIdleTimeoutId = -1;
    int m_watchdogId = -1;
    bool m_canPoll = false;
    bool m_active = false;
    bool m_trackActivity = true;
};
