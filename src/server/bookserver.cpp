// Copyright 2026 Markov Dmitry Mikhailovich

#include "bookserver.h"

#include <QFile>
#include <QFileInfo>
#include <QTcpServer>
#include <QTcpSocket>
#include <QUuid>
#include <QUrl>
#include <QUrlQuery>

BookServer::BookServer(QObject *parent)
    : QObject(parent)
    , m_server(new QTcpServer(this))
    , m_token(QUuid::createUuid().toString(QUuid::WithoutBraces)) {
    connect(m_server, &QTcpServer::newConnection, this, [this]() {
        while (m_server->hasPendingConnections()) {
            QTcpSocket *socket = m_server->nextPendingConnection();
            connect(socket, &QTcpSocket::readyRead,
                    this, [this, socket]() {
                QByteArray request = socket->readAll();
                handleRequest(socket, request);
            });
            connect(socket, &QTcpSocket::disconnected,
                    socket, &QTcpSocket::deleteLater);
        }
    });

    m_server->listen(QHostAddress::LocalHost, 0);
    m_port = m_server->serverPort();
}

int BookServer::port() const {
    return m_port;
}

QString BookServer::token() const {
    return m_token;
}

QString BookServer::registerEbook(const QString &itemId,
                                   const QString &filePath) {
    m_files.insert(itemId, filePath);
    return QStringLiteral(
        "http://127.0.0.1:%1/ebook/%2?token=%3")
        .arg(m_port).arg(itemId, m_token);
}

void BookServer::unregisterEbook(const QString &itemId) {
    m_files.remove(itemId);
}

void BookServer::handleRequest(QTcpSocket *socket,
                                const QByteArray &request) {
    auto firstLine = request.left(request.indexOf('\n'));
    auto parts = firstLine.split(' ');
    if (parts.size() < 2) {
        socket->disconnectFromHost();
        return;
    }

    QByteArray method = parts[0];
    QByteArray path = parts[1];

    if (method != "GET") {
        sendResponse(socket, 405, "text/plain", "Method Not Allowed");
        return;
    }

    QUrl url(QString::fromUtf8(path));
    QUrlQuery query(url.query());

    QString token = query.queryItemValue("token");
    if (token != m_token) {
        sendResponse(socket, 403, "text/plain", "Forbidden");
        return;
    }

    QString urlPath = url.path();
    if (!urlPath.startsWith("/ebook/")) {
        sendResponse(socket, 404, "text/plain", "Not Found");
        return;
    }

    QString itemId = urlPath.mid(QStringLiteral("/ebook/").length());

    QString filePath = m_files.value(itemId);
    if (filePath.isEmpty()) {
        sendResponse(socket, 404, "text/plain", "Not Found");
        return;
    }

    QFile file(filePath);
    if (!file.open(QIODevice::ReadOnly)) {
        sendResponse(socket, 500, "text/plain", "Internal Server Error");
        return;
    }

    QByteArray data = file.readAll();
    file.close();

    QByteArray mime = mimeForPath(filePath);
    QByteArray responseHead;
    responseHead.append("HTTP/1.1 200 OK\r\n");
    responseHead.append("Content-Type: " + mime + "\r\n");
    responseHead.append(
        "Content-Length: "
        + QByteArray::number(data.size()) + "\r\n");
    responseHead.append(
        "Access-Control-Allow-Origin: qrc:\r\n");
    responseHead.append(
        "Access-Control-Allow-Methods: GET\r\n");
    responseHead.append(
        "Access-Control-Allow-Headers: *\r\n");
    responseHead.append("Connection: close\r\n");
    responseHead.append("\r\n");

    socket->write(responseHead + data);
    socket->disconnectFromHost();
}

QByteArray BookServer::mimeForPath(const QString &path) {
    QString suffix = QFileInfo(path).suffix().toLower();
    if (suffix == "epub")
        return "application/epub+zip";
    if (suffix == "fb2")
        return "application/x-fictionbook+xml";
    if (suffix == "pdf")
        return "application/pdf";
    if (suffix == "cbz")
        return "application/vnd.comicbook+zip";
    if (suffix == "mobi" || suffix == "azw3" || suffix == "azw")
        return "application/vnd.amazon-ebook";
    if (suffix == "txt")
        return "text/plain";
    return "application/octet-stream";
}

void BookServer::sendResponse(QTcpSocket *socket, int statusCode,
                               const QByteArray &contentType,
                               const QByteArray &body) {
    QByteArray responseHead;
    responseHead.append(
        "HTTP/1.1 " + QByteArray::number(statusCode) + " ");
    switch (statusCode) {
        case 200: responseHead.append("OK"); break;
        case 403: responseHead.append("Forbidden"); break;
        case 404: responseHead.append("Not Found"); break;
        case 405: responseHead.append("Method Not Allowed"); break;
        case 500: responseHead.append("Internal Server Error"); break;
        default: responseHead.append("Unknown"); break;
    }
    responseHead.append("\r\n");
    responseHead.append(
        "Content-Type: " + contentType + "\r\n");
    responseHead.append(
        "Content-Length: "
        + QByteArray::number(body.size()) + "\r\n");
    responseHead.append(
        "Access-Control-Allow-Origin: qrc:\r\n");
    responseHead.append("Connection: close\r\n");
    responseHead.append("\r\n");
    responseHead.append(body);

    socket->write(responseHead);
    socket->disconnectFromHost();
}
