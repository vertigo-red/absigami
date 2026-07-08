// Copyright 2026 Markov Dmitry Mikhailovich

#include "idledetector.h"

#include <KIdleTime>
#include <QTimer>

IdleDetector::IdleDetector(QObject *parent)
    : QObject(parent) {
    m_canPoll = !qEnvironmentVariableIsSet("WAYLAND_DISPLAY");

    m_displayTimer = new QTimer(this);
    m_displayTimer->setInterval(1000);
    connect(m_displayTimer, &QTimer::timeout, this, [this]() {
        int elapsed = static_cast<int>(m_elapsed.elapsed());

        if (m_active && !m_trackActivity) {
            if (elapsed >= m_timeoutMs) {
                emit timeoutReached();
                clearTimeout();
                return;
            }
            m_systemIdleTimeMs = elapsed;
            emit systemIdleTimeMsChanged();
            return;
        }

        if (m_canPoll) {
            m_systemIdleTimeMs = elapsed;
        } else {
            if (m_lastWatchdogFire.elapsed() > 5000)
                m_elapsed.start();
            m_systemIdleTimeMs = static_cast<int>(m_elapsed.elapsed());
        }
        emit systemIdleTimeMsChanged();
    });

    connect(KIdleTime::instance(), &KIdleTime::timeoutReached,
            this, &IdleDetector::onTimeout);
    connect(KIdleTime::instance(), &KIdleTime::timeoutReached,
            this, &IdleDetector::onWatchdog);
    connect(KIdleTime::instance(), &KIdleTime::resumingFromIdle,
            this, &IdleDetector::onResume);
}

int IdleDetector::systemIdleTimeMs() const {
    return m_systemIdleTimeMs;
}

bool IdleDetector::trackActivity() const {
    return m_trackActivity;
}

void IdleDetector::setTrackActivity(bool v) {
    if (m_trackActivity == v)
        return;
    m_trackActivity = v;
    emit trackActivityChanged();
}

void IdleDetector::setTimeout(int msec) {
    clearTimeout();
    m_active = true;
    m_timeoutMs = msec;
    m_elapsed.start();
    m_systemIdleTimeMs = 0;
    emit systemIdleTimeMsChanged();
    m_displayTimer->start();

    if (!m_trackActivity)
        return;

    m_kIdleTimeoutId = KIdleTime::instance()->addIdleTimeout(msec);
    scheduleWatchdog();
    m_lastWatchdogFire.start();
    KIdleTime::instance()->catchNextResumeEvent();
}

void IdleDetector::clearTimeout() {
    if (m_kIdleTimeoutId >= 0) {
        KIdleTime::instance()->removeIdleTimeout(m_kIdleTimeoutId);
        m_kIdleTimeoutId = -1;
    }
    if (m_watchdogId >= 0) {
        KIdleTime::instance()->removeIdleTimeout(m_watchdogId);
        m_watchdogId = -1;
    }
    KIdleTime::instance()->stopCatchingResumeEvent();
    m_displayTimer->stop();
    m_active = false;
    m_timeoutMs = 0;
    m_systemIdleTimeMs = -1;
    emit systemIdleTimeMsChanged();
}

void IdleDetector::resetIdleTimer() {
    if (!m_active)
        return;
    if (!m_trackActivity)
        return;
    m_elapsed.start();
    m_lastWatchdogFire.start();
    m_systemIdleTimeMs = 0;
    emit systemIdleTimeMsChanged();
    if (m_kIdleTimeoutId >= 0) {
        KIdleTime::instance()->catchNextResumeEvent();
    }
}

void IdleDetector::onTimeout(int id, int msec) {
    if (id != m_kIdleTimeoutId)
        return;
    Q_UNUSED(msec)
    emit timeoutReached();
    KIdleTime::instance()->catchNextResumeEvent();
}

void IdleDetector::onWatchdog(int id, int msec) {
    if (id != m_watchdogId)
        return;
    Q_UNUSED(msec)
    m_lastWatchdogFire.start();
    scheduleWatchdog();
}

void IdleDetector::onResume() {
    if (m_kIdleTimeoutId < 0)
        return;
    m_elapsed.start();
    m_lastWatchdogFire.start();
    m_systemIdleTimeMs = 0;
    emit systemIdleTimeMsChanged();
    if (m_watchdogId >= 0) {
        KIdleTime::instance()->removeIdleTimeout(m_watchdogId);
        m_watchdogId = -1;
    }
    scheduleWatchdog();
    emit resumingFromIdle();
    KIdleTime::instance()->catchNextResumeEvent();
}

void IdleDetector::scheduleWatchdog() {
    m_watchdogId = KIdleTime::instance()->addIdleTimeout(2000);
}

void IdleDetector::poll() {
}
