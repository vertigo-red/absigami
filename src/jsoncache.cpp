// Copyright 2026 Markov Dmitry Mikhailovich

#include "jsoncache.h"

#include <QByteArray>
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QStandardPaths>

JsonCache::JsonCache(QObject *parent) : QObject(parent) {
    QString basePath = QStandardPaths::writableLocation(
        QStandardPaths::CacheLocation);
    m_cacheDir = QDir(basePath + QStringLiteral("/json"));
    if (!m_cacheDir.exists())
        m_cacheDir.mkpath(QStringLiteral("."));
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
    QFile file(filePath(key));
    if (file.open(QIODevice::WriteOnly))
        file.write(doc.toJson(QJsonDocument::Compact));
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

bool JsonCache::contains(const QString &key) const {
    return QFile::exists(filePath(key));
}

void JsonCache::remove(const QString &key) {
    QFile::remove(filePath(key));
}

void JsonCache::clear() {
    m_cacheDir.removeRecursively();
    m_cacheDir.mkpath(QStringLiteral("."));
}
