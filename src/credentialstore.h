// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QObject>
#include <QString>

struct Credentials {
    QString serverUrl;
    QString username;
    QString token;
    QString refreshToken;
    bool valid = false;
};

class CredentialStore : public QObject {
    Q_OBJECT

 public:
    using QObject::QObject;

    void save(const QString &serverUrl,
              const QString &username,
              const QString &token,
              const QString &refreshToken = QString());
    void load();
    void clear();

 signals:
    void credentialsLoaded(const Credentials &c);
};
