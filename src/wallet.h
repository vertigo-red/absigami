// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QString>

struct Credentials {
    QString serverUrl;
    QString username;
    QString token;
    bool valid = false;
};

class Wallet {
 public:
    static void save(const QString &serverUrl,
                     const QString &username,
                     const QString &token);
    static Credentials load();
    static void clear();
};
