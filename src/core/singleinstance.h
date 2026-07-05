// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QObject>
#include <QLockFile>
#include <QStandardPaths>

class SingleInstance : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool isPrimary READ isPrimary CONSTANT)

 public:
    explicit SingleInstance(QObject *parent = nullptr);
    ~SingleInstance() override { delete m_lockFile; }

    bool isPrimary() const { return m_isPrimary; }

 signals:
    void raiseRequested();

 private:
    QLockFile *m_lockFile;
    bool m_isPrimary = true;
};
