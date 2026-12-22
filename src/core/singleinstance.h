// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QObject>
#include <QLockFile>
#ifdef Q_OS_ANDROID
#include <QUrl>
#endif
#include <QStringList>

QString findCallbackUrl(const QStringList &arguments);

class SingleInstance : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool isPrimary READ isPrimary CONSTANT)

 public:
    explicit SingleInstance(const QStringList &arguments,
                            QObject *parent = nullptr);
    ~SingleInstance() override;

    bool isPrimary() const { return m_isPrimary; }

 signals:
    void raiseRequested();
    void urlReceived(const QString &url);

 private:
#ifdef Q_OS_ANDROID
    Q_INVOKABLE void receiveCallback(const QUrl &url);
#else
    QLockFile *m_lockFile;
#endif
    bool m_isPrimary = true;
};
