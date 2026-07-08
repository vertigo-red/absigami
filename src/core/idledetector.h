// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QElapsedTimer>
#include <QObject>

class QTimer;

class IdleDetector : public QObject {
    Q_OBJECT
    Q_PROPERTY(int systemIdleTimeMs READ systemIdleTimeMs
               NOTIFY systemIdleTimeMsChanged)

 public:
    explicit IdleDetector(QObject *parent = nullptr);

    int systemIdleTimeMs() const;

    Q_INVOKABLE void setTimeout(int msec);
    Q_INVOKABLE void clearTimeout();
    Q_INVOKABLE void resetIdleTimer();

 signals:
    void systemIdleTimeMsChanged();
    void timeoutReached();
    void resumingFromIdle();

 private:
    void onTimeout(int id, int msec);
    void onWatchdog(int id, int msec);
    void onResume();
    void scheduleWatchdog();
    void poll();

    QTimer *m_displayTimer = nullptr;
    QElapsedTimer m_elapsed;
    QElapsedTimer m_lastWatchdogFire;
    int m_systemIdleTimeMs = -1;
    int m_timeoutMs = 0;
    int m_kIdleTimeoutId = -1;
    int m_watchdogId = -1;
    bool m_canPoll = false;
};
