#include "idledetector.h"
#include <QCoreApplication>
#include <QEvent>
#include <QTimer>

IdleDetector::IdleDetector(QObject *parent) : QObject(parent), m_displayTimer(new QTimer(this)) {
    qApp->installEventFilter(this);
    connect(m_displayTimer, &QTimer::timeout, this, [this] {
        m_systemIdleTimeMs = int(m_elapsed.elapsed());
        emit systemIdleTimeMsChanged();
        if (m_systemIdleTimeMs >= m_timeoutMs) {
            clearTimeout();
            emit timeoutReached();
        }
    });
}

bool IdleDetector::eventFilter(QObject *, QEvent *event) {
    if (event->type() == QEvent::TouchBegin || event->type() == QEvent::KeyPress
        || event->type() == QEvent::MouseButtonPress)
        resetIdleTimer();
    return false;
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
    m_displayTimer->start(1000);
}

void IdleDetector::clearTimeout() {
    m_displayTimer->stop();
    m_active = false;
    m_systemIdleTimeMs = -1;
    emit systemIdleTimeMsChanged();
}

void IdleDetector::resetIdleTimer() {
    if (m_active && m_trackActivity) {
        m_elapsed.restart();
        m_systemIdleTimeMs = 0;
        emit systemIdleTimeMsChanged();
    }
}
