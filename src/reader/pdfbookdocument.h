// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QImage>
#include <QObject>
#include <QString>

class QPdfDocument;

class PdfBookDocument : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(int viewportWidth WRITE setViewportWidth)
    Q_PROPERTY(int viewportHeight WRITE setViewportHeight)
    Q_PROPERTY(int pageCount READ pageCount NOTIFY loaded)
    Q_PROPERTY(int currentPage READ currentPage WRITE setCurrentPage
               NOTIFY currentPageChanged)
    Q_PROPERTY(double fraction READ fraction WRITE goToFraction
               NOTIFY fractionChanged)
    Q_PROPERTY(QImage image READ image NOTIFY imageChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)

 public:
    explicit PdfBookDocument(QObject *parent = nullptr);
    ~PdfBookDocument() override;

    Q_INVOKABLE void setSource(const QString &path);
    Q_INVOKABLE void setViewportWidth(int width);
    Q_INVOKABLE void setViewportHeight(int height);
    Q_INVOKABLE void setCurrentPage(int page);
    Q_INVOKABLE void goToFraction(double fraction);
    Q_INVOKABLE void next();
    Q_INVOKABLE void prev();

    int pageCount() const;
    int currentPage() const;
    double fraction() const;
    QImage image() const;
    QString error() const;

 signals:
    void sourceChanged();
    void loaded();
    void currentPageChanged();
    void fractionChanged();
    void imageChanged();
    void errorChanged();

 private:
    void renderCurrent();

    QPdfDocument *m_doc = nullptr;
    QString m_source;
    int m_viewportWidth = 0;
    int m_viewportHeight = 0;
    int m_pageCount = 0;
    int m_currentPage = 0;
    QImage m_image;
    QString m_error;
};
