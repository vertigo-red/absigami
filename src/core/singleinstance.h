// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QObject>
#include <QSharedMemory>

class SingleInstance : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool isPrimary READ isPrimary CONSTANT)

 public:
    explicit SingleInstance(QObject *parent = nullptr);

    bool isPrimary() const { return m_isPrimary; }

 signals:
    void raiseRequested();

 private:
    QSharedMemory *m_sharedMemory;
    bool m_isPrimary = true;
};
