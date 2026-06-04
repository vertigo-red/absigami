// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QDir>
#include <QJsonDocument>
#include <QObject>

class JsonCache : public QObject {
    Q_OBJECT

 public:
    explicit JsonCache(QObject *parent = nullptr);

    void save(const QString &key, const QJsonDocument &doc);
    QJsonDocument load(const QString &key) const;
    bool contains(const QString &key) const;
    void remove(const QString &key);
    void clear();

 private:
    QString sanitizeKey(const QString &key) const;
    QString filePath(const QString &key) const;
    QDir m_cacheDir;
};
