// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QObject>
#include <QLockFile>
#include <QStandardPaths>
#include <QStringList>

QString findCallbackUrl(const QStringList &arguments);

class SingleInstance : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool isPrimary READ isPrimary CONSTANT)

 public:
    explicit SingleInstance(const QStringList &arguments,
                            QObject *parent = nullptr);
    ~SingleInstance() override { delete m_lockFile; }

    bool isPrimary() const { return m_isPrimary; }

 signals:
    void raiseRequested();
    void urlReceived(const QString &url);

 private:
    QLockFile *m_lockFile;
    bool m_isPrimary = true;
};
