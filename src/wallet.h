// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QObject>
#include <QString>

struct Credentials {
    QString serverUrl;
    QString username;
    QString token;
    bool valid = false;
};

class Wallet : public QObject {
    Q_OBJECT

 public:
    using QObject::QObject;

    void save(const QString &serverUrl,
              const QString &username,
              const QString &token);
    void load();
    void clear();

 signals:
    void credentialsLoaded(const Credentials &c);
    void saveDone(bool ok);
    void clearDone(bool ok);
};
