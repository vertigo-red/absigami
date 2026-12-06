// Copyright 2026 Markov Dmitry Mikhailovich

#include "jsoncache.h"

#include <QByteArray>
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QSaveFile>
#include <QStandardPaths>

JsonCache::JsonCache(QObject *parent) : QObject(parent) {
    QString basePath = QStandardPaths::writableLocation(
        QStandardPaths::CacheLocation);
    m_cacheDir = QDir(basePath + QStringLiteral("/json"));
    QDir().mkpath(m_cacheDir.absolutePath());
}

QString JsonCache::sanitizeKey(const QString &key) const {
    QByteArray hash = QCryptographicHash::hash(
        key.toUtf8(), QCryptographicHash::Sha256);
    return QString::fromLatin1(hash.toHex());
}

QString JsonCache::filePath(const QString &key) const {
    return m_cacheDir.absoluteFilePath(sanitizeKey(key));
}

void JsonCache::save(const QString &key, const QJsonDocument &doc) {
    QSaveFile file(filePath(key));
    if (!file.open(QIODevice::WriteOnly))
        return;
    file.write(doc.toJson(QJsonDocument::Compact));
    file.commit();
}

QJsonDocument JsonCache::load(const QString &key) const {
    QFile file(filePath(key));
    if (!file.open(QIODevice::ReadOnly))
        return {};
    QByteArray data = file.readAll();
    QJsonDocument doc = QJsonDocument::fromJson(data);
    if (doc.isNull() || doc.isEmpty())
        return {};
    return doc;
}

void JsonCache::clear() {
    m_cacheDir.removeRecursively();
    QDir().mkpath(m_cacheDir.absolutePath());
}
