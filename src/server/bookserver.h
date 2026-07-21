// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QByteArray>
#include <QMap>
#include <QObject>
#include <QString>

class QTcpServer;
class QTcpSocket;

class BookServer : public QObject {
    Q_OBJECT
    Q_PROPERTY(int port READ port CONSTANT)
    Q_PROPERTY(QString token READ token CONSTANT)

 public:
    explicit BookServer(QObject *parent = nullptr);

    int port() const;
    QString token() const;
    QString registerEbook(const QString &itemId, const QString &filePath);
    void unregisterEbook(const QString &itemId);

 private:
    void handleRequest(QTcpSocket *socket, const QByteArray &request);
    void sendResponse(QTcpSocket *socket, int statusCode,
                      const QByteArray &contentType,
                      const QByteArray &body);
    static QByteArray mimeForPath(const QString &path);

    QTcpServer *m_server = nullptr;
    int m_port = 0;
    QString m_token;
    QMap<QString, QString> m_files;
};
