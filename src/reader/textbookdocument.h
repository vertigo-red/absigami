// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QHash>
#include <QImage>
#include <QObject>
#include <QString>

class QTextDocument;
class KArchiveDirectory;

class TextBookDocument : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(QString format WRITE setFormat NOTIFY formatChanged)
    Q_PROPERTY(int viewportWidth WRITE setViewportWidth)
    Q_PROPERTY(int viewportHeight WRITE setViewportHeight)
    Q_PROPERTY(int pageCount READ pageCount NOTIFY layoutChanged)
    Q_PROPERTY(int currentPage READ currentPage WRITE setCurrentPage
               NOTIFY currentPageChanged)
    Q_PROPERTY(double fraction READ fraction WRITE goToFraction
               NOTIFY fractionChanged)
    Q_PROPERTY(qreal fontSize READ fontSize WRITE setFontSize
               NOTIFY fontSizeChanged)
    Q_PROPERTY(int pageTheme WRITE setPageTheme NOTIFY pageThemeChanged)
    Q_PROPERTY(QImage image READ image NOTIFY imageChanged)
    Q_PROPERTY(bool ready READ isReady NOTIFY readyChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)

 public:
    explicit TextBookDocument(QObject *parent = nullptr);
    ~TextBookDocument() override;

    Q_INVOKABLE void setSource(const QString &path);
    Q_INVOKABLE void setFormat(const QString &format);
    Q_INVOKABLE void setViewportWidth(int width);
    Q_INVOKABLE void setViewportHeight(int height);
    Q_INVOKABLE void setCurrentPage(int page);
    Q_INVOKABLE void goToFraction(double fraction);
    Q_INVOKABLE void setFontSize(qreal size);
    Q_INVOKABLE void setPageTheme(int theme);
    Q_INVOKABLE void next();
    Q_INVOKABLE void prev();
    Q_INVOKABLE QImage renderPage(int page) const;

    int pageCount() const;
    int currentPage() const;
    double fraction() const;
    qreal fontSize() const;
    bool isReady() const;
    QString error() const;
    QImage image() const;

 signals:
    void sourceChanged();
    void formatChanged();
    void layoutChanged();
    void currentPageChanged();
    void fractionChanged();
    void fontSizeChanged();
    void pageThemeChanged();
    void readyChanged();
    void errorChanged();
    void imageChanged();

 private:
    bool maybeOpen();
    bool loadEpub();
    bool loadFb2();
    void relayout();
    void ensureTempDir();
    QString extractImage(const KArchiveDirectory *root,
                         const QString &entryPath);
    QString resolveFb2Image(const QString &href) const;

    QTextDocument *m_doc = nullptr;
    QString m_source;
    QString m_format;
    int m_viewportWidth = 0;
    int m_viewportHeight = 0;
    int m_pageCount = 0;
    int m_currentPage = 0;
    qreal m_fontSize = 11.0;
    int m_pageTheme = 0;
    bool m_ready = false;
    bool m_openStarted = false;
    QString m_error;
    QString m_tempDir;
    int m_imageCounter = 0;
    QHash<QString, QString> m_imageCache;
    QHash<QString, QString> m_fb2ImageCache;
};
