// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QCryptographicHash>
#include <QSslError>
#include <QString>

inline QString certFingerprint(const QSslError &e) {
    return QString::fromLatin1(
        e.certificate().digest(QCryptographicHash::Sha256).toHex());
}
