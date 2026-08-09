// Copyright 2026 Markov Dmitry Mikhailovich

#include "settings.h"

#include <QSettings>
#include <QUuid>

Settings::Settings(QObject *parent)
    : QObject(parent)
    , m_settings(new QSettings(this)) {
    m_settings->beginGroup(QStringLiteral("Account"));
    m_serverUrl = loadValue(QStringLiteral("serverUrl"),
        QStringLiteral("https://demo.audiobookshelf.com")).toString();
    m_username = loadValue(QStringLiteral("username"), QString()).toString();
    m_webPath = loadValue(QStringLiteral("webPath"), QString()).toString();
    m_settings->endGroup();

    m_syncInterval = qMax(10,
        loadValue(QStringLiteral("syncInterval"), 60).toInt());
    m_progressInterval = qMax(5,
        loadValue(QStringLiteral("progressInterval"), 30).toInt());
    m_playerLocked = loadValue(
        QStringLiteral("playerLocked"), false).toBool();
    m_seekStepSeconds = qMax(10,
        loadValue(QStringLiteral("seekStepSeconds"), 10).toInt());
    m_sleepTimerEnabled = loadValue(
        QStringLiteral("sleepTimerEnabled"), false).toBool();
    m_sleepTimerMinutes = qMax(1,
        loadValue(QStringLiteral("sleepTimerMinutes"), 30).toInt());
    m_sleepTimerTrackActivity = loadValue(
        QStringLiteral("sleepTimerTrackActivity"), true).toBool();
    m_readerPageTheme = qBound(0,
        loadValue(QStringLiteral("readerPageTheme"), 0).toInt(), 2);

    m_deviceId = m_settings->value(
        QStringLiteral("deviceId")).toString();
    if (m_deviceId.isEmpty()) {
        m_deviceId = QUuid::createUuid().toString(QUuid::WithoutBraces);
        m_settings->setValue(QStringLiteral("deviceId"), m_deviceId);
    }

    loadSslPins();
}

// ─── Private helpers ──────────────────────────────────────────────

void Settings::saveValue(const QString &key, const QVariant &value) {
    m_settings->setValue(key, value);
}

QVariant Settings::loadValue(
    const QString &key, const QVariant &defaultValue) const {
    return m_settings->value(key, defaultValue);
}

void Settings::removeValue(const QString &key) {
    m_settings->remove(key);
}

// ─── Account — auto-save ──────────────────────────────────────────

QString Settings::serverUrl() const { return m_serverUrl; }

void Settings::setServerUrl(const QString &url) {
    QString clean = url;
    while (clean.endsWith(QLatin1Char('/')))
        clean.chop(1);
    if (m_serverUrl != clean) {
        m_serverUrl = clean;
        m_settings->beginGroup(QStringLiteral("Account"));
        m_settings->setValue(QStringLiteral("serverUrl"), clean);
        m_settings->endGroup();
        emit serverUrlChanged();
    }
}

QString Settings::username() const { return m_username; }

void Settings::setUsername(const QString &username) {
    if (m_username != username) {
        m_username = username;
        m_settings->beginGroup(QStringLiteral("Account"));
        m_settings->setValue(QStringLiteral("username"), username);
        m_settings->endGroup();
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
        m_settings->beginGroup(QStringLiteral("Account"));
        m_settings->setValue(QStringLiteral("webPath"), clean);
        m_settings->endGroup();
        emit webPathChanged();
    }
}

// ─── General & Player — manual save ───────────────────────────────

int Settings::syncInterval() const { return m_syncInterval; }

void Settings::setSyncInterval(int sec) {
    sec = qMax(10, sec);
    if (m_syncInterval != sec) {
        m_syncInterval = sec;
        emit syncIntervalChanged();
    }
}

int Settings::progressInterval() const { return m_progressInterval; }

void Settings::setProgressInterval(int sec) {
    sec = qMax(5, sec);
    if (m_progressInterval != sec) {
        m_progressInterval = sec;
        emit progressIntervalChanged();
    }
}

bool Settings::playerLocked() const { return m_playerLocked; }

void Settings::setPlayerLocked(bool locked) {
    if (m_playerLocked != locked) {
        m_playerLocked = locked;
        emit playerLockedChanged();
    }
}

int Settings::seekStepSeconds() const { return m_seekStepSeconds; }

void Settings::setSeekStepSeconds(int seconds) {
    seconds = qMax(10, seconds);
    if (m_seekStepSeconds != seconds) {
        m_seekStepSeconds = seconds;
        emit seekStepSecondsChanged();
    }
}

bool Settings::sleepTimerEnabled() const { return m_sleepTimerEnabled; }

void Settings::setSleepTimerEnabled(bool enabled) {
    if (m_sleepTimerEnabled != enabled) {
        m_sleepTimerEnabled = enabled;
        emit sleepTimerEnabledChanged();
    }
}

int Settings::sleepTimerMinutes() const { return m_sleepTimerMinutes; }

void Settings::setSleepTimerMinutes(int minutes) {
    minutes = qMax(1, minutes);
    if (m_sleepTimerMinutes != minutes) {
        m_sleepTimerMinutes = minutes;
        emit sleepTimerMinutesChanged();
    }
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

// ─── Reader ───────────────────────────────────────────────────────

int Settings::readerPageTheme() const { return m_readerPageTheme; }

void Settings::setReaderPageTheme(int theme) {
    theme = qBound(0, theme, 2);
    if (m_readerPageTheme != theme) {
        m_readerPageTheme = theme;
        emit readerPageThemeChanged();
    }
}

// ─── Device ID ────────────────────────────────────────────────────

QString Settings::deviceId() const {
    return m_deviceId;
}

// ─── Persist / reset ──────────────────────────────────────────────

int Settings::savedSyncInterval() const {
    return loadValue(QStringLiteral("syncInterval"), 60).toInt();
}

void Settings::saveSyncInterval() {
    saveValue(QStringLiteral("syncInterval"), m_syncInterval);
}

void Settings::resetSyncInterval() {
    removeValue(QStringLiteral("syncInterval"));
    m_syncInterval = 60;
    emit syncIntervalChanged();
}

int Settings::savedProgressInterval() const {
    return loadValue(QStringLiteral("progressInterval"), 30).toInt();
}

void Settings::saveProgressInterval() {
    saveValue(QStringLiteral("progressInterval"), m_progressInterval);
}

void Settings::resetProgressInterval() {
    removeValue(QStringLiteral("progressInterval"));
    m_progressInterval = 30;
    emit progressIntervalChanged();
}

bool Settings::savedPlayerLocked() const {
    return loadValue(QStringLiteral("playerLocked"), false).toBool();
}

void Settings::savePlayerLocked() {
    saveValue(QStringLiteral("playerLocked"), m_playerLocked);
}

void Settings::resetPlayerLocked() {
    removeValue(QStringLiteral("playerLocked"));
    m_playerLocked = false;
    emit playerLockedChanged();
}

int Settings::savedSeekStepSeconds() const {
    return loadValue(QStringLiteral("seekStepSeconds"), 10).toInt();
}

void Settings::saveSeekStepSeconds() {
    saveValue(QStringLiteral("seekStepSeconds"), m_seekStepSeconds);
}

void Settings::resetSeekStepSeconds() {
    removeValue(QStringLiteral("seekStepSeconds"));
    m_seekStepSeconds = 10;
    emit seekStepSecondsChanged();
}

bool Settings::savedSleepTimerEnabled() const {
    return loadValue(QStringLiteral("sleepTimerEnabled"), false).toBool();
}

void Settings::saveSleepTimerEnabled() {
    saveValue(QStringLiteral("sleepTimerEnabled"), m_sleepTimerEnabled);
}

void Settings::resetSleepTimerEnabled() {
    removeValue(QStringLiteral("sleepTimerEnabled"));
    m_sleepTimerEnabled = false;
    emit sleepTimerEnabledChanged();
}

int Settings::savedSleepTimerMinutes() const {
    return loadValue(QStringLiteral("sleepTimerMinutes"), 30).toInt();
}

void Settings::saveSleepTimerMinutes() {
    saveValue(QStringLiteral("sleepTimerMinutes"), m_sleepTimerMinutes);
}

void Settings::resetSleepTimerMinutes() {
    removeValue(QStringLiteral("sleepTimerMinutes"));
    m_sleepTimerMinutes = 30;
    emit sleepTimerMinutesChanged();
}

bool Settings::savedSleepTimerTrackActivity() const {
    return loadValue(
        QStringLiteral("sleepTimerTrackActivity"), true).toBool();
}

void Settings::saveSleepTimerTrackActivity() {
    saveValue(QStringLiteral("sleepTimerTrackActivity"),
              m_sleepTimerTrackActivity);
}

void Settings::resetSleepTimerTrackActivity() {
    removeValue(QStringLiteral("sleepTimerTrackActivity"));
    m_sleepTimerTrackActivity = true;
    emit sleepTimerTrackActivityChanged();
}

int Settings::savedReaderPageTheme() const {
    return loadValue(QStringLiteral("readerPageTheme"), 0).toInt();
}

void Settings::saveReaderPageTheme() {
    saveValue(QStringLiteral("readerPageTheme"), m_readerPageTheme);
}

void Settings::resetReaderPageTheme() {
    removeValue(QStringLiteral("readerPageTheme"));
    m_readerPageTheme = 0;
    emit readerPageThemeChanged();
}

// ─── SSL pinned certificates ──────────────────────────────────────

void Settings::pinSslFingerprint(
    const QString &host, const QString &fingerprint) {
    m_sslPins[host] = fingerprint;
    saveSslPins();
}

bool Settings::isSslPinned(
    const QString &host, const QString &fingerprint) const {
    auto it = m_sslPins.find(host);
    return it != m_sslPins.end() && it.value() == fingerprint;
}

void Settings::clearSslPins() {
    m_sslPins.clear();
    m_settings->beginGroup(QStringLiteral("SslPins"));
    m_settings->remove(QString());
    m_settings->endGroup();
}

void Settings::loadSslPins() {
    m_settings->beginGroup(QStringLiteral("SslPins"));
    const QStringList keys = m_settings->childKeys();
    for (const QString &host : keys)
        m_sslPins[host] = m_settings->value(host).toString();
    m_settings->endGroup();
}

void Settings::saveSslPins() {
    m_settings->beginGroup(QStringLiteral("SslPins"));
    m_settings->remove(QString());
    for (auto it = m_sslPins.begin(); it != m_sslPins.end(); ++it)
        m_settings->setValue(it.key(), it.value());
    m_settings->endGroup();
}
