// Copyright 2026 Markov Dmitry Mikhailovich

#include "settings.h"

#include <QSettings>
#include <QUuid>

Settings::Settings(QObject *parent)
    : QObject(parent) {
    QSettings s;
    s.beginGroup(QStringLiteral("Account"));
    m_serverUrl = s.value(
        QStringLiteral("serverUrl"),
        QStringLiteral("https://demo.audiobookshelf.com")).toString();
    m_username = s.value(QStringLiteral("username"), QString()).toString();
    m_webPath = s.value(QStringLiteral("webPath"), QString()).toString();
    s.endGroup();

    m_syncInterval = s.value(QStringLiteral("syncInterval"), 60).toInt();
    if (m_syncInterval < 10) m_syncInterval = 10;
    m_progressInterval = s.value(
        QStringLiteral("progressInterval"), 30).toInt();
    if (m_progressInterval < 5) m_progressInterval = 5;

    m_playerLocked = s.value(QStringLiteral("playerLocked"), false).toBool();
    m_seekStepSeconds = s.value(
        QStringLiteral("seekStepSeconds"), 10).toInt();

    m_sleepTimerEnabled = s.value(
        QStringLiteral("sleepTimerEnabled"), false).toBool();
    m_sleepTimerMinutes = s.value(
        QStringLiteral("sleepTimerMinutes"), 30).toInt();
    m_sleepTimerTrackActivity = s.value(
        QStringLiteral("sleepTimerTrackActivity"), true).toBool();

    QSettings deviceIdSettings;
    m_deviceId = deviceIdSettings.value(QStringLiteral("deviceId")).toString();
    if (m_deviceId.isEmpty()) {
        m_deviceId = QUuid::createUuid().toString(QUuid::WithoutBraces);
        deviceIdSettings.setValue(QStringLiteral("deviceId"), m_deviceId);
    }
}

// Account — auto-save

QString Settings::serverUrl() const { return m_serverUrl; }

void Settings::setServerUrl(const QString &url) {
    QString clean = url;
    while (clean.endsWith(QLatin1Char('/')))
        clean.chop(1);
    if (m_serverUrl != clean) {
        m_serverUrl = clean;
        QSettings s;
        s.beginGroup(QStringLiteral("Account"));
        s.setValue(QStringLiteral("serverUrl"), clean);
        s.endGroup();
        emit serverUrlChanged();
    }
}

QString Settings::username() const { return m_username; }

void Settings::setUsername(const QString &username) {
    if (m_username != username) {
        m_username = username;
        QSettings s;
        s.beginGroup(QStringLiteral("Account"));
        s.setValue(QStringLiteral("username"), username);
        s.endGroup();
        emit usernameChanged();
    }
}

QString Settings::webPath() const { return m_webPath; }

void Settings::setWebPath(const QString &path) {
    QString clean = path;
    if (!clean.isEmpty() && !clean.startsWith(QLatin1Char('/')))
        clean.prepend(QLatin1Char('/'));
    if (m_webPath != clean) {
        m_webPath = clean;
        QSettings s;
        s.beginGroup(QStringLiteral("Account"));
        s.setValue(QStringLiteral("webPath"), clean);
        s.endGroup();
        emit webPathChanged();
    }
}

// General — manual save

int Settings::syncInterval() const { return m_syncInterval; }

void Settings::setSyncInterval(int sec) {
    if (sec < 10) sec = 10;
    if (m_syncInterval != sec) {
        m_syncInterval = sec;
        emit syncIntervalChanged();
    }
}

int Settings::progressInterval() const { return m_progressInterval; }

void Settings::setProgressInterval(int sec) {
    if (sec < 5) sec = 5;
    if (m_progressInterval != sec) {
        m_progressInterval = sec;
        emit progressIntervalChanged();
    }
}

// Player — manual save

bool Settings::playerLocked() const { return m_playerLocked; }

void Settings::setPlayerLocked(bool locked) {
    if (m_playerLocked != locked) {
        m_playerLocked = locked;
        emit playerLockedChanged();
    }
}

int Settings::seekStepSeconds() const { return m_seekStepSeconds; }

void Settings::setSeekStepSeconds(int seconds) {
    if (seconds < 10) seconds = 10;
    if (m_seekStepSeconds != seconds) {
        m_seekStepSeconds = seconds;
        emit seekStepSecondsChanged();
    }
}

// Sleep Timer — manual save

bool Settings::sleepTimerEnabled() const { return m_sleepTimerEnabled; }

void Settings::setSleepTimerEnabled(bool enabled) {
    if (m_sleepTimerEnabled != enabled) {
        m_sleepTimerEnabled = enabled;
        emit sleepTimerEnabledChanged();
    }
}

int Settings::sleepTimerMinutes() const { return m_sleepTimerMinutes; }

void Settings::setSleepTimerMinutes(int minutes) {
    if (minutes < 1) minutes = 1;
    if (m_sleepTimerMinutes != minutes) {
        m_sleepTimerMinutes = minutes;
        emit sleepTimerMinutesChanged();
    }
}

bool Settings::savedSleepTimerEnabled() const {
    QSettings s;
    return s.value(QStringLiteral("sleepTimerEnabled"), false).toBool();
}

void Settings::saveSleepTimerEnabled() {
    QSettings s;
    s.setValue(QStringLiteral("sleepTimerEnabled"), m_sleepTimerEnabled);
}

void Settings::resetSleepTimerEnabled() {
    QSettings s;
    s.remove(QStringLiteral("sleepTimerEnabled"));
    m_sleepTimerEnabled = false;
    emit sleepTimerEnabledChanged();
}

int Settings::savedSleepTimerMinutes() const {
    QSettings s;
    return s.value(QStringLiteral("sleepTimerMinutes"), 30).toInt();
}

void Settings::saveSleepTimerMinutes() {
    QSettings s;
    s.setValue(QStringLiteral("sleepTimerMinutes"), m_sleepTimerMinutes);
}

void Settings::resetSleepTimerMinutes() {
    QSettings s;
    s.remove(QStringLiteral("sleepTimerMinutes"));
    m_sleepTimerMinutes = 30;
    emit sleepTimerMinutesChanged();
}

bool Settings::sleepTimerTrackActivity() const {
    return m_sleepTimerTrackActivity;
}

void Settings::setSleepTimerTrackActivity(bool track) {
    if (m_sleepTimerTrackActivity != track) {
        m_sleepTimerTrackActivity = track;
        emit sleepTimerTrackActivityChanged();
    }
}

bool Settings::savedSleepTimerTrackActivity() const {
    QSettings s;
    return s.value(QStringLiteral("sleepTimerTrackActivity"), true).toBool();
}

void Settings::saveSleepTimerTrackActivity() {
    QSettings s;
    s.setValue(QStringLiteral("sleepTimerTrackActivity"),
               m_sleepTimerTrackActivity);
}

void Settings::resetSleepTimerTrackActivity() {
    QSettings s;
    s.remove(QStringLiteral("sleepTimerTrackActivity"));
    m_sleepTimerTrackActivity = true;
    emit sleepTimerTrackActivityChanged();
}

// Device ID

QString Settings::deviceId() const {
    return m_deviceId;
}

// Persist / reset — manual-save values

int Settings::savedSyncInterval() const {
    QSettings s;
    return s.value(QStringLiteral("syncInterval"), 60).toInt();
}

void Settings::saveSyncInterval() {
    QSettings s;
    s.setValue(QStringLiteral("syncInterval"), m_syncInterval);
}

void Settings::resetSyncInterval() {
    QSettings s;
    s.remove(QStringLiteral("syncInterval"));
    m_syncInterval = 60;
    emit syncIntervalChanged();
}

int Settings::savedProgressInterval() const {
    QSettings s;
    return s.value(QStringLiteral("progressInterval"), 30).toInt();
}

void Settings::saveProgressInterval() {
    QSettings s;
    s.setValue(QStringLiteral("progressInterval"), m_progressInterval);
}

void Settings::resetProgressInterval() {
    QSettings s;
    s.remove(QStringLiteral("progressInterval"));
    m_progressInterval = 30;
    emit progressIntervalChanged();
}

bool Settings::savedPlayerLocked() const {
    QSettings s;
    return s.value(QStringLiteral("playerLocked"), false).toBool();
}

void Settings::savePlayerLocked() {
    QSettings s;
    s.setValue(QStringLiteral("playerLocked"), m_playerLocked);
}

void Settings::resetPlayerLocked() {
    QSettings s;
    s.remove(QStringLiteral("playerLocked"));
    m_playerLocked = false;
    emit playerLockedChanged();
}

int Settings::savedSeekStepSeconds() const {
    QSettings s;
    return s.value(QStringLiteral("seekStepSeconds"), 10).toInt();
}

void Settings::saveSeekStepSeconds() {
    QSettings s;
    s.setValue(QStringLiteral("seekStepSeconds"), m_seekStepSeconds);
}

void Settings::resetSeekStepSeconds() {
    QSettings s;
    s.remove(QStringLiteral("seekStepSeconds"));
    m_seekStepSeconds = 10;
    emit seekStepSecondsChanged();
}
